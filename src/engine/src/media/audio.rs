//! Local Preview mixes and transcription audio. Export uses the same mix
//! directly in its muxer, without an intermediate file.
use super::{BLOCK, mix::Mix, native::Result};
use std::path::Path;

pub(crate) fn mix_file(
    session: &mut crate::lua::Session,
    fps: f64,
    first: i32,
    last: i32,
    path: &Path,
) -> Result<bool> {
    let mut mix = Mix::prepare(session, fps, first, last)?;
    if mix.empty() {
        return Ok(false);
    }
    let spec = hound::WavSpec {
        channels: 2,
        sample_rate: 48000,
        bits_per_sample: 32,
        sample_format: hound::SampleFormat::Float,
    };
    let mut writer = hound::WavWriter::create(path, spec)
        .map_err(|e| format!("Cannot open preview audio: {e}"))?;
    let mut block = [[0.; 2]; BLOCK];
    let mut left = mix.count;
    while left > 0 {
        let count = (left as usize).min(BLOCK);
        mix.read(&mut block[..count])?;
        for &value in block[..count].iter().flatten() {
            writer.write_sample(value).map_err(|e| e.to_string())?
        }
        left -= count as i64;
    }
    writer.finalize().map_err(|e| e.to_string())?;
    Ok(true)
}
