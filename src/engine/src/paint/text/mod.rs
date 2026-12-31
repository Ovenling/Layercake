//! Text shaping for measurements, editable outlines and scene paint.
//! Shared layout keeps selection offsets and visible text in the same units.
mod color_glyph;
pub(crate) mod draw;
mod fonts;
pub(crate) mod rich;
use super::super::geometry::{Path as Outline, Point, Rect, pt};
use fonts::{FontFile, Fonts, StyleKey};
use rustybuzz::{
    Direction, Feature, UnicodeBuffer,
    ttf_parser::{GlyphId, OutlineBuilder, Tag},
};
use std::{cell::RefCell, collections::HashMap, ops::Range, path::PathBuf, rc::Rc};
use unicode_segmentation::UnicodeSegmentation;

#[derive(Debug, Clone)]
pub(crate) struct Font {
    pub family: String,
    pub size: f64,
    pub weight: u16,
    pub italic: bool,
    pub spacing: f64,
    pub stretch: f64,
    pub ligatures: bool,
}
impl Default for Font {
    fn default() -> Self {
        Self {
            family: "Sans Serif".into(),
            size: 32.,
            weight: 400,
            italic: false,
            spacing: 0.,
            stretch: 1.,
            ligatures: false,
        }
    }
}
impl Font {
    fn key(&self) -> StyleKey {
        StyleKey {
            family: self.family.clone(),
            weight: self.weight,
            italic: self.italic,
        }
    }
}
pub(crate) struct OutlineSink {
    pub(crate) path: Outline,
    pub(crate) origin: Point,
    pub(crate) sx: f64,
    pub(crate) sy: f64,
}
impl OutlineSink {
    fn p(&self, x: f32, y: f32) -> Point {
        pt(
            self.origin.x + f64::from(x) * self.sx,
            self.origin.y - f64::from(y) * self.sy,
        )
    }
}
impl OutlineBuilder for OutlineSink {
    fn move_to(&mut self, x: f32, y: f32) {
        self.path.move_to(self.p(x, y))
    }
    fn line_to(&mut self, x: f32, y: f32) {
        self.path.line_to(self.p(x, y))
    }
    fn quad_to(&mut self, x: f32, y: f32, xx: f32, yy: f32) {
        self.path.quad_to(self.p(x, y), self.p(xx, yy))
    }
    fn curve_to(&mut self, x: f32, y: f32, x2: f32, y2: f32, xx: f32, yy: f32) {
        self.path
            .cubic_to(self.p(x, y), self.p(x2, y2), self.p(xx, yy))
    }
    fn close(&mut self) {
        self.path.close()
    }
}

#[derive(Default)]
pub(crate) struct Shaped {
    pub family: String,
    pub width: f64,
    pub ascent: f64,
    pub descent: f64,
    pub glyphs: Vec<Cluster>,
}
#[derive(Clone)]
pub(crate) struct Cluster {
    pub bytes: Range<usize>,
    pub left: f64,
    pub right: f64,
    pub rtl: bool,
    pub path: Outline,
    colors: Vec<color_glyph::Layer>,
}
impl Shaped {
    pub fn height(&self) -> f64 {
        self.ascent + self.descent
    }
    fn color_layers(&self) -> Vec<color_glyph::Layer> {
        self.glyphs
            .iter()
            .flat_map(|g| g.colors.iter().cloned())
            .collect()
    }
    pub fn outline(&self) -> Outline {
        let mut path = Outline::with_rule(true);
        for g in &self.glyphs {
            path.append(&g.path)
        }
        path
    }
    pub fn range(&self, text: &str, range: Range<usize>) -> (Outline, f64, f64) {
        let mut result = Outline::with_rule(true);
        let mut start = None;
        let mut end = None;
        let first = self.glyphs.partition_point(|g| g.bytes.end <= range.start);
        for g in self.glyphs[first..]
            .iter()
            .take_while(|g| g.bytes.start < range.end)
        {
            let (a, b) = if g.rtl {
                (g.right, g.left)
            } else {
                (g.left, g.right)
            };
            let cursor = |offset: usize| {
                if offset <= g.bytes.start {
                    return a;
                }
                if offset >= g.bytes.end {
                    return b;
                }
                let n = text[g.bytes.clone()].graphemes(true).count().max(1);
                a + (b - a)
                    * (text[g.bytes.start..offset].graphemes(true).count() as f64 / n as f64)
            };
            let (first, last) = (cursor(range.start), cursor(range.end));
            start.get_or_insert(first);
            end = Some(last);
            if range.start <= g.bytes.start && g.bytes.end <= range.end {
                result.append(&g.path)
            } else if !g.path.is_empty() {
                let mut clip = Outline::default();
                clip.rectangle(
                    Rect {
                        x: first.min(last),
                        y: -self.height(),
                        width: (last - first).abs(),
                        height: 3. * self.height(),
                    },
                    pt(0., 0.),
                );
                result.append(&g.path.combine(&clip, "intersect"))
            }
        }
        (result, start.unwrap_or_default(), end.unwrap_or_default())
    }
}

