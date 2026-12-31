//! Streaming analysis. Keep only the FFT overlap and a compact record per
//! output frame. Bands share a single peak normalization for the whole clip.
use std::f64::consts::TAU;

#[derive(Clone, Copy, Default, Debug, PartialEq)]
struct Frame {
    rms: f64,
    peak: f64,
    bands: [f64; 3],
}
#[derive(Clone, Copy, Debug, PartialEq)]
struct Cue {
    frame: i32,
    strength: f64,
    beat: bool,
}

fn round(value: f64) -> f64 {
    (value * 1e8).round() / 1e8
}

fn suggestions(frames: &[Frame], fps: f64) -> Vec<Cue> {
    let rms = frames.iter().map(|v| v.rms).fold(0., f64::max);
    let peak = frames.iter().map(|v| v.peak).fold(0., f64::max);
    if frames.len() < 2 || rms < 0.005 || peak < 0.01 {
        return Vec::new();
    }
    let mut score = Vec::with_capacity(frames.len());
    score.push(0.);
    for pair in frames.windows(2) {
        let (prev, now) = (pair[0], pair[1]);
        let rise = (now.rms - prev.rms).max(0.) / rms;
        let flux = now
            .bands
            .iter()
            .zip(prev.bands)
            .map(|(b, a)| (b - a).max(0.))
            .sum::<f64>()
            / 3.;
        score.push(0.7 * rise + 0.3 * flux);
    }
    let history = (fps * 0.4).round().max(3.) as usize;
    let separation = (fps * 0.12).round().max(1.) as i32;
    let mut result: Vec<Cue> = Vec::new();
    for (i, f) in frames.iter().enumerate().skip(1) {
        if f.rms < (rms * 0.08).max(0.01) || f.peak < peak * 0.08 {
            continue;
        }
        let window = &score[i.saturating_sub(history).max(1)..i];
        let n = window.len().max(1) as f64;
        let mean = window.iter().sum::<f64>() / n;
        let stddev = (window.iter().map(|v| (v - mean) * (v - mean)).sum::<f64>() / n).sqrt();
        if score[i] < (mean + 1.35 * stddev).max(0.11)
            || score.get(i + 1).is_some_and(|&next| next > score[i])
        {
            continue;
        }
        let item = Cue {
            frame: i as i32,
            strength: score[i],
            beat: false,
        };
        if let Some(prev) = result
            .last_mut()
            .filter(|p| item.frame - p.frame < separation)
        {
            if item.strength > prev.strength {
                *prev = item;
            }
        } else {
            result.push(item);
        }
    }
    for i in 2..result.len() {
        let group = &mut result[i - 2..=i];
        let a = (group[1].frame - group[0].frame) as f64 / fps;
        let b = (group[2].frame - group[1].frame) as f64 / fps;
        if (0.25..=1.2).contains(&a) && (a - b).abs() <= a * 0.18 {
            for cue in group {
                cue.beat = true;
            }
        }
    }
    for cue in &mut result {
        cue.strength = round(cue.strength.min(1.));
    }
    result
}

