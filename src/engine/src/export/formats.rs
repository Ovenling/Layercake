//! Container validation shared by command-line parsing and encoder setup.
use std::path::Path;

pub fn audio_format(path: &Path) -> Result<(&'static str, i32), &'static str> {
    let suffix = path.extension().unwrap_or_default().to_string_lossy();
    match suffix.to_ascii_lowercase().as_str() {
        "wav" => Ok(("pcm_s24le", 0)),
        "flac" => Ok(("flac", 0)),
        "mp3" => Ok(("libmp3lame", 0)),
        "m4a" => Ok(("aac", 192_000)),
        "opus" | "ogg" => Ok(("libopus", 192_000)),
        _ => Err("Audio output requires .wav, .flac, .mp3, .m4a, .opus, or .ogg."),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn extension_drives_audio_muxer() {
        for (ext, codec, rate) in [
            ("wav", "pcm_s24le", 0),
            ("FLAC", "flac", 0),
            ("mp3", "libmp3lame", 0),
            ("M4A", "aac", 192000),
            ("ogg", "libopus", 192000),
            ("opus", "libopus", 192000),
        ] {
            assert_eq!(
                audio_format(Path::new(&format!("some dir/音声.{ext}"))),
                Ok((codec, rate))
            );
        }
        assert!(audio_format(Path::new("track.mp4")).is_err());
    }
}