#[derive(Hash, Eq, PartialEq)]
struct Key {
    style: StyleKey,
    size: u64,
    spacing: u64,
    stretch: u64,
    ligatures: bool,
    text: String,
    outline: bool,
}

#[derive(Default)]
struct Cache {
    fonts: Fonts,
    shapes: HashMap<Key, Rc<Shaped>>,
    bytes: usize,
}
thread_local! {
    static CACHE:RefCell<Cache>=RefCell::new(Cache::default());
}

/// A new session can register fonts successfully and then fail in its Lua
/// setup or first frame. Restore the live faces and layouts together on
/// failure. The original files may already have been replaced on disk.
pub(crate) fn try_reload<T>(load: impl FnOnce() -> Result<T, String>) -> Result<T, String> {
    let previous = CACHE.take();
    let result = load();
    if result.is_err() {
        CACHE.set(previous);
    }
    result
}

pub(crate) fn set_fonts(paths: &[PathBuf]) -> Result<(), String> {
    CACHE.with_borrow_mut(|c| {
        if c.fonts.change(paths)? {
            c.shapes.clear();
            c.bytes = 0
        }
        Ok(())
    })
}
// A session load or scene reset checks file versions. Between resets keep
// using the validated faces, even if a file is being rewritten on disk.
pub(crate) fn ensure_fonts(paths: &[PathBuf]) -> Result<(), String> {
    if CACHE.with_borrow(|cache| cache.fonts.active(paths)) {
        Ok(())
    } else {
        set_fonts(paths)
    }
}
pub(crate) fn shape(text: &str, font: &Font, outline: bool) -> Result<Rc<Shaped>, String> {
    if !font.size.is_finite()
        || font.size <= 0.
        || font.size > 65536.
        || !font.spacing.is_finite()
        || !font.stretch.is_finite()
    {
        return Err("Invalid font metrics".into());
    }
    CACHE.with_borrow_mut(|cache| {
        let key = Key {
            style: font.key(),
            size: font.size.to_bits(),
            spacing: font.spacing.to_bits(),
            stretch: font.stretch.to_bits(),
            ligatures: font.ligatures,
            text: text.to_string(),
            outline,
        };
        if let Some(v) = cache.shapes.get(&key) {
            return Ok(v.clone());
        }
        let value = Rc::new(layout(&mut cache.fonts, text, font, outline)?);
        let cost = key.text.len()
            + key.style.family.len()
            + 256
            + value
                .glyphs
                .iter()
                .map(|g| {
                    g.path.elements().len() * 24
                        + 160
                        + g.colors
                            .iter()
                            .map(color_glyph::Layer::bytes)
                            .sum::<usize>()
                })
                .sum::<usize>();
        if cost <= 8 << 20 {
            if cache.bytes + cost > 16 << 20 {
                cache.shapes.clear();
                cache.bytes = 0
            }
            cache.bytes += cost;
            cache.shapes.insert(key, value.clone());
        }
        Ok(value)
    })
}

