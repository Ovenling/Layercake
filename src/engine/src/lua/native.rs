//! Host-specific Lua functions. Captured names are matched against known
//! operations. User code cannot supply a native function pointer.
use super::*;
use crate::paint::color;
use std::ffi::CStr;

impl Stack<'_> {
    pub(super) fn native(&self, key: &str, operation: &str) -> Result<()> {
        self.push_string(key);
        self.push_string(operation);
        self.closure(-1, 1);
        self.cache(-3);
        Ok(())
    }
}
pub(super) fn bind(l: &Stack<'_>, name: &CStr, op: &str) -> Result<()> {
    l.native(name.to_str().map_err(|e| e.to_string())?, op)
}
pub(super) fn install(l: &Stack<'_>) -> Result<()> {
    for key in [
        "_video_info",
        "_animation_info",
        "_smoke_gradient",
        "_math_color",
        "_lucide_path",
        "_qr_path",
        "_qr_matrix",
        "_path_label_gap",
        "_path_rect_gaps",
        "_path_from_svg",
        "path",
        "polyline",
        "connector",
        "diagram_shape",
        "morph",
        "highlight_code",
        "code_languages",
        "code_themes",
        "shapes",
        "latex",
        "fit_text",
        "measure_text",
        "measure_rich_text",
    ] {
        l.native(key, key)?
    }
    for (key, entries) in [
        (c"media", &["animation_info"][..]),
        (c"_sfx", &["_source"]),
        (
            c"captions",
            &[
                "parse_srt",
                "load_srt",
                "to_srt",
                "save_srt",
                "group",
                "track",
                "transcribe",
            ],
        ),
        (
            c"data",
            &[
                "load",
                "array",
                "from_json",
                "from_yaml",
                "from_toml",
                "from_csv",
                "to_json",
                "to_yaml",
                "to_toml",
                "to_csv",
            ],
        ),
        (
            c"http",
            &["request", "get", "post", "put", "patch", "delete", "head"],
        ),
    ] {
        l.table();
        for &entry in entries {
            l.native(entry, &format!("{}.{entry}", key.to_string_lossy()))?;
        }
        if key == c"data" {
            data::install(l)?
        }
        l.set(-2, key)?;
    }
    Ok(())
}
pub(super) fn dispatch(l: &Stack<'_>, _: usize) -> Result<i32> {
    let key = l.utf8(l.up(1))?.to_owned();
    let name = key.as_str();
    match name {
        #[cfg(windows)]
        "lua_file_searcher" => return find_file(l),
        "_smoke_gradient" => {
            let mut c = color::parse(l.utf8(1)?).ok_or("smoke requires valid colors")?;
            let alpha = c[3] as f64;
            let stops =
                [(0, 1.), (30, 0.55), (60, 0.14), (85, 0.025), (100, 0.)].map(|(stop, t)| {
                    c[3] = (alpha * t).round() as u8;
                    format!("{} {stop}%", color::hex(c))
                });
            l.push_string(&format!("radial-gradient({})", stops.join(", ")))
        }
        "_math_color" => {
            let c = color::parse(l.utf8(1)?).ok_or("Invalid formula highlight color")?;
            l.push_string(&color::hex(c))
        }
        "_sfx._source" => {
            if l.kind(1) != TABLE {
                return Err("sounds expect an options table".into());
            }
            values::check_sound(l, 1, 0)?;
            let mut spec = l.json(1)?;
            if !spec.is_object() {
                return Err("sounds expect named options".into());
            }
            crate::media::check_sounds(&spec)?;
            spec["__layercake_type"] = "audio_sounds".into();
            l.push_json(&spec)?
        }
        "image_info" | "_video_info" | "_animation_info" | "media.animation_info" => {
            let src = l.utf8(1)?;
            let path = l.root().join(src);
            let result = match name {
                "image_info" => crate::media::image_info(&path),
                "_video_info" => crate::media::video_info(&path),
                _ => crate::media::animation_info(&path, l.utf8(2)?),
            };
            match result {
                Ok(info) => l.push_json(&info)?,
                Err(err) => l.push_string(&err),
            }
        }
        "highlight_code" | "code_languages" | "code_themes" => return highlight::call(l, name),
        "latex" => return math::call(l),
        "fit_text" | "measure_text" | "measure_rich_text" | "shapes" => {
            return super::text::call(l, name);
        }
        _ if name.starts_with("http.") => return http::call(l, &name[5..]),
        _ if name.starts_with("captions.") => return captions::call(l, &name[9..]),
        _ if name.starts_with("data.") => return data::call(l, &name[5..]),
        _ => return path::call(l, name),
    }
    Ok(1)
}

#[cfg(windows)]
fn find_file(l: &Stack<'_>) -> Result<i32> {
    let module = l.utf8(1)?.replace('.', "\\");
    l.global(c"package");
    l.get(-1, c"path")?;
    let templates = l.utf8(-1)?.to_owned();
    l.pop(2);
    let mut message = String::new();
    for template in templates.split(';').filter(|path| !path.is_empty()) {
        // The question mark in a verbatim Windows path prefix belongs
        // to the volume name. Only substitute Lua's module placeholders.
        let file = if let Some(path) = template.strip_prefix(r"\\?\") {
            format!(r"\\?\{}", path.replace('?', &module).replace('/', "\\"))
        } else {
            template.replace('?', &module)
        };
        let path = Path::new(&file);
        if path.is_file() {
            l.file(path)?;
            l.push_string(&file);
            return Ok(2);
        }
        message.push_str(&format!("\n\tno file '{file}'"));
    }
    l.push_string(&message);
    Ok(1)
}
