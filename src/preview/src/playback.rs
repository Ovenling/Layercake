//! Preview owns the output device. Local mixes are seekable float WAVs and
//! clip audio comes from the renderer's FFmpeg decoder. Neither source is
//! accessed from the real-time callback.
use crate::backend::{Process, render_worker};
use cpal::{
    FromSample, SampleFormat, SizedSample, Stream, StreamConfig,
    traits::{DeviceTrait, HostTrait, StreamTrait},
};
use std::{
    collections::VecDeque,
    fs::File,
    io::{self, BufReader, Read},
    path::Path,
    process::{ChildStdout, Stdio},
    sync::{Arc, Condvar, Mutex},
    thread::{self, JoinHandle},
};

const RATE: u64 = 48_000;
const QUEUE: usize = 8192;
type Stereo = [f32; 2];

pub fn pcm(path: &Path, stereo: bool) -> io::Result<(Process, BufReader<ChildStdout>)> {
    let mut child = Process(
        render_worker()
            .arg(if stereo {
                "--decode-audio"
            } else {
                "--decode-waveform"
            })
            .arg(path)
            .stdin(Stdio::null())
            .stdout(Stdio::piped())
            .spawn()?,
    );
    let stdout = child
        .0
        .stdout
        .take()
        .ok_or_else(|| io::Error::other("Missing audio pipe"))?;
    Ok((child, BufReader::new(stdout)))
}

pub fn pcm_block(reader: &mut impl Read) -> io::Result<Vec<f32>> {
    let mut count = [0; 4];
    reader.read_exact(&mut count)?;
    let n = u32::from_le_bytes(count) as usize;
    if n > 1024 * 1024 {
        return Err(io::Error::other("Oversized audio block"));
    }
    let mut bytes = vec![0u8; n * 4];
    reader.read_exact(&mut bytes)?;
    Ok(bytes
        .chunks_exact(4)
        .map(|s| f32::from_ne_bytes([s[0], s[1], s[2], s[3]]))
        .collect())
}

enum Source {
    Mix(hound::WavReader<BufReader<File>>),
    Clip(BufReader<ChildStdout>),
}

impl Source {
    fn mix(path: &Path) -> io::Result<Self> {
        let input = hound::WavReader::open(path).map_err(io::Error::other)?;
        let spec = input.spec();
        if spec.channels != 2
            || spec.sample_rate != RATE as u32
            || spec.sample_format != hound::SampleFormat::Float
            || spec.bits_per_sample != 32
        {
            return Err(io::Error::other("Unexpected Preview mix format"));
        }
        Ok(Self::Mix(input))
    }

    fn block(&mut self, seek: Option<u32>) -> io::Result<Vec<f32>> {
        let data = match self {
            Self::Mix(input) => {
                if let Some(frame) = seek {
                    input.seek(frame.min(input.duration()))?;
                }
                input
                    .samples::<f32>()
                    .take(2048)
                    .collect::<Result<Vec<_>, _>>()
                    .map_err(io::Error::other)?
            }
            Self::Clip(input) => pcm_block(input)?,
        };
        if data.len() % 2 != 0 {
            return Err(io::Error::other("Incomplete stereo sample"));
        }
        Ok(data)
    }
}

#[derive(Default)]
struct Queue {
    frames: VecDeque<Stereo>,
    phase: u64,
    playing: bool,
    seek: Option<u32>,
    eof: bool,
    stop: bool,
    error: Option<String>,
}

impl Queue {
    fn seek(&mut self, frame: u32, fps: u32) {
        self.frames.clear();
        self.phase = 0;
        self.eof = false;
        self.seek = Some(
            ((frame as u64 * RATE + u64::from(fps) / 2) / u64::from(fps)).min(u32::MAX as u64)
                as u32,
        );
    }

    fn next(&mut self, rate: u64) -> Stereo {
        if !self.playing || self.frames.is_empty() || (self.frames.len() < 2 && !self.eof) {
            return [0.; 2];
        }
        // Integer phase keeps long clips synchronized at 44.1 and 48 kHz.
        let first = self.frames[0];
        let last = self.frames.get(1).copied().unwrap_or(first);
        let amount = self.phase as f32 / rate as f32;
        let result = std::array::from_fn(|i| {
            let s = first[i] + (last[i] - first[i]) * amount;
            if s.is_finite() { s.clamp(-1., 1.) } else { 0. }
        });
        self.phase += RATE;
        while self.phase >= rate {
            self.frames.pop_front();
            self.phase -= rate;
        }
        result
    }
}

#[derive(Default)]
struct Shared {
    queue: Mutex<Queue>,
    space: Condvar,
}

impl Shared {
    fn error(&self, message: String) {
        let mut q = self.queue.lock().unwrap();
        q.error = Some(message);
        q.stop = true;
        self.space.notify_all();
    }