struct Run {
    font: Rc<FontFile>,
    range: Range<usize>,
    rtl: bool,
}
fn runs(fonts: &mut Fonts, style: &Font, base: &Rc<FontFile>, text: &str) -> Vec<Run> {
    if text.is_empty() {
        return vec![];
    }
    let face = base.face(style);
    let bidi = unicode_bidi::BidiInfo::new(text, None);
    let mut runs: Vec<Run> = Vec::new();
    for paragraph in &bidi.paragraphs {
        let (levels, visual) = bidi.visual_runs(paragraph, paragraph.range.clone());
        for range in visual {
            let rtl = levels[range.start].is_rtl();
            let first = runs.len();
            for (i, g) in text[range.clone()].grapheme_indices(true) {
                let file = if !color_glyph::supported(&face)
                    && let Some(c) = color_glyph::emoji(g)
                    && let Some(emoji) = fonts.emoji(c)
                {
                    emoji
                } else if let Some(c) = g.chars().find(|&c| {
                    !c.is_control()
                        && c != '\u{200d}'
                        && c != '\u{fe0f}'
                        && face.glyph_index(c).is_none()
                }) {
                    fonts.fallback(style, c, base)
                } else {
                    base.clone()
                };
                let start = range.start + i;
                if runs.len() > first
                    && let Some(last) = runs.last_mut()
                    && Rc::ptr_eq(&file, &last.font)
                    && g != "\t"
                    && &text[last.range.clone()] != "\t"
                {
                    last.range.end = start + g.len();
                } else {
                    runs.push(Run {
                        font: file,
                        range: start..start + g.len(),
                        rtl,
                    })
                }
            }
            if rtl {
                runs[first..].reverse()
            }
        }
    }
    runs
}
// The composition format uses 26.6 fixed-point advances. Quantize each
// advance before adding the next one so long lines do not drift.
fn px(x: f64) -> f64 {
    (x * 64.).trunc() / 64.
}
fn metrics(face: &rustybuzz::Face<'_>, size: f64) -> (f64, f64) {
    let scale = size / f64::from(face.units_per_em());
    (
        px(f64::from(face.ascender()) * scale),
        px(-f64::from(face.descender()) * scale),
    )
}
fn layout(fonts: &mut Fonts, text: &str, font: &Font, outline: bool) -> Result<Shaped, String> {
    let base = fonts.primary(font)?;
    let (ascent, descent) = metrics(&base.face(font), font.size);
    let mut shaped = Shaped {
        family: base.family.clone(),
        ascent,
        descent,
        ..Default::default()
    };
    let runs = runs(fonts, font, &base, text);
    for run in &runs {
        if !Rc::ptr_eq(&run.font, &base) {
            let (a, d) = metrics(&run.font.face(font), font.size);
            shaped.ascent = shaped.ascent.max(a);
            shaped.descent = shaped.descent.max(d);
        }
    }
    let features = [b"liga", b"clig", b"calt", b"dlig"]
        .map(|k| Feature::new(Tag::from_bytes(k), u32::from(font.ligatures), ..));
    for run in runs {
        let span = &text[run.range.clone()];
        if span == "\t" {
            let next = (shaped.width / 80.).floor() * 80. + 80.;
            shaped.glyphs.push(Cluster {
                bytes: run.range,
                left: shaped.width,
                right: next,
                rtl: run.rtl,
                path: Outline::default(),
                colors: vec![],
            });
            shaped.width = next;
            continue;
        }
        let face = run.font.face(font);
        let scale = font.size / face.units_per_em() as f64;
        let sx = scale * font.stretch;
        let mut buffer = UnicodeBuffer::new();
        buffer.push_str(span);
        buffer.set_direction(if run.rtl {
            Direction::RightToLeft
        } else {
            Direction::LeftToRight
        });
        buffer.guess_segment_properties();
        let color = color_glyph::supported(&face);
        // Emoji sequences are indivisible graphemes even if discretionary
        // Latin ligatures have been turned off for the surrounding text.
        let result = rustybuzz::shape(&face, if color { &[] } else { &features }, buffer);
        let mut images = HashMap::new();
        let mut starts: Vec<_> = result
            .glyph_infos()
            .iter()
            .map(|v| v.cluster as usize)
            .collect();
        starts.push(span.len());
        starts.sort_unstable();
        starts.dedup();
        for (i, (info, pos)) in result
            .glyph_infos()
            .iter()
            .zip(result.glyph_positions())
            .enumerate()
        {
            let index = info.cluster as usize;
            let Some(&end) = starts.get(starts.partition_point(|&s| s <= index)) else {
                continue;
            };
            let gid = GlyphId(info.glyph_id as u16);
            let nominal = face.glyph_hor_advance(gid).unwrap_or(0) as f64;
            let kern = pos.x_advance as f64 - nominal;
            let extra = if result
                .glyph_infos()
                .get(i + 1)
                .is_some_and(|g| g.cluster == info.cluster)
            {
                0.
            } else {
                font.spacing
            };
            let advance = px(nominal * sx) + (kern * sx * 64.).round() / 64. + px(extra);
            let left = shaped.width;
            let right = left + advance;
            let mut path = Outline::default();
            let mut colors = vec![];
            if outline {
                let mut sink = OutlineSink {
                    path: Outline::with_rule(true),
                    origin: pt(
                        left + pos.x_offset as f64 * sx,
                        shaped.ascent - pos.y_offset as f64 * scale,
                    ),
                    sx,
                    sy: scale,
                };
                if color {
                    colors = color_glyph::layers(&face, gid, font, sink.origin, &mut images);
                }
                if colors.is_empty() {
                    face.outline_glyph(gid, &mut sink);
                    path = sink.path;
                }
            }
            shaped.width = right;
            let bytes = run.range.start + index..run.range.start + end;
            if let Some(prev) = shaped.glyphs.last_mut()
                && prev.bytes == bytes
            {
                prev.right = right;
                prev.colors.extend(colors);
                prev.path.append(&path)
            } else {
                shaped.glyphs.push(Cluster {
                    bytes,
                    left,
                    right,
                    rtl: run.rtl,
                    path,
                    colors,
                })
            }
        }
    }
    shaped.glyphs.sort_by_key(|g| g.bytes.start);
    Ok(shaped)
}