struct Spectrum {
    window: Vec<f64>,
    roots: Vec<[f64; 2]>,
    bins: Vec<(usize, usize)>,
    data: Vec<[f64; 2]>,
}
impl Spectrum {
    fn new(size: usize, rate: i32) -> Self {
        let window = (0..size)
            .map(|i| 0.5 - 0.5 * (TAU * i as f64 / (size - 1) as f64).cos())
            .collect();
        let roots = (1..=size.ilog2())
            .map(|k| {
                let (sin, cos) = (-TAU / (1 << k) as f64).sin_cos();
                [cos, sin]
            })
            .collect();
        let mut bins = Vec::new();
        for i in 1..size / 2 {
            let frequency = i as f64 * rate as f64 / size as f64;
            let band = if (20.0..250.).contains(&frequency) {
                0
            } else if (250.0..2000.).contains(&frequency) {
                1
            } else if (2000.0..=8000.).contains(&frequency) {
                2
            } else {
                continue;
            };
            bins.push((i, band));
        }
        Self {
            window,
            roots,
            bins,
            data: vec![[0.; 2]; size],
        }
    }
    fn bands(&mut self, samples: &[f32], center: usize) -> [f64; 3] {
        let n = self.data.len();
        let bits = usize::BITS - n.ilog2();
        for (i, weight) in self.window.iter().enumerate() {
            let sample = (center + i)
                .checked_sub(n / 2)
                .and_then(|j| samples.get(j))
                .copied()
                .unwrap_or_default();
            self.data[i.reverse_bits() >> bits] = [sample as f64 * weight, 0.];
        }
        for (k, &[r, s]) in self.roots.iter().enumerate() {
            let half = 1 << k;
            for block in self.data.chunks_exact_mut(2 * half) {
                let (a, b) = block.split_at_mut(half);
                let (mut x, mut y) = (1., 0.);
                for (even, odd) in a.iter_mut().zip(b) {
                    let [re, im] = *odd;
                    let (t, u) = (re * x - im * y, re * y + im * x);
                    *odd = [even[0] - t, even[1] - u];
                    even[0] += t;
                    even[1] += u;
                    (x, y) = (x * r - y * s, x * s + y * r);
                }
            }
        }
        let mut result = [0.; 3];
        for &(i, band) in &self.bins {
            let [re, im] = self.data[i];
            result[band] += re * re + im * im;
        }
        result.map(|v| v.sqrt() * 2. / n as f64)
    }
}

pub(super) struct Analysis {
    rate: i32,
    fps: f64,
    offset: usize,
    maximum: f64,
    pcm: Vec<f32>,
    frames: Vec<Frame>,
    spectrum: Spectrum,
}
pub(super) fn validate(rate: i32, fps: f64, size: i32) -> Result<(), &'static str> {
    if rate <= 0
        || !fps.is_finite()
        || fps <= 0.
        || !(64..=32768).contains(&size)
        || !(size as u32).is_power_of_two()
    {
        return Err("Positive sample rate/fps and a 64-32768 power-of-two FFT size are required");
    }
    Ok(())
}
impl Analysis {
    pub(super) fn new(rate: i32, fps: f64, size: i32) -> Result<Self, &'static str> {
        validate(rate, fps, size)?;
        Ok(Self {
            rate,
            fps,
            offset: 0,
            maximum: 0.,
            pcm: Vec::new(),
            frames: Vec::new(),
            spectrum: Spectrum::new(size as usize, rate),
        })
    }
    pub(super) fn append(&mut self, block: &[f32]) -> Result<(), &'static str> {
        if block.iter().any(|sample| !sample.is_finite()) {
            return Err("PCM samples must be finite");
        }
        self.pcm.extend_from_slice(block);
        self.process(false)
    }
    fn process(&mut self, finish: bool) -> Result<(), &'static str> {
        let total = self.offset + self.pcm.len();
        let count = (total as f64 / self.rate as f64 * self.fps).ceil();
        if !count.is_finite() || count > i32::MAX as f64 {
            return Err("Too many analysis frames");
        }
        let boundary = |f: usize| ((f as f64 * self.rate as f64 / self.fps) as usize).min(total);
        let overlap = self.spectrum.data.len() / 2;
        for frame in self.frames.len()..count as usize {
            let (first, end) = (boundary(frame), boundary(frame + 1));
            if !finish && total - end < overlap {
                break;
            }
            let block = &self.pcm[first - self.offset..end - self.offset];
            let mut energy = 0.;
            let mut peak = 0f64;
            for sample in block {
                let value = *sample as f64;
                energy += value * value;
                peak = peak.max(value.abs());
            }
            let bands = self
                .spectrum
                .bands(&self.pcm, first + (end - first) / 2 - self.offset);
            self.maximum = bands.into_iter().fold(self.maximum, f64::max);
            self.frames.push(Frame {
                rms: round((energy / block.len().max(1) as f64).sqrt()),
                peak: round(peak),
                bands,
            });
        }
        let keep = boundary(self.frames.len()).saturating_sub(overlap);
        if keep > self.offset {
            self.pcm.drain(..keep - self.offset);
            self.offset = keep;
        }
        Ok(())
    }
    fn finish(&mut self) -> Result<(f64, Vec<Frame>, Vec<Cue>), &'static str> {
        self.process(true)?;
        let duration = round((self.offset + self.pcm.len()) as f64 / self.rate as f64);
        let mut frames = self.frames.clone();
        let divisor = if self.maximum > 0. { self.maximum } else { 1. };
        for f in &mut frames {
            f.bands = f.bands.map(|b| round(b / divisor));
        }
        let cues = suggestions(&frames, self.fps);
        Ok((duration, frames, cues))
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn exact_boundaries_and_chunking() {
        let samples: Vec<_> = (0..70817).map(|i| ((i % 139) as f32 - 69.) / 70.).collect();
        let mut one = Analysis::new(48000, 29.97, 2048).unwrap();
        let mut split = Analysis::new(48000, 29.97, 2048).unwrap();
        one.append(&samples).unwrap();
        for chunk in samples.chunks(701) {
            split.append(chunk).unwrap();
            assert!(split.pcm.len() < 4096);
        }
        assert_eq!(one.finish(), split.finish());
    }
}

