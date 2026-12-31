//! Sample-accurate composition audio. Evaluate callbacks once on the Lua
//! thread. The mixer only needs the prepared gain envelope and PCM readers.
use super::{
    BLOCK, RATE, Stereo,
    native::Result,
    source::{Input, Source},
};
use crate::lua::Session;
use serde_json::Value as Json;
use sha2::{Digest, Sha256};
use std::path::Path;

#[derive(Default)]
pub(crate) struct Mix {
    sources: Vec<Source>,
    override_audio: Option<Source>,
    fps: f64,
    first_frame: i32,
    last_frame: i32,
    first: i64,
    pub count: i64,
    offset: i64,
    tracks: Vec<Track>,
}
struct Track {
    start: i64,
    end: i64,
    skip: i64,
    duration: f64,
    fade_in: f64,
    fade_out: f64,
    repeat: bool,
    gains: Vec<f64>,
}

fn filter_chain(fps: f64, before: f64, after: Option<f64>, rate: f64) -> String {
    let mut filters = format!("atrim=start={}", before / fps);
    if let Some(end) = after {
        filters.push_str(&format!(":end={}", end / fps));
    }
    filters.push_str(",asetpts=PTS-STARTPTS");
    // Restrict individual atempo stages to [0.5,2] to preserve pitch and
    // avoid skipping samples even for large speed changes.
    let mut stage = rate;
    while stage > 2. {
        filters.push_str(",atempo=2");
        stage /= 2.;
    }
    while stage < 0.5 {
        filters.push_str(",atempo=0.5");
        stage *= 2.;
    }
    if stage != 1. {
        filters.push_str(&format!(",atempo={stage}"));
    }
    if let Some(end) = after {
        filters.push_str(&format!(
            ",apad,atrim=duration={}",
            (end - before) / fps / rate
        ));
    }
    filters
}
fn sample(frame: f64, fps: f64) -> i64 {
    (frame * RATE / fps).round() as i64
}