pub(crate) fn width(text: &str, font: &Font) -> Result<f64, String> {
    Ok(shape(text, font, false)?.width)
}
pub(crate) fn wrap(text: &str, font: &Font, limit: f64) -> Result<Vec<String>, String> {
    let mut lines = vec![];
    for paragraph in text.split('\n') {
        let shaped = shape(paragraph, font, false)?;
        if shaped.width <= limit || shaped.glyphs.is_empty() {
            lines.push(paragraph.trim().into());
            continue;
        }
        let breaks: std::collections::HashSet<_> = unicode_linebreak::linebreaks(paragraph)
            .map(|(i, _)| i)
            .collect();
        let mut start = 0;
        let g = &shaped.glyphs;
        while start < g.len() {
            let mut last = None;
            let mut end = start;
            let mut sum = 0.;
            while end < g.len() {
                let glyph = &g[end];
                let width = glyph.right - glyph.left;
                if sum + width > limit
                    && end > start
                    && !paragraph[glyph.bytes.clone()].trim().is_empty()
                {
                    break;
                }
                sum += width;
                end += 1;
                if breaks.contains(&glyph.bytes.end) {
                    last = Some(end)
                }
            }
            if end < g.len() {
                end = last.unwrap_or(end).max(start + 1)
            }
            lines.push(
                paragraph[g[start].bytes.start..g[end - 1].bytes.end]
                    .trim()
                    .to_owned(),
            );
            start = end;
        }
    }
    Ok(lines)
}
