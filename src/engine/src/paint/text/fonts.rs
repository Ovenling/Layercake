//! Fonts are local to a renderer thread. Explicit composition files take
//! precedence over platform matches. Faces are read once and remain owned
//! by glyph runs which use them, including fallback glyphs.
use super::*;
use crate::cache::Version;
use fontdb::{Database, Family, Query, Style, Weight};
use rustybuzz::{Face, Variation, ttf_parser::Tag};
use std::{collections::HashMap, path::PathBuf};

#[derive(Clone, PartialEq, Eq, Debug, Hash)]
pub(super) struct StyleKey {
    pub family: String,
    pub weight: u16,
    pub italic: bool,
}
pub(super) struct FontFile {
    pub family: String,
    bytes: Vec<u8>,
    index: u32,
}
impl FontFile {
    fn covers(&self, c: Option<char>) -> bool {
        c.is_none_or(|c| {
            Face::from_slice(&self.bytes, self.index).is_some_and(|f| f.glyph_index(c).is_some())
        })
    }

    pub fn face(&self, style: &Font) -> Face<'_> {
        let mut face = Face::from_slice(&self.bytes, self.index).expect("validated face");
        if face.is_variable() {
            face.set_variations(&[
                Variation {
                    tag: Tag::from_bytes(b"wght"),
                    value: style.weight as f32,
                },
                Variation {
                    tag: Tag::from_bytes(b"ital"),
                    value: if style.italic { 1. } else { 0. },
                },
            ]);
        }
        let ppem = style.size.round() as u16;
        face.set_pixels_per_em(Some((ppem, ppem)));
        face
    }
}
// A single fallback character must not duplicate the full font file. Font
// IDs are local to their database, so keep the caches separate.
#[derive(Default)]
struct Catalog {
    db: Database,
    loaded: HashMap<fontdb::ID, Rc<FontFile>>,
}
impl Catalog {
    fn get(&mut self, id: fontdb::ID, c: Option<char>) -> Option<Rc<FontFile>> {
        if let Some(file) = self.loaded.get(&id) {
            return file.covers(c).then(|| file.clone());
        }
        let file = self.db.with_face_data(id, |bytes, index| {
            let face = Face::from_slice(bytes, index)?;
            if c.is_some_and(|c| face.glyph_index(c).is_none()) {
                return None;
            }
            Some(Rc::new(FontFile {
                family: self.db.face(id)?.families.first()?.0.clone(),
                bytes: bytes.to_vec(),
                index,
            }))
        })??;
        self.loaded.insert(id, file.clone());
        Some(file)
    }
    fn query(&mut self, q: &Query<'_>, c: Option<char>) -> Option<Rc<FontFile>> {
        let id = self.db.query(q)?;
        if let Some(file) = self.get(id, c) {
            return Some(file);
        }
        // Web fonts often use separate files for each writing system.
        // fontdb chooses the style and weight, but does not check coverage.
        // Try its sibling subsets before switching to a platform fallback.
        let selected = self.db.face(id)?;
        let subsets: Vec<_> = self
            .db
            .faces()
            .filter(|f| {
                f.id != id
                    && f.style == selected.style
                    && f.weight == selected.weight
                    && f.stretch == selected.stretch
                    && f.families
                        .iter()
                        .any(|(name, _)| selected.families.iter().any(|(other, _)| other == name))
            })
            .map(|f| f.id)
            .collect();
        subsets.into_iter().find_map(|id| self.get(id, c))
    }
}

#[cfg(not(target_os = "linux"))]
fn system_font(request: &Query<'_>, c: Option<char>, generic: Family<'_>) -> Option<Rc<FontFile>> {
    thread_local! {
        static INSTALLED: RefCell<Catalog> = RefCell::new({
            let mut system=Catalog::default();
            system.db.load_system_fonts();
            if cfg!(windows) {
                system.db.set_sans_serif_family("Segoe UI");
                system.db.set_monospace_family("Consolas");
            }
            system
        });
    }
    INSTALLED.with_borrow_mut(|system| {
        if let Some(f) = system.query(request, c) {
            return Some(f);
        }
        if let Some(f) = system.query(
            &Query {
                families: &[generic],
                ..*request
            },
            c,
        ) {
            return Some(f);
        }
        let ids: Vec<_> = system.db.faces().map(|f| f.id).collect();
        ids.into_iter().find_map(|id| system.get(id, c))
    })
}

