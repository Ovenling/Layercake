//! Deterministic 48 kHz stereo cues. The built-in sound bank supplies
//! original little-endian PCM bytes. Clip decoding and mixing live here.
use super::{BLOCK, RATE, Stereo};
use serde_json::Value;
use std::{f64::consts::TAU, sync::OnceLock};
const RECORDINGS: &[&str] = &[
    "whoosh",
    "click",
    "key_press-clicky",
    "key_press-linear",
    "key_press-light",
    "notification",
    "success",
    "success-blip",
    "success-piano",
    "error",
    "error-buzz",
    "warning",
    "warning-beep",
    "toggle",
    "snap",
    "tick",
    "typewriter",
    "shutter",
    "page_turn",
    "stamp",
    "lock",
    "unlock",
    "unlock-padlock",
    "coin",
    "sparkle",
    "suspense",
    "suspense-cinematic",
    "suspense-harp",
    "rewind",
    "tape_stop",
    "modem",
];

static CLIPS: [OnceLock<Vec<Stereo>>; RECORDINGS.len()] =
    [const { OnceLock::new() }; RECORDINGS.len()];
#[derive(Clone, Copy)]
enum Sound {
    Pop,
    Impact,
    Recording(&'static [Stereo]),
}
struct Cue {
    sound: Sound,
    first: i64,
    last: i64,
    volume: f64,
    pan: [f64; 2],
}
#[derive(Default)]
pub(super) struct Track {
    cues: Vec<Cue>,
    end: i64,
    position: i64,
}

fn recording(name: &str) -> Result<Sound, String> {
    let i = RECORDINGS
        .iter()
        .position(|s| *s == name)
        .ok_or_else(|| format!("unknown sound '{name}'"))?;
    if let Some(data) = CLIPS[i].get() {
        return Ok(Sound::Recording(data));
    }
    let bytes = crate::bundle::sound(&format!("{name}.f32le"))
        .filter(|b| !b.is_empty())
        .ok_or_else(|| format!("cannot open bundled {name}"))?;
    Ok(Sound::Recording(CLIPS[i].get_or_init(|| {
        bytes
            .chunks_exact(8)
            .map(|c| {
                [
                    f32::from_le_bytes(c[..4].try_into().unwrap()),
                    f32::from_le_bytes(c[4..].try_into().unwrap()),
                ]
            })
            .collect()
    })))
}
fn sound(row: &Value) -> Result<Sound, String> {
    let name = row.get("sound").and_then(|f| f.as_str()).unwrap_or("");
    let variants: &[&str] = match name {
        "key_press" => &["clicky", "linear", "light"],
        "success" => &["confirmation", "blip", "piano"],
        "suspense" => &["cymbal", "cinematic", "harp"],
        "error" => &["tone", "buzz"],
        "warning" => &["chime", "beep"],
        "unlock" => &["tumbler", "padlock"],
        _ => &[],
    };
    if !matches!(name, "pop" | "impact" | "key_press")
        && (name.contains('-') || !RECORDINGS.contains(&name))
    {
        return Err(format!("unknown sound '{name}'"));
    }
    if let Some(v) = row.get("variant") {
        if variants.is_empty() {
            return Err("variant is only available for key_press, success, error, warning, unlock and suspense".into());
        }
        let choice = v
            .as_str()
            .ok_or_else(|| format!("{name} variant must be a string"))?;
        if !variants.contains(&choice) {
            return Err(format!(
                "unknown {name} variant '{choice}' (choose {} or {})",
                variants[..variants.len() - 1].join(", "),
                variants[variants.len() - 1]
            ));
        }
        if choice != variants[0] || name == "key_press" {
            return recording(&format!("{name}-{choice}"));
        }
    }
    match name {
        "pop" => Ok(Sound::Pop),
        "impact" => Ok(Sound::Impact),
        "key_press" => recording("key_press-clicky"),
        _ => recording(name),
    }
}
fn cue(row: &Value) -> Result<Cue, String> {
    if let Some(k) = row
        .as_object()
        .into_iter()
        .flat_map(|v| v.keys())
        .find(|k| !matches!(k.as_str(), "sound" | "at" | "volume" | "pan" | "variant"))
    {
        return Err(format!("unknown field '{k}'"));
    }
    let sound = sound(row)?;
    let length = match sound {
        Sound::Pop => 5760,
        Sound::Impact => 14400,
        Sound::Recording(s) => s.len() as i64,
    };
    let number = |key: &str, fallback: f64, min: f64, max: f64| {
        let Some(field) = row.get(key) else {
            return Ok(fallback);
        };
        field
            .as_f64()
            .filter(|v| (min..=max).contains(v))
            .ok_or_else(|| format!("{key} must be a finite number in [{min}, {max}]"))
    };
    let at = number("at", 0., 0., 86400. - length as f64 / RATE)?;
    let pan = number("pan", 0., -1., 1.)?;
    let volume = number("volume", 1., 0., 16.)?;
    let first = (at * RATE).round() as i64;
    let scale = if matches!(sound, Sound::Recording(_)) {
        1.
    } else {
        0.5
    };
    Ok(Cue {
        sound,
        first,
        last: first + length,
        volume,
        pan: [((1. - pan) * scale).sqrt(), ((1. + pan) * scale).sqrt()],
    })
}
fn noise(i: u64) -> f64 {
    let mut n = i.wrapping_add(71).wrapping_add(0x9e3779b97f4a7c15);
    n = (n ^ (n >> 30)).wrapping_mul(0xbf58476d1ce4e5b9);
    n = (n ^ (n >> 27)).wrapping_mul(0x94d049bb133111eb);
    n ^= n >> 31;
    (n >> 11) as f64 * (2. / 9007199254740992.) - 1.
}

impl Cue {
    fn sample(&self, i: usize) -> [f64; 2] {
        let t = i as f64 / RATE;
        let length = (self.last - self.first) as f64 / RATE;
        let dry = match self.sound {
            Sound::Recording(clip) => {
                return [
                    clip[i][0] as f64 * self.volume * self.pan[0],
                    clip[i][1] as f64 * self.volume * self.pan[1],
                ];
            }
            Sound::Pop => {
                (TAU * (600. * t + 250. * (-(-t * 50.).exp_m1()) / 50.)).sin()
                    * (-t * 45.).exp()
                    * 0.5
            }
            Sound::Impact => {
                ((TAU * (55. * t + 100. * (-(-t * 35.).exp_m1()) / 35.)).sin() * 0.8
                    + noise(i as u64) * (-t * 45.).exp() * 0.2)
                    * (-t * 18.).exp()
                    * 0.65
            }
        };
        let value = dry * self.volume * (t / 0.001).min(1.) * ((length - t) / 0.005).clamp(0., 1.);
        self.pan.map(|p| p * value)
    }
}
impl Track {
    pub(super) fn read(&mut self, out: &mut [Stereo]) -> usize {
        let n = out
            .len()
            .min(BLOCK)
            .min((self.end - self.position) as usize);
        if n == 0 {
            return 0;
        }
        let mut mixed = [[0f64; 2]; BLOCK];
        for cue in &self.cues {
            let first = cue.first.max(self.position);
            let last = cue.last.min(self.position + n as i64);
            for i in first..last {
                let dest = &mut mixed[(i - self.position) as usize];
                let stereo = cue.sample((i - cue.first) as usize);
                dest[0] += stereo[0];
                dest[1] += stereo[1];
            }
        }
        for (dst, src) in out[..n].iter_mut().zip(&mixed) {
            *dst = src.map(|f| f as f32);
        }
        self.position += n as i64;
        n
    }
}

pub(super) fn parse(spec: &serde_json::Value) -> Result<Track, String> {
    let mut track = Track::default();
    for key in spec
        .as_object()
        .ok_or("sound effects: expected object")?
        .keys()
    {
        if !matches!(key.as_str(), "cues" | "__layercake_type") {
            return Err(format!("sound effects: unknown field '{key}'"));
        }
    }
    if spec["cues"].as_object().is_some_and(|o| o.is_empty()) {
        return Ok(track);
    }
    let cues = spec["cues"]
        .as_array()
        .ok_or("sound effects: cues must be a dense array")?;
    if cues.len() > 100000 {
        return Err("sound effects: too many cues (maximum 100000)".into());
    }
    for item in cues {
        if !item.is_object() {
            return Err("sound effects: each cue must be a table".into());
        }
        let sound = cue(item).map_err(|e| format!("sound effects: {e}"))?;
        track.end = track.end.max(sound.last);
        track.cues.push(sound)
    }
    Ok(track)
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;
    use sha2::{Digest, Sha256};

    #[test]
    fn approved_stereo_recordings_have_exact_sample_counts_and_content() {
        let rows = include_str!("../../../../tests/fixtures/audio/recordings.tsv");
        let mut checked = std::collections::BTreeSet::new();
        for row in rows.lines().filter(|line| !line.starts_with('#')) {
            let mut fields = row.split('\t');
            let name = fields.next().unwrap();
            let frames = fields.next().unwrap().parse::<usize>().unwrap();
            let expected = fields.next().unwrap();
            let (kind, variant) = name
                .split_once('-')
                .map_or((name, None), |(a, b)| (a, Some(b)));
            let mut descriptor = json!({"sound":kind});
            if let Some(v) = variant {
                descriptor["variant"] = json!(v)
            }
            let Sound::Recording(pcm) = sound(&descriptor).unwrap() else {
                panic!("missing {name}")
            };
            assert_eq!(pcm.len(), frames, "{name}");
            let mut hash = Sha256::new();
            for sample in pcm.iter().flatten() {
                hash.update(sample.to_le_bytes())
            }
            assert_eq!(format!("{:x}", hash.finalize()), expected, "{name}");
            assert!(checked.insert(name));
        }
        assert_eq!(checked, RECORDINGS.iter().copied().collect());
    }

    #[test]
    fn scenes_mix_overlapping_sounds_at_sample_precision() {
        let mut cue=parse(&json!({"cues":[{"sound":"click","at":0.01,"pan":-1.,"volume":0.25},{"sound":"click","at":0.01,"pan":1.,"volume":0.5}]})).unwrap();
        let Sound::Recording(pcm) = recording("click").unwrap() else {
            unreachable!()
        };
        let mut block = [[0.; 2]; BLOCK];
        let mut samples = vec![];
        loop {
            let n = cue.read(&mut block);
            if n == 0 {
                break;
            }
            samples.extend_from_slice(&block[..n]);
        }
        assert_eq!(samples.len(), 480 + pcm.len());
        assert!(samples[..480].iter().all(|s| *s == [0.; 2]));
        for (p, q) in samples[480..].iter().zip(pcm) {
            assert!((p[0] - q[0] * 2f32.sqrt() * 0.25).abs() < 1e-6);
            assert!((p[1] - q[1] * 2f32.sqrt() * 0.5).abs() < 1e-6);
        }
    }

    #[test]
    fn malformed_cues_are_rejected_before_mixing() {
        for invalid in [
            json!({"sound":"key_press","variant":"unknown"}),
            json!({"sound":"pop","variant":"light"}),
            json!({"sound":"click","volume":-1}),
            json!({"sound":"impact","at":86400}),
            json!({"sound":"click","pan":1.1}),
            json!({"sound":"click","typo":0}),
            json!({"sound":"warning-beep"}),
            json!({"sound":"unknown"}),
        ] {
            assert!(parse(&json!({"cues":[invalid]})).is_err(), "{invalid}");
        }
    }
}