    fn produce(&self, mut source: Source) -> io::Result<()> {
        loop {
            let seek = {
                let q = self.queue.lock().unwrap();
                let mut q = self
                    .space
                    .wait_while(q, |q| {
                        !q.stop && q.seek.is_none() && (q.eof || q.frames.len() >= QUEUE)
                    })
                    .unwrap();
                if q.stop {
                    return Ok(());
                }
                q.seek.take()
            };
            let block = source.block(seek)?;
            let mut data = block.as_slice();
            let mut q = self.queue.lock().unwrap();
            // A newer seek superseded this in-flight read.
            if q.seek.is_some() {
                continue;
            }
            q.eof = data.is_empty();
            while !data.is_empty() {
                q = self
                    .space
                    .wait_while(q, |q| {
                        !q.stop && q.seek.is_none() && q.frames.len() >= QUEUE
                    })
                    .unwrap();
                if q.stop {
                    return Ok(());
                }
                if q.seek.is_some() {
                    break;
                }
                let n = (QUEUE - q.frames.len()).min(data.len() / 2) * 2;
                q.frames
                    .extend(data[..n].chunks_exact(2).map(|v| [v[0], v[1]]));
                data = &data[n..];
            }
        }
    }

    fn fill<T: SizedSample + FromSample<f32>>(&self, buffer: &mut [T], rate: u64, channels: usize) {
        buffer.fill(T::from_sample(0.));
        // Never block the device on a producer or UI operation.
        let Ok(mut queue) = self.queue.try_lock() else {
            return;
        };
        if !queue.playing || queue.stop {
            return;
        }
        for frame in buffer.chunks_exact_mut(channels) {
            let [left, right] = queue.next(rate);
            if channels == 1 {
                frame[0] = T::from_sample((left + right) * 0.5);
            } else {
                frame[0] = T::from_sample(left);
                frame[1] = T::from_sample(right);
            }
        }
        drop(queue);
        self.space.notify_one();
    }

    fn connect<T: SizedSample + FromSample<f32>>(
        self: &Arc<Self>,
        device: &cpal::Device,
        config: &StreamConfig,
    ) -> Result<Stream, cpal::BuildStreamError> {
        let data = self.clone();
        let errors = self.clone();
        let channels = config.channels as usize;
        let rate = u64::from(config.sample_rate.0);
        device.build_output_stream(
            config,
            move |samples: &mut [T], _| data.fill(samples, rate, channels),
            move |e| errors.error(format!("Audio output: {e}")),
            None,
        )
    }
}

pub struct Player {
    shared: Arc<Shared>,
    stream: Stream,
    decoder: Option<Process>,
    producer: Option<JoinHandle<()>>,
}

impl Player {
    pub fn mix(path: &Path) -> io::Result<Self> {
        Self::new(Source::mix(path)?, None)
    }

    pub fn clip(path: &Path) -> io::Result<Self> {
        let (decoder, pipe) = pcm(path, true)?;
        Self::new(Source::Clip(pipe), Some(decoder))
    }

    fn new(source: Source, decoder: Option<Process>) -> io::Result<Self> {
        let device = cpal::default_host()
            .default_output_device()
            .ok_or_else(|| io::Error::other("No audio output device"))?;
        let supported = device.default_output_config().map_err(io::Error::other)?;
        let config = supported.config();
        let shared = Arc::new(Shared::default());
        shared.queue.lock().unwrap().frames.reserve(QUEUE);
        let stream = match supported.sample_format() {
            SampleFormat::F32 => shared.connect::<f32>(&device, &config),
            SampleFormat::F64 => shared.connect::<f64>(&device, &config),
            SampleFormat::I8 => shared.connect::<i8>(&device, &config),
            SampleFormat::I16 => shared.connect::<i16>(&device, &config),
            SampleFormat::I32 => shared.connect::<i32>(&device, &config),
            SampleFormat::U8 => shared.connect::<u8>(&device, &config),
            SampleFormat::U16 => shared.connect::<u16>(&device, &config),
            SampleFormat::U32 => shared.connect::<u32>(&device, &config),
            _ => return Err(io::Error::other("Unsupported audio device format")),
        }
        .map_err(io::Error::other)?;
        let state = shared.clone();
        let producer = thread::Builder::new()
            .name("preview-pcm".into())
            .spawn(move || {
                if let Err(e) = state.produce(source) {
                    state.error(format!("Audio decoding: {e}"));
                }
            })?;
        Ok(Self {
            shared,
            stream,
            decoder,
            producer: Some(producer),
        })
    }

    pub fn control(&self, playing: bool, seek: Option<(u32, u32)>) -> io::Result<()> {
        let mut q = self.shared.queue.lock().unwrap();
        if let Some((frame, fps)) = seek {
            q.seek(frame, fps);
        }
        let changed = q.playing != playing;
        q.playing = playing;
        drop(q);
        self.shared.space.notify_all();
        if changed {
            if playing {
                self.stream.play().map_err(io::Error::other)?;
            } else {
                // Some devices have no hardware pause support. The callback
                // also gates consumption, preserving the exact paused position.
                let _ = self.stream.pause();
            }
        }
        Ok(())
    }