fn generic_family(family: &str) -> Family<'static> {
    match family.trim().to_ascii_lowercase().as_str() {
        "monospace" | "courier" => Family::Monospace,
        "serif" => Family::Serif,
        _ => Family::SansSerif,
    }
}

// A headless machine may have no system fonts at all. Use the same fallback
// faces, with the same bundled notices, as the editor.
fn bundled(family: &str, c: Option<char>) -> Option<Rc<FontFile>> {
    use epaint_default_fonts::{HACK_REGULAR, NOTO_EMOJI_REGULAR, UBUNTU_LIGHT};
    thread_local! {
        static FACES: RefCell<HashMap<&'static str,Rc<FontFile>>> = RefCell::new(HashMap::new());
    }
    let sans = ("Ubuntu", UBUNTU_LIGHT);
    let mono = ("Hack", HACK_REGULAR);
    let mut choices = [sans, mono, ("Noto Emoji", NOTO_EMOJI_REGULAR)];
    if generic_family(family) == Family::Monospace {
        choices.swap(0, 1)
    }
    FACES.with_borrow_mut(|files| {
        for (name, bytes) in choices {
            let file = files.entry(name).or_insert_with(|| {
                Rc::new(FontFile {
                    family: name.into(),
                    bytes: bytes.to_vec(),
                    index: 0,
                })
            });
            if file.covers(c) {
                return Some(file.clone());
            }
        }
        None
    })
}

// Both declared assets and Fontconfig matches can be web fonts. Reconstruct
// SFNT tables before passing the bytes to fontdb or the text shaper.
fn read_font(path: &std::path::Path) -> Result<Vec<u8>, String> {
    let bytes = std::fs::read(path)
        .map_err(|e| format!("Font asset is missing: {} ({e})", path.display()))?;
    match bytes.get(..4) {
        Some(b"wOFF") => wuff::decompress_woff1(&bytes),
        Some(b"wOF2") => wuff::decompress_woff2(&bytes),
        _ => Ok(bytes),
    }
    .map_err(|e| format!("Cannot decode font {}: {e:?}", path.display()))
}

#[derive(Default)]
pub(super) struct Fonts {
    sources: Vec<(PathBuf, Option<Version>)>,
    emoji: HashMap<char, Option<Rc<FontFile>>>,
    declared: Catalog,
    primary: HashMap<StyleKey, Rc<FontFile>>,
    fallbacks: HashMap<(StyleKey, char), Rc<FontFile>>,
    #[cfg(target_os = "linux")]
    files: HashMap<(PathBuf, u32), Rc<FontFile>>,
}
impl Fonts {
    pub fn active(&self, paths: &[PathBuf]) -> bool {
        self.sources.iter().map(|(path, _)| path).eq(paths)
    }
    pub fn change(&mut self, paths: &[PathBuf]) -> Result<bool, String> {
        if self.active(paths)
            && self
                .sources
                .iter()
                .all(|(path, stamp)| stamp.is_some() && Version::read(path) == *stamp)
        {
            return Ok(false);
        }
        let mut new = Self::default();
        for path in paths {
            new.sources.push((path.clone(), Version::read(path)));
            let bytes = read_font(path)?;
            let before = new.declared.db.len();
            new.declared.db.load_font_data(bytes);
            if new.declared.db.len() == before {
                return Err(format!("Cannot register font asset: {}", path.display()));
            }
        }
        *self = new;
        Ok(true)
    }
    fn lookup(&mut self, key: &StyleKey, c: Option<char>) -> Option<Rc<FontFile>> {
        let style = if key.italic {
            Style::Italic
        } else {
            Style::Normal
        };
        let family = key.family.trim();
        let query = Query {
            families: &[Family::Name(family)],
            weight: Weight(key.weight),
            style,
            ..Query::default()
        };
        if let Some(f) = self.declared.query(&query, c) {
            return Some(f);
        }
        #[cfg(target_os = "linux")]
        let found = self.system_font(key, c);
        #[cfg(not(target_os = "linux"))]
        let found = system_font(&query, c, generic_family(family));
        found.filter(|f| f.covers(c)).or_else(|| bundled(family, c))
    }