#[cfg(feature = "native")]
impl Analysis {
    pub(super) fn document(
        &mut self,
        size: i32,
        hash: &str,
    ) -> Result<serde_json::Value, &'static str> {
        use serde_json::json;
        let (duration, frames, cues) = self.finish()?;
        let time = |i: usize| round(i as f64 / self.fps);
        let data: Vec<_> = frames
            .iter()
            .enumerate()
            .map(|(i, f)| {
                json!({
                    "frame":i,"time":time(i),"rms":f.rms,"peak":f.peak,
                    "low":f.bands[0],"mid":f.bands[1],"high":f.bands[2],
                })
            })
            .collect();
        let cues: Vec<_> = cues
            .iter()
            .map(|c| {
                json!({"frame":c.frame,"time":time(c.frame as usize),
            "kind":if c.beat{"beat"}else{"onset"},"strength":c.strength})
            })
            .collect();
        Ok(
            json!({"version":1,"fps":self.fps,"sampleRate":self.rate,"channels":1,"fftSize":size,
            "bands":{"low":[20,250],"mid":[250,2000],"high":[2000,(self.rate as f64*0.5).min(8000.)]},
            "duration":duration,"frameCount":frames.len(),"frames":data,"cueSuggestions":cues,"sourceHash":hash}),
        )
    }
}

#[cfg(all(test, feature = "native"))]
mod spectrum_tests {
    use super::*;
    #[test]
    fn pure_tones_hit_the_expected_band() {
        for (freq, band) in [(100., "low"), (1000., "mid"), (4000., "high")] {
            let samples: Vec<_> = (0..48000)
                .map(|i| (0.5 * (std::f64::consts::TAU * i as f64 * freq / 48000.).sin()) as f32)
                .collect();
            let mut a = Analysis::new(48000, 60., 2048).unwrap();
            for block in samples.chunks(137) {
                a.append(block).unwrap()
            }
            let doc = a.document(2048, "").unwrap();
            let frame = &doc["frames"][30];
            assert!((frame["rms"].as_f64().unwrap() - 0.5 / 2f64.sqrt()).abs() < 0.02);
            assert!((frame["peak"].as_f64().unwrap() - 0.5).abs() < 0.001);
            for name in ["low", "mid", "high"] {
                let level = frame[name].as_f64().unwrap();
                assert!(
                    if name == band {
                        level > 0.99
                    } else {
                        level < 0.02
                    },
                    "{freq} Hz {frame}"
                );
            }
        }
    }
}