    pub fn take_error(&self) -> Option<String> {
        self.shared.queue.lock().unwrap().error.take()
    }
}

impl Drop for Player {
    fn drop(&mut self) {
        self.shared.queue.lock().unwrap().stop = true;
        self.shared.space.notify_all();
        // Closing the decoder first wakes a producer blocked on its pipe.
        self.decoder.take();
        if let Some(thread) = self.producer.take() {
            let _ = thread.join();
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::{Duration, Instant};

    #[test]
    fn pcm_blocks_distinguish_completion_from_decoder_failure() {
        let mut bytes = 2u32.to_le_bytes().to_vec();
        bytes.extend(0.5f32.to_ne_bytes());
        bytes.extend((-0.25f32).to_ne_bytes());
        bytes.extend(0u32.to_le_bytes());
        let mut input = bytes.as_slice();
        assert_eq!(pcm_block(&mut input).unwrap(), [0.5, -0.25]);
        assert!(pcm_block(&mut input).unwrap().is_empty());
        assert_eq!(
            pcm_block(&mut input).unwrap_err().kind(),
            io::ErrorKind::UnexpectedEof
        );
        assert!(pcm_block(&mut &u32::MAX.to_le_bytes()[..]).is_err());
        assert!(pcm_block(&mut &bytes[..9]).is_err());
    }

    #[test]
    fn callback_preserves_paused_audio_and_never_waits_for_the_producer() {
        let state = Shared::default();
        let mut stereo = [1f32; 4];
        let mut q = state.queue.lock().unwrap();
        q.frames.extend([[0.75, -0.25], [1.1, -1.1]]);
        q.eof = true;
        state.fill(&mut stereo, RATE, 2);
        assert_eq!(stereo, [0.; 4]);
        drop(q);
        let mut mono = [0u16; 1];
        state.fill(&mut mono, RATE, 1);
        assert_eq!(mono, [32768]);
        state.queue.lock().unwrap().playing = true;
        state.fill(&mut mono, RATE, 1);
        assert_eq!(mono, [40960]);
        state.fill(&mut stereo, RATE, 2);
        assert_eq!(stereo, [1., -1., 0., 0.]);
        assert!(state.queue.lock().unwrap().frames.is_empty());
    }

    #[test]
    fn sample_rates_and_seeks_preserve_timeline_time() {
        for rate in [32_000, 44_100, 48_000, 96_000] {
            let mut q = Queue {
                playing: true,
                ..Default::default()
            };
            q.frames.resize(RATE as usize + 2, [0.5, -0.5]);
            for _ in 0..rate {
                assert_eq!(q.next(rate), [0.5, -0.5]);
            }
            assert_eq!(q.frames.len(), 2);
            assert_eq!(q.phase, 0);
            q.next(rate);
            q.seek(15, 60);
            assert_eq!(q.seek, Some(12_000));
            assert!(q.frames.is_empty() && !q.eof && q.phase == 0);
            assert_eq!(q.next(rate), [0.; 2]);
        }
    }

    #[test]
    fn mix_seeks_after_eof_and_stops_while_the_queue_is_full() {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("mix.wav");
        let spec = hound::WavSpec {
            channels: 2,
            sample_rate: RATE as u32,
            bits_per_sample: 32,
            sample_format: hound::SampleFormat::Float,
        };
        let mut output = hound::WavWriter::create(&path, spec).unwrap();
        for i in 0..12_004 {
            let s = i as f32 / 16_000.;
            output.write_sample(s).unwrap();
            output.write_sample(-s).unwrap();
        }
        output.finalize().unwrap();
        let mut source = Source::mix(&path).unwrap();
        assert!(source.block(Some(u32::MAX)).unwrap().is_empty());
        let state = Arc::new(Shared::default());
        state.queue.lock().unwrap().seek(15, 60);
        let worker = state.clone();
        let thread = thread::spawn(move || worker.produce(source));
        let wait = |done: fn(&Queue) -> bool| {
            let start = Instant::now();
            while !done(&state.queue.lock().unwrap()) {
                assert!(start.elapsed() < Duration::from_secs(5));
                thread::sleep(Duration::from_millis(1));
            }
        };
        wait(|q| q.eof);
        let mut q = state.queue.lock().unwrap();
        assert_eq!(q.frames.len(), 4);
        assert_eq!(q.frames[0], [0.75, -0.75]);
        q.seek(0, 60);
        drop(q);
        state.space.notify_all();
        wait(|q| q.frames.len() == QUEUE);
        let mut q = state.queue.lock().unwrap();
        assert_eq!(q.frames[0], [0., 0.]);
        q.stop = true;
        drop(q);
        state.space.notify_all();
        thread.join().unwrap().unwrap();
    }
}