    #[cfg(target_os = "linux")]
    fn system_font(&mut self, key: &StyleKey, c: Option<char>) -> Option<Rc<FontFile>> {
        self.load_system_face(system::select(key, c)?)
    }
    #[cfg(target_os = "linux")]
    fn load_system_face(
        &mut self,
        (path, index, family): (PathBuf, u32, String),
    ) -> Option<Rc<FontFile>> {
        if let Some(face) = self.files.get(&(path.clone(), index)) {
            return Some(face.clone());
        }
        let bytes = read_font(&path).ok()?;
        Face::from_slice(&bytes, index)?;
        let face = Rc::new(FontFile {
            family,
            bytes,
            index,
        });
        self.files.insert((path, index), face.clone());
        Some(face)
    }
    pub fn primary(&mut self, font: &Font) -> Result<Rc<FontFile>, String> {
        let key = font.key();
        if let Some(f) = self.primary.get(&key) {
            return Ok(f.clone());
        }
        let face = self
            .lookup(&key, None)
            .ok_or_else(|| format!("No usable font found for '{}'", font.family))?;
        self.primary.insert(key, face.clone());
        Ok(face)
    }
    pub fn emoji(&mut self, c: char) -> Option<Rc<FontFile>> {
        if let Some(file) = self.emoji.get(&c) {
            return file.clone();
        }
        let family = if cfg!(windows) {
            "Segoe UI Emoji"
        } else {
            "emoji"
        };
        let key = StyleKey {
            family: family.into(),
            weight: 400,
            italic: false,
        };
        let matched = self
            .lookup(&key, Some(c))
            .filter(|f| color_glyph::supported(&f.face(&Font::default())));
        self.emoji.insert(c, matched.clone());
        matched
    }

    pub fn fallback(&mut self, font: &Font, c: char, default: &Rc<FontFile>) -> Rc<FontFile> {
        let key = (font.key(), c);
        if let Some(f) = self.fallbacks.get(&key) {
            return f.clone();
        }
        let face = self
            .lookup(&key.0, Some(c))
            .unwrap_or_else(|| default.clone());
        self.fallbacks.insert(key, face.clone());
        face
    }
}

