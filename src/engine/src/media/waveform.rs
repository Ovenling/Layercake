//! Bounded envelopes for Preview. Coarsen all bins together so their
//! positions do not depend on decoder block boundaries.

const LIMIT: usize = 2048;
const FIRST_STRIDE: u64 = 256;

pub struct Waveform {
    peaks: Vec<f32>,
    samples: u64,
    stride: u64,
    millis: i64,
}

impl Default for Waveform {
    fn default() -> Self {
        Self::new()
    }
}

impl Waveform {
    pub fn finish(self) -> (Vec<f32>, i64) {
        (self.peaks, self.millis)
    }

    pub fn new() -> Self {
        Self {
            peaks: Vec::with_capacity(LIMIT),
            samples: 0,
            stride: FIRST_STRIDE,
            millis: 0,
        }
    }

    pub fn append(&mut self, mut input: &[f32], rate: u64, duration_ms: i64) {
        if rate == 0 {
            return;
        }
        while !input.is_empty() {
            if self.samples / self.stride == LIMIT as u64 {
                for bin in 0..LIMIT / 2 {
                    self.peaks[bin] = self.peaks[2 * bin].max(self.peaks[2 * bin + 1]);
                }
                self.peaks.truncate(LIMIT / 2);
                self.stride *= 2;
            }
            let bin = (self.samples / self.stride) as usize;
            if bin == self.peaks.len() {
                self.peaks.push(0.);
            }
            let remaining = self.stride - self.samples % self.stride;
            let n = remaining.min(input.len() as u64) as usize;
            for &sample in &input[..n] {
                if sample.is_finite() {
                    self.peaks[bin] = self.peaks[bin].max(sample.abs());
                }
            }
            self.samples += n as u64;
            input = &input[n..];
        }
        // Resampling can leave the final block a few milliseconds short.
        let decoded = (self.samples.saturating_mul(1000) / rate).min(i64::MAX as u64) as i64;
        self.millis = self.millis.max(duration_ms).max(decoded);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn peaks_survive_partial_buffers_and_multiple_compactions() {
        let mut samples = vec![0.; LIMIT * FIRST_STRIDE as usize * 2 + 1];
        samples[0] = f32::INFINITY;
        samples[511] = -0.5;
        samples[512] = f32::NAN;
        samples[1024] = 0.2;
        *samples.last_mut().unwrap() = -0.9;
        let mut wave = Waveform::new();
        for chunk in samples.chunks(541) {
            wave.append(chunk, 8000, -1);
            assert!(wave.peaks.len() <= LIMIT);
        }
        assert_eq!(wave.stride, 1024);
        assert_eq!(wave.peaks.len(), 1025);
        assert_eq!(&wave.peaks[..3], &[0.5, 0.2, 0.]);
        assert_eq!(wave.peaks[1024], 0.9);
        assert_eq!(wave.millis, samples.len() as i64 / 8);
    }

    #[test]
    fn keeps_the_declared_duration_through_a_short_resampler_tail() {
        let mut wave = Waveform::new();
        wave.append(&[0.; 8000], 8000, 2000);
        wave.append(&[0.; 7984], 8000, -1);
        assert_eq!(wave.millis, 2000);
        wave.append(&[0.; 24], 8000, -1);
        assert_eq!(wave.millis, 2001);
    }
}
