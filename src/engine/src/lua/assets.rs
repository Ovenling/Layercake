//! Cached composition assets. Commit a download only after validating its
//! length, status and signature. The manifest contains local paths only.
use super::*;
use regex::Regex;
use sha2::{Digest, Sha256};
use std::sync::LazyLock;
use std::{fs, io::Read};
use url::Url;

pub(crate) fn cache_root() -> PathBuf {
    std::env::var_os("XDG_CACHE_HOME")
        .filter(|v| !v.is_empty())
        .map(PathBuf::from)
        .or_else(|| std::env::var_os("LOCALAPPDATA").map(|dir| PathBuf::from(dir).join("cache")))
        .or_else(|| std::env::var_os("HOME").map(|home| PathBuf::from(home).join(".cache")))
        .unwrap_or_else(std::env::temp_dir)
        .join("ing.ovenl.layercake")
}

fn font_file(path: &Path) -> bool {
    let mut head = [0; 4];
    fs::File::open(path)
        .and_then(|mut f| f.read_exact(&mut head))
        .is_ok()
        && matches!(
            &head,
            b"\0\x01\0\0" | b"OTTO" | b"ttcf" | b"true" | b"wOFF" | b"wOF2"
        )
}

fn valid(path: &Path, kind: &str, limit: u64) -> bool {
    fs::metadata(path)
        .is_ok_and(|m| m.is_file() && m.len() <= limit && (m.len() != 0 || kind == "file"))
        && match kind {
            "font" => font_file(path),
            "css" => fs::read_to_string(path).is_ok_and(|s| s.contains("@font-face")),
            _ => true,
        }
}
fn fetch(url: &Url, kind: &str) -> Result<PathBuf> {
    let (prefix, limit) = match kind {
        "font" => ("font", 32 << 20),
        "css" => ("css", 2 << 20),
        "image" => ("asset", 256 << 20),
        "video" => ("asset", 4u64 << 30),
        _ => ("asset", 1 << 30),
    };
    let dir = cache_root().join(if prefix == "asset" {
        "assets"
    } else {
        "font-assets"
    });
    fs::create_dir_all(&dir).map_err(|e| format!("Could not create asset cache: {e}"))?;
    let ext = Path::new(url.path())
        .extension()
        .and_then(|v| v.to_str())
        .filter(|v| v.len() <= 12 && !v.is_empty() && v.bytes().all(|c| c.is_ascii_alphanumeric()))
        .unwrap_or(if prefix == "font" { "font" } else { "bin" })
        .to_ascii_lowercase();
    let hash = Sha256::digest(format!("{prefix}-v1:{url}"));
    let target = dir.join(format!(
        "{hash:x}.{}",
        if kind == "css" { "css" } else { &ext }
    ));
    if valid(&target, kind, limit) {
        return Ok(target);
    }
    let mut tmp = tempfile::NamedTempFile::new_in(&dir).map_err(|e| e.to_string())?;
    let mut request = http::Request::new(url.clone());
    request.limit = limit;
    let agent = if kind == "css" {
        "Mozilla/5.0 (Windows NT 6.1; rv:3.0) Gecko/20100115 Firefox/3.0"
    } else {
        "Layercake/0.3"
    };
    request.headers.push(("User-Agent".into(), agent.into()));
    let response = request
        .perform(tmp.as_file_mut())
        .map_err(|e| format!("Could not preload {kind} asset {url}: {e}"))?;
    if !(200..300).contains(&response.status) || !valid(tmp.path(), kind, limit) {
        return Err(format!(
            "Could not preload {kind} asset {url}: invalid data or HTTP status {}",
            response.status
        ));
    }
    tmp.persist(&target).map_err(|e| e.to_string())?;
    Ok(target)
}
fn stylesheet(url: &Url, fonts: &mut Vec<PathBuf>) -> Result<()> {
    static FACE: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"@font-face\s*\{([^}]*)\}").unwrap());
    static SOURCE: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r#"url\(\s*['"]?([^)'"\s]+)['"]?\s*\)"#).unwrap());
    let css = fs::read_to_string(fetch(url, "css")?).map_err(|e| e.to_string())?;
    let mut seen = false;
    for face in FACE.captures_iter(&css) {
        seen = true;
        let mut error = Some(format!("No readable font in {url}"));
        for captures in SOURCE.captures_iter(&face[1]) {
            let Ok(candidate) = url.join(&captures[1]) else {
                continue;
            };
            if url.scheme() == "https" && candidate.scheme() != "https" {
                continue;
            }
            match fetch(&candidate, "font") {
                Ok(p) => {
                    if !fonts.contains(&p) {
                        fonts.push(p)
                    }
                    error = None;
                    break;
                }
                Err(e) => error = Some(e),
            }
        }
        if let Some(e) = error {
            return Err(format!("Could not preload font face from {url}: {e}"));
        }
    }
    if !seen {
        return Err(format!("Font stylesheet has no font faces: {url}"));
    }
    Ok(())
}
pub(super) fn resolve(root: &Path, assets: &Json) -> Result<(Json, Vec<PathBuf>)> {
    let mut files = json!({});
    let mut fonts = vec![];
    if assets.is_null() || assets.as_object().is_some_and(|m| m.is_empty()) {
        return Ok((files, fonts));
    }
    for item in assets
        .as_array()
        .ok_or("Composition assets must be an array.")?
    {
        if !item.is_object() {
            return Err("Each asset must be an object.".into());
        }
        let kind = item["type"].as_str().unwrap_or_default();
        if !matches!(kind, "font" | "image" | "video" | "file") {
            return Err("Unsupported asset type; expected font, image, video, or file.".into());
        }
        let source = item["src"]
            .as_str()
            .filter(|s| !s.is_empty())
            .ok_or_else(|| format!("{kind} asset requires src."))?;
        let path = if !Path::new(source).is_absolute()
            && let Ok(url) = Url::parse(source)
        {
            if !matches!(url.scheme(), "http" | "https") {
                return Err(format!(
                    "{kind} asset requires a local path or HTTP(S) URL: {source}"
                ));
            }
            if kind == "font"
                && (matches!(url.path(), "/css" | "/css2")
                    || url.path().to_ascii_lowercase().ends_with(".css"))
            {
                stylesheet(&url, &mut fonts)?;
                continue;
            }
            fetch(&url, kind)?
        } else {
            root.join(source)
        };
        if kind == "font" {
            if !font_file(&path) {
                return Err(format!(
                    "Font asset is not a readable TrueType, OpenType, WOFF, or WOFF2 font: {}",
                    path.display()
                ));
            }
            if !fonts.contains(&path) {
                fonts.push(path)
            }
        } else {
            if !path.is_file() || fs::File::open(&path).is_err() {
                return Err(format!(
                    "{kind} asset is missing or unreadable: {}",
                    path.display()
                ));
            }
            files[source] = json!(path)
        }
    }
    Ok((files, fonts))
}
