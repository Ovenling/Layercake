use super::*;
use sha2::{Digest, Sha256};

#[test]
fn analyzer_hashes_decoded_samples_and_reuses_only_matching_settings() {
    let root = Workspace::new();
    root.tone("0.25");
    let analyze = |fft: &str| {
        success(root.app(ANALYZE).args([
            "tone.wav",
            "--output",
            "analysis.json",
            "--fps",
            "24",
            "--sample-rate",
            "24000",
            "--fft-size",
            fft,
            "--cache-dir",
            "cache",
        ]))
    };
    analyze("1024");
    let bytes = root.read("analysis.json");
    let result: Json = serde_json::from_slice(&bytes).unwrap();
    assert_eq!(result["frameCount"], 6);
    assert_eq!(result["fps"], 24.);
    assert_eq!(result["sampleRate"], 24000);
    assert_eq!(result["fftSize"], 1024);
    let reference = root.ffmpeg(&[
        "-i",
        "tone.wav",
        "-vn",
        "-ac",
        "1",
        "-ar",
        "24000",
        "-f",
        "f32le",
        "-acodec",
        "pcm_f32le",
        "-",
    ]);
    assert_eq!(
        result["sourceHash"],
        format!("{:x}", Sha256::digest(reference))
    );
    let count = || fs::read_dir(root.path("cache")).unwrap().count();
    assert_eq!(count(), 1);
    let cached = analyze("1024");
    assert!(String::from_utf8_lossy(&cached.stdout).contains("Cached analysis"));
    assert_eq!(root.read("analysis.json"), bytes);
    for (source, extra) in [
        ("missing.wav", &[][..]),
        ("tone.wav", &["--fft-size", "33"]),
        ("tone.wav", &["--fps", "0"]),
        ("tone.wav", &["--sample-rate", "-1"]),
    ] {
        failure(
            root.app(ANALYZE)
                .args([source, "-o", "analysis.json"])
                .args(extra),
        );
        assert_eq!(root.read("analysis.json"), bytes);
    }
    analyze("2048");
    assert_eq!(count(), 2);
    assert_ne!(root.read("analysis.json"), bytes);
}

fn samples(root: &Workspace, name: &str) -> Vec<f32> {
    root.ffmpeg(&[
        "-xerror", "-i", name, "-map", "0:a", "-ac", "1", "-ar", "48000", "-f", "f32le", "-",
    ])
    .chunks_exact(4)
    .map(|b| f32::from_le_bytes(b.try_into().unwrap()))
    .collect()
}
fn energy(data: &[f32]) -> f32 {
    data.iter().map(|v| v * v).sum::<f32>() / data.len() as f32
}

#[test]
fn audio_only_containers_fades_and_looped_overrides() {
    let root = Workspace::demo();
    for file in [
        "audio.wav",
        "audio.flac",
        "audio.mp3",
        "audio.m4a",
        "audio.opus",
        "audio.ogg",
    ] {
        let out = success(
            root.command()
                .args(["--frames", "0:9", "--audio-output", file]),
        );
        assert!(String::from_utf8_lossy(&out.stdout).contains("without rendering video frames"));
        let info = root.probe(file);
        let streams = info["streams"].as_array().unwrap();
        assert_eq!(streams.len(), 1);
        assert_eq!(streams[0]["codec_type"], "audio");
        let duration = info["format"]["duration"]
            .as_str()
            .unwrap()
            .parse::<f64>()
            .unwrap();
        assert!((duration - 1.).abs() < 0.12, "{file}: {duration}");
    }
    let wav = samples(&root, "audio.wav");
    assert_eq!(wav.len(), 48000);
    let center = energy(&wav[24000..25000]);
    assert!(center > 5. * energy(&wav[1000..2000]) && center > 5. * energy(&wav[46500..47500]));
    root.ffmpeg(&[
        "-f",
        "lavfi",
        "-i",
        "sine=frequency=880:sample_rate=48000:duration=0.125",
        "loop.wav",
    ]);
    for output in ["looped.wav", "looped.mp4"] {
        let option = if output.ends_with("wav") {
            "--audio-output"
        } else {
            "--video-output"
        };
        success(
            root.command()
                .args(["--frames", "0:9", "--audio", "loop.wav", option, output]),
        );
        let pcm = samples(&root, output);
        assert!(pcm.len() >= 48000);
        for chunk in pcm[..48000].chunks_exact(6000) {
            assert!(energy(chunk) > 0.0001)
        }
    }
}

#[test]
fn invalid_sources_and_mixes_leave_the_original_file() {
    let root = Workspace::new();
    root.write("mix.wav", "unchanged");
    for source in [
        "return Layercake.composition{audio={{src='absent.wav'}},setup=function()end}",
        "return Layercake.composition{setup=function(scene)scene:sfx{sound='not-in-the-bank'}end}",
        "error('setup failure')",
    ] {
        root.write("demo.lua", source);
        failure(
            root.command()
                .args(["--frames", "0:9", "--audio-output", "mix.wav"]),
        );
        assert_eq!(root.read("mix.wav"), b"unchanged");
    }
}
