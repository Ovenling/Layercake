//! Source loading for composition shaders. Some older projects kept only a
//! compressed collection of target shaders. Recover its desktop GLSL and run
//! the normal compiler and reflection path. Never forward bundled bytecode.
use super::Result;
use flate2::read::ZlibDecoder;
use regex::Regex;
use std::{fs::File, io::Read, path::Path, sync::LazyLock};

const MAX_BYTES: usize = 4 << 20;

pub(crate) fn shader_source(path: &Path) -> Result<String> {
    let read = || -> Result<String> {
        let mut bytes = Vec::new();
        File::open(path)
            .and_then(|file| file.take(MAX_BYTES as u64 + 1).read_to_end(&mut bytes))
            .map_err(|err| err.to_string())?;
        if bytes.len() > MAX_BYTES {
            return Err("Shader source exceeds 4 MiB".into());
        }
        if path
            .extension()
            .is_some_and(|ext| ext.eq_ignore_ascii_case("qsb"))
        {
            return packaged_fragment(&bytes);
        }
        String::from_utf8(bytes).map_err(|_| "Shader source must be UTF-8 GLSL".into())
    };
    read().map_err(|e| format!("Cannot read shader {}: {e}", path.display()))
}

fn packaged_fragment(data: &[u8]) -> Result<String> {
    const ERROR: &str =
        "Expected a packaged fragment with desktop GLSL. Supply the original .frag source instead.";
    let (length, data) = data.split_first_chunk::<4>().ok_or(ERROR)?;
    let size = u32::from_be_bytes(*length) as usize;
    if !(8..=MAX_BYTES).contains(&size) {
        return Err(ERROR.into());
    }
    let mut raw = Vec::new();
    ZlibDecoder::new(data)
        .take(size as u64 + 1)
        .read_to_end(&mut raw)
        .map_err(|_| ERROR)?;
    // Version and stage precede the version-specific reflection table. Stage
    // four is a fragment. Each source record is length-prefixed and followed
    // by the length and name of the entry point.
    if raw.len() != size || raw[4..8] != 4u32.to_be_bytes() {
        return Err(ERROR.into());
    }
    for (pos, _) in raw
        .windows(9)
        .enumerate()
        .filter(|(_, x)| *x == b"#version ")
    {
        if pos < 20 {
            continue;
        }
        let key = &raw[pos - 20..pos];
        let word = |n: usize| u32::from_be_bytes(key[n..n + 4].try_into().unwrap());
        let version = word(4);
        if word(0) != 1 || !(330..=460).contains(&version) || word(8) != 0 || word(12) != 0 {
            continue;
        }
        let Some(end) = pos.checked_add(word(16) as usize).filter(|&i| i <= size) else {
            continue;
        };
        if !raw[end..].starts_with(b"\0\0\0\x04main") {
            continue;
        }
        let text = std::str::from_utf8(&raw[pos..end]).map_err(|_| ERROR)?;
        let Some((first, body)) = text.split_once('\n') else {
            continue;
        };
        if first.split_whitespace().nth(1).and_then(|v| v.parse().ok()) == Some(version) {
            return desktop_source(body);
        }
    }
    Err(ERROR.into())
}

// Legacy desktop shaders emitted the uniform block as a struct instance
// and omitted the descriptor numbers. Restore the original Layercake layout.
fn desktop_source(body: &str) -> Result<String> {
    static BLOCK: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(r"(?s)\bstruct\s+(\w+)\s*(\{[^{}]+\})\s*;\s*uniform\s+(\w+)\s+(\w+)\s*;")
            .unwrap()
    });
    static INPUT: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"(?m)^in\s+vec2\s+(\w+)\s*;").unwrap());
    static SAMPLER: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"(?m)^uniform\s+sampler2D\s+(\w+)\s*;").unwrap());
    let header = "#version 450\n";
    let mut source = body.to_owned();
    if let Some(caps) = BLOCK.captures(body) {
        if caps[1] != caps[3] {
            return Err("Unrecognized shader uniforms. Supply a .frag source.".into());
        }
        source = BLOCK
            .replace(body, "layout(std140,binding=0) uniform $1 $2 $4;")
            .into_owned();
    }
    let source = INPUT.replace(&source, "layout(location=0) in vec2 $1;");
    if SAMPLER.find_iter(&source).nth(1).is_some() {
        return Err("Packaged shaders with multiple unbound textures need a .frag source.".into());
    }
    let source = SAMPLER.replace(&source, "layout(binding=1) uniform sampler2D $1;");
    Ok(format!("{header}{source}"))
}

#[cfg(test)]
mod tests {
    use super::*;
    use flate2::{Compression, write::ZlibEncoder};
    use std::io::Write;

    fn bundle(src: &str, stage: u32) -> Vec<u8> {
        let mut data = Vec::new();
        for word in [9, stage, 1, 330, 0, 0, src.len() as u32] {
            data.extend_from_slice(&word.to_be_bytes())
        }
        data.extend_from_slice(src.as_bytes());
        data.extend_from_slice(b"\0\0\0\x04main");
        let mut encoder = ZlibEncoder::new(
            (data.len() as u32).to_be_bytes().to_vec(),
            Compression::fast(),
        );
        encoder.write_all(&data).unwrap();
        encoder.finish().unwrap()
    }

    #[test]
    fn recover_source_and_recompile_before_use() {
        let src = "#version 330\nstruct buf {mat4 qt_Matrix;float qt_Opacity;};\nuniform buf u;\nuniform sampler2D inputTexture;\nin vec2 uv;\nlayout(location=0) out vec4 color;\nvoid main(){color=texture(inputTexture,uv)*u.qt_Opacity;}\n";
        let glsl = packaged_fragment(&bundle(src, 4)).unwrap();
        let words = crate::gpu::spirv("migrated.frag", &glsl).unwrap();
        let layout = crate::gpu::reflect::layout(&words).unwrap();
        assert_eq!(layout.bindings.get(&0), Some(&crate::gpu::Kind::Uniform));
        assert_eq!(layout.bindings.get(&1), Some(&crate::gpu::Kind::Sampled));
        assert_eq!(layout.members.len(), 2);
        assert!(packaged_fragment(&bundle(src, 0)).is_err());
        assert!(packaged_fragment(&bundle("invalid", 4)).is_err());
        let mut data = bundle(src, 4);
        data[..4].fill(0xff);
        assert!(packaged_fragment(&data).is_err());
    }
}