#[cfg(target_os = "linux")]
mod system {
    use super::*;
    use std::ffi::{CStr, CString, c_char, c_void};
    use std::ptr::{NonNull, null_mut};
    type Ptr = *mut c_void;
    unsafe extern "C" {
        fn FcPatternCreate() -> Ptr;
        fn FcPatternDestroy(pattern: Ptr);
        fn FcPatternAddString(pattern: Ptr, name: *const c_char, value: *const u8) -> i32;
        fn FcPatternAddInteger(pattern: Ptr, name: *const c_char, value: i32) -> i32;
        fn FcPatternAddCharSet(pattern: Ptr, name: *const c_char, charset: Ptr) -> i32;
        fn FcPatternGetString(
            pattern: Ptr,
            name: *const c_char,
            index: i32,
            out: *mut *mut u8,
        ) -> i32;
        fn FcPatternGetInteger(pattern: Ptr, name: *const c_char, index: i32, out: *mut i32)
        -> i32;
        fn FcCharSetCreate() -> Ptr;
        fn FcCharSetAddChar(set: Ptr, ch: u32) -> i32;
        fn FcCharSetDestroy(set: Ptr);
        fn FcWeightFromOpenType(value: i32) -> i32;
        fn FcConfigSubstitute(config: Ptr, pattern: Ptr, kind: i32) -> i32;
        fn FcDefaultSubstitute(pattern: Ptr);
        fn FcFontMatch(config: Ptr, pattern: Ptr, result: *mut i32) -> Ptr;
    }
    struct Pattern(NonNull<c_void>);
    impl Drop for Pattern {
        fn drop(&mut self) {
            unsafe {
                FcPatternDestroy(self.0.as_ptr());
            }
        }
    }
    impl Pattern {
        fn string(&self, key: &CStr) -> Option<String> {
            let mut value = null_mut();
            unsafe {
                if FcPatternGetString(self.0.as_ptr(), key.as_ptr(), 0, &mut value) != 0
                    || value.is_null()
                {
                    return None;
                }
                Some(CStr::from_ptr(value.cast()).to_string_lossy().into_owned())
            }
        }
    }
    pub(super) fn select(key: &StyleKey, ch: Option<char>) -> Option<(PathBuf, u32, String)> {
        let family = match key.family.to_ascii_lowercase().as_str() {
            "" | "sans serif" | "sans" => "sans-serif",
            _ => key.family.trim(),
        };
        let family = CString::new(family).ok()?;
        // Fontconfig copies added values and returns a separately owned
        // result. Copy file names before the owning pattern is destroyed.
        unsafe {
            let query = Pattern(NonNull::new(FcPatternCreate())?);
            let q = query.0.as_ptr();
            FcPatternAddString(q, c"family".as_ptr(), family.as_ptr().cast());
            FcPatternAddInteger(
                q,
                c"weight".as_ptr(),
                FcWeightFromOpenType(key.weight as i32),
            );
            FcPatternAddInteger(q, c"slant".as_ptr(), if key.italic { 100 } else { 0 });
            if let Some(c) = ch {
                let cs = NonNull::new(FcCharSetCreate())?.as_ptr();
                FcCharSetAddChar(cs, c as u32);
                FcPatternAddCharSet(q, c"charset".as_ptr(), cs);
                FcCharSetDestroy(cs)
            }
            FcConfigSubstitute(null_mut(), q, 0);
            FcDefaultSubstitute(q);
            let mut result = 0;
            let matched = Pattern(NonNull::new(FcFontMatch(null_mut(), q, &mut result))?);
            let mut index = 0;
            FcPatternGetInteger(matched.0.as_ptr(), c"index".as_ptr(), 0, &mut index);
            Some((
                PathBuf::from(matched.string(c"file")?),
                index as u32 & 0xffff,
                matched.string(c"family")?,
            ))
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[cfg(target_os = "linux")]
    #[test]
    fn fontconfig_web_fonts_are_decoded_and_cached() {
        let mut fonts = Fonts::default();
        for ext in ["woff", "woff2"] {
            let path = PathBuf::from(env!("CARGO_MANIFEST_DIR"))
                .join(format!("../../tests/fixtures/fonts/single-glyph.{ext}"));
            let matched = (path, 0, "Layercake Test".to_owned());
            let file = fonts.load_system_face(matched.clone()).unwrap();
            let face = file.face(&Font::default());
            let glyph = face.glyph_index('X').unwrap();
            assert_eq!(face.glyph_hor_advance(glyph), Some(800));
            assert!(Rc::ptr_eq(&file, &fonts.load_system_face(matched).unwrap()));
        }
    }

    #[test]
    fn same_style_font_subsets_are_checked_before_system_fallback() {
        // Model two @font-face subsets with the same family/style. The
        // first fixture only maps X. The second also supplies Y.
        let mut source = Database::new();
        source.load_font_data(
            wuff::decompress_woff2(include_bytes!(
                "../../../../../tests/fixtures/fonts/single-glyph.woff2"
            ))
            .unwrap(),
        );
        source.load_font_data(
            include_bytes!("../../../../../tests/fixtures/fonts/layercake-color-test.ttf").to_vec(),
        );
        let mut faces = source.faces().cloned();
        let first = faces.next().unwrap();
        let mut second = first.clone();
        second.source = faces.next().unwrap().source;
        let query = Query {
            families: &[Family::Name(&first.families[0].0)],
            ..Query::default()
        };
        for order in [[&first, &second], [&second, &first]] {
            let mut catalog = Catalog::default();
            for face in order {
                catalog.db.push_face_info(face.clone());
            }
            assert!(catalog.query(&query, Some('X')).is_some());
            assert!(catalog.query(&query, Some('Y')).is_some());
            assert!(catalog.query(&query, Some('Z')).is_none());
        }
    }

    #[test]
    fn offline_fallback_uses_the_editors_fonts() {
        let sans = bundled("Sans Serif", None).unwrap();
        assert!(sans.face(&Font::default()).glyph_index('L').is_some());
        assert!(Rc::ptr_eq(
            &sans,
            &bundled("Sans Serif", Some('a')).unwrap()
        ));
        let mono = bundled("monospace", Some('W')).unwrap();
        let face = mono.face(&Font::default());
        assert_eq!(
            face.glyph_hor_advance(face.glyph_index('i').unwrap()),
            face.glyph_hor_advance(face.glyph_index('W').unwrap())
        );
    }
}