impl Mix {
    pub fn range(fps: f64, first_frame: i32, last_frame: i32) -> Result<Self> {
        let first = sample(first_frame as f64, fps);
        let end = sample(last_frame as f64 + 1., fps);
        if !fps.is_finite()
            || fps <= 0.
            || first_frame < 0
            || last_frame < first_frame
            || end == i64::MAX
        {
            return Err("Invalid audio frame range or fps".into());
        }
        Ok(Self {
            fps,
            first_frame,
            last_frame,
            first,
            count: end - first,
            ..Self::default()
        })
    }
    pub fn prepare(session: &mut Session, fps: f64, start: i32, end: i32) -> Result<Self> {
        session.prepare_audio()?;
        let mut mix = Self::range(fps, start, end)?;
        let tracks = match &session.metadata["audio"] {
            Json::Null => return Ok(mix),
            Json::Array(v) => v.as_slice(),
            Json::Object(o) if o.is_empty() => return Ok(mix),
            row @ Json::Object(_) => std::slice::from_ref(row),
            _ => return Err("audio must be a track or an array of tracks".into()),
        };
        for (i, spec) in tracks.iter().enumerate() {
            if let Err(e) = mix.add(spec, session, i) {
                return Err(if e.starts_with("Audio track ") {
                    e
                } else {
                    format!("Audio track {}: {e}", i + 1)
                });
            }
        }
        Ok(mix)
    }
    pub fn open_loop(&mut self, path: &Path) -> Result<()> {
        self.override_audio = Some(Source::open(Input::File(path.into()), "anull".into())?);
        Ok(())
    }
    pub fn empty(&self) -> bool {
        self.sources.is_empty() && self.override_audio.is_none()
    }
    pub fn preflight(&mut self, hash: bool) -> Result<Option<String>> {
        if self.empty() || self.override_audio.is_some() {
            return Ok(None);
        }
        let mut block = [[0.; 2]; BLOCK];
        let mut digest = Sha256::new();
        while self.offset < self.count {
            let n = (self.count - self.offset).min(BLOCK as i64) as usize;
            self.read(&mut block[..n])?;
            if hash {
                #[cfg(target_endian = "little")]
                digest.update(bytemuck::cast_slice::<Stereo, u8>(&block[..n]));
                #[cfg(target_endian = "big")]
                for v in block[..n].iter().flatten() {
                    digest.update(v.to_le_bytes());
                }
            }
        }
        self.offset = 0;
        for (source, track) in self.sources.iter_mut().zip(self.tracks.iter_mut()) {
            source.rewind()?;
            track.skip = (self.first - track.start).max(0);
        }
        Ok(hash.then(|| format!("{:x}", digest.finalize())))
    }
    fn add(&mut self, row: &Json, lua: &Session, index: usize) -> Result<()> {
        if !row.is_object() {
            return Err("must be a track table".into());
        }
        let source = if let Some(sounds) = row.get("sounds") {
            if row.get("src").is_some() {
                return Err("choose src or sounds, not both".into());
            }
            if !sounds.is_object() {
                return Err("sounds must be a sound source table".into());
            }
            super::check_sounds(sounds)?;
            Input::Sounds(sounds.clone())
        } else {
            let name = row["src"]
                .as_str()
                .filter(|p| !p.is_empty())
                .ok_or("src must be a non-empty path, or provide sounds")?;
            Input::File(lua.root.join(name))
        };
        let number =
            |key: &str, default: f64| row.get(key).map_or(default, |f| f.as_f64().unwrap_or(-1.));
        let from = number("from", 0.);
        let limit = self.last_frame as f64 + 1. - from;
        let duration = number("duration", limit.max(0.));
        let fade_in = number("fade_in", 0.);
        let fade_out = number("fade_out", 0.);
        let before = number("trim_before", 0.);
        let after = row.get("trim_after").map(|f| f.as_f64().unwrap_or(-1.));
        let rate = number("playback_rate", 1.);
        if [from, duration, fade_in, fade_out, before, rate]
            .iter()
            .any(|v| !v.is_finite() || *v < 0.)
        {
            return Err("timing and speed must be finite non-negative numbers".into());
        }
        if rate <= 0. || after.is_some_and(|end| !end.is_finite() || end <= before) {
            return Err(
                "playback_rate must be positive and trim_after must exceed trim_before".into(),
            );
        }
        if fade_out > 0. && row.get("duration").is_none() {
            return Err(
                "fade_out requires an explicit duration so range exports keep the same envelope"
                    .into(),
            );
        }
        let boolean = |key: &str| row.get(key).map_or(Some(false), |f| f.as_bool());
        let muted = boolean("muted").ok_or("muted must be boolean")?;
        let repeat = boolean("loop").ok_or("loop must be boolean")?;
        if muted
            || duration == 0.
            || from > self.last_frame as f64
            || from + duration <= self.first_frame as f64
        {
            return Ok(());
        }
        let filters = filter_chain(self.fps, before, after, rate);
        let stream = Source::open(source, filters)?;
        let start = sample(from, self.fps);
        let end = sample(from + duration, self.fps);
        let mut gains = Vec::new();
        let final_frame = duration.min(limit).ceil();
        if final_frame > i32::MAX as f64 {
            return Err("audio frame range too large".into());
        }
        for frame in 0..=final_frame as i32 {
            gains.push(lua.volume(index as i32, frame as f64, self.fps)?);
        }
        self.sources.push(stream);
        self.tracks.push(Track {
            start,
            end,
            skip: (self.first - start).max(0),
            duration,
            fade_in,
            fade_out,
            repeat,
            gains,
        });
        Ok(())
    }
    pub fn read(&mut self, output: &mut [Stereo]) -> Result<()> {
        output.fill([0.; 2]);
        if let Some(source) = self.override_audio.as_mut() {
            return source.read(output, true);
        }
        let mut block = [[0.; 2]; BLOCK];
        let first = self.first.saturating_add(self.offset);
        let last = first.saturating_add(output.len() as i64);
        for (index, track) in self.tracks.iter_mut().enumerate() {
            while track.skip > 0 {
                let n = track.skip.min(BLOCK as i64);
                self.sources[index].read(&mut block[..n as usize], track.repeat)?;
                track.skip -= n;
            }
            let mut pos = first.max(track.start);
            let end = last.min(track.end);
            while pos < end {
                let n = (end - pos).min(BLOCK as i64) as usize;
                self.sources[index].read(&mut block[..n], track.repeat)?;
                let offset = (pos - first) as usize;
                for (i, src) in block[..n].iter().enumerate() {
                    let frame = (pos + i as i64 - track.start) as f64 * self.fps / RATE;
                    let gain = track.gain(frame);
                    for (to, &value) in output[offset + i].iter_mut().zip(src) {
                        if value.is_finite() {
                            *to = (*to as f64 + value as f64 * gain) as f32
                        }
                    }
                }
                pos += n as i64;
            }
        }
        for v in output.iter_mut().flatten() {
            *v = v.clamp(-1., 1.);
        }
        self.offset = self.offset.saturating_add(output.len() as i64);
        Ok(())
    }
}
impl Track {
    fn gain(&self, frame: f64) -> f64 {
        let a = (frame as usize).min(self.gains.len() - 1);
        let b = (a + 1).min(self.gains.len() - 1);
        let (x, y, t) = (self.gains[a], self.gains[b], frame.fract());
        let mut gain = if x == 0. || y == 0. {
            t * y + (1. - t) * x
        } else {
            x + t * (y - x)
        };
        if self.fade_in > 0. {
            gain *= (frame / self.fade_in).clamp(0., 1.);
        }
        if self.fade_out > 0. {
            gain *= ((self.duration - frame) / self.fade_out).clamp(0., 1.);
        }
        gain
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn precise_timing_and_envelope() {
        assert_eq!(sample(30000., 30000. / 1001.), 48_048_000);
        let track = Track {
            start: 0,
            end: 100,
            skip: 0,
            repeat: false,
            duration: 4.,
            fade_in: 1.,
            fade_out: 2.,
            gains: vec![0., 1., 2.],
        };
        assert_eq!(track.gain(0.5), 0.25);
        assert_eq!(track.gain(1.5), 1.5);
        assert_eq!(track.gain(3.5), 0.5);
    }
    #[test]
    fn tempo_is_staged_before_padding() {
        assert_eq!(
            filter_chain(30., 3., Some(15.), 4.),
            "atrim=start=0.1:end=0.5,asetpts=PTS-STARTPTS,atempo=2,atempo=2,apad,atrim=duration=0.1"
        );
        assert!(filter_chain(30., 0., None, 0.125).ends_with(",atempo=0.5,atempo=0.5,atempo=0.5"));
    }
}
