//! Streaming stereo sources, with a bounded rewind cache for short loops.
use super::{
    BLOCK, RATE, Stereo,
    input::check,
    native::{AGAIN, EOF, Filters, Frame, Result},
    sounds,
};
use serde_json::Value as Json;
use std::path::PathBuf;

pub(super) enum Input {
    File(PathBuf),
    Sounds(Json),
}

struct Reader {
    chain: Filters,
    track: Option<sounds::Track>,
    input: Frame,
    generated: i64,
}
// SAFETY: this reader owns its complete filter graph and all frame
// references. It uses only the built-in file/PCM filters, has no borrowed
// callbacks and is handed to one output thread after preparation ends.
unsafe impl Send for Reader {}
impl Reader {
    fn new(source: &Input, filters: &str) -> Result<Self> {
        let mut chain = Filters::new()?;
        let track = match source {
            Input::File(path) => {
                chain
                    .audio_file(path)
                    .map_err(|e| format!("{e}: {}", path.display()))?;
                None
            }
            Input::Sounds(spec) => {
                chain.buffer(
                    c"abuffer",
                    "time_base=1/48000:sample_rate=48000:sample_fmt=flt:channel_layout=stereo",
                )?;
                Some(sounds::parse(spec)?)
            }
        };
        chain.connect(c"abuffersink",&format!("asetpts=PTS-STARTPTS,{filters},aformat=sample_fmts=flt:sample_rates=48000:channel_layouts=stereo"))?;
        Ok(Self {
            chain,
            track,
            input: Frame::new()?,
            generated: 0,
        })
    }
    fn pull(&mut self) -> Result<&[Stereo]> {
        loop {
            let status = self.chain.pull();
            if status == EOF {
                return Ok(&[]);
            }
            if status == AGAIN
                && let Some(track) = self.track.as_mut()
            {
                let count = track.read(self.input.stereo(BLOCK, self.generated)?);
                self.generated += count as i64;
                self.input.nb_samples = count as i32;
                self.chain.push((count > 0).then_some(&mut self.input))?;
                if count == 0 {
                    self.track = None
                }
                continue;
            }
            check(status, "Cannot filter audio source")?;
            let frame = &self.chain.output;
            if frame.nb_samples <= 0 || frame.data[0].is_null() {
                return Err("Empty audio buffer".into());
            }
            // The output is constrained to packed f32 stereo by aformat. It
            // remains valid until the next (exclusive) call to pull.
            return Ok(unsafe {
                std::slice::from_raw_parts(frame.data[0].cast(), frame.nb_samples as usize)
            });
        }
    }
}
trait Stream {
    fn start(&mut self) -> Result<()>;
    fn pull(&mut self) -> Result<&[Stereo]>;
}
struct Feed {
    source: Input,
    filters: String,
    reader: Option<Reader>,
}
impl Stream for Feed {
    fn start(&mut self) -> Result<()> {
        self.reader = Some(Reader::new(&self.source, &self.filters)?);
        Ok(())
    }
    fn pull(&mut self) -> Result<&[Stereo]> {
        self.reader
            .as_mut()
            .ok_or("Audio source is closed".to_owned())?
            .pull()
    }
}
#[derive(Default)]
struct Buffer {
    current: Vec<Stereo>,
    offset: usize,
    eof: bool,
    cache: Vec<Stereo>,
    skip_cache: bool,
}
impl Buffer {
    fn next(&mut self, stream: &mut impl Stream) -> Result<()> {
        self.current.clear();
        self.offset = 0;
        self.current.extend_from_slice(stream.pull()?);
        self.eof = self.current.is_empty();
        Ok(())
    }
    fn start(&mut self, stream: &mut impl Stream) -> Result<()> {
        self.cache.clear();
        self.skip_cache = false;
        stream.start()?;
        self.next(stream)?;
        if self.eof {
            return Err("Trimmed source contains no audio samples".into());
        }
        Ok(())
    }
    fn read(
        &mut self,
        stream: &mut impl Stream,
        mut out: &mut [Stereo],
        repeat: bool,
    ) -> Result<()> {
        while !out.is_empty() {
            if !self.eof && self.offset == self.current.len() {
                self.next(stream)?
            }
            if self.eof {
                if !repeat {
                    out.fill([0.; 2]);
                    return Ok(());
                }
                if !self.cache.is_empty() {
                    let n = out.len().min(self.cache.len() - self.offset);
                    out[..n].copy_from_slice(&self.cache[self.offset..self.offset + n]);
                    self.offset = (self.offset + n) % self.cache.len();
                    out = &mut out[n..];
                    continue;
                }
                self.start(stream)?;
            }
            let n = out.len().min(self.current.len() - self.offset);
            let chunk = &self.current[self.offset..self.offset + n];
            out[..n].copy_from_slice(chunk);
            if !self.skip_cache {
                // Never replay an incomplete pass if looping was enabled
                // mid-stream. Larger tracks are reopened at the loop boundary.
                if repeat && self.cache.len() + n <= RATE as usize {
                    self.cache.extend_from_slice(chunk)
                } else {
                    self.skip_cache = true;
                    self.cache = Vec::new()
                }
            }
            self.offset += n;
            out = &mut out[n..];
        }
        Ok(())
    }
}
pub(super) struct Source {
    feed: Feed,
    buffer: Buffer,
}
impl Source {
    pub fn open(source: Input, filters: String) -> Result<Self> {
        let mut data = Self {
            feed: Feed {
                source,
                filters,
                reader: None,
            },
            buffer: Buffer::default(),
        };
        data.rewind()?;
        Ok(data)
    }
    pub fn rewind(&mut self) -> Result<()> {
        self.buffer.start(&mut self.feed)
    }
    pub fn read(&mut self, out: &mut [Stereo], repeat: bool) -> Result<()> {
        self.buffer.read(&mut self.feed, out, repeat)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    const SAMPLES: [Stereo; 3] = [[0.2, 0.3], [0.4, 0.5], [0.6, 0.7]];
    #[derive(Default)]
    struct Mock {
        opens: usize,
        consumed: bool,
    }
    impl Stream for Mock {
        fn start(&mut self) -> Result<()> {
            self.opens += 1;
            self.consumed = false;
            Ok(())
        }
        fn pull(&mut self) -> Result<&[Stereo]> {
            Ok(if std::mem::replace(&mut self.consumed, true) {
                &[]
            } else {
                &SAMPLES
            })
        }
    }
    #[test]
    fn cache_only_replays_complete_loops() {
        let mut reader = Mock::default();
        let mut source = Buffer::default();
        let mut out = [[0.; 2]; 8];
        source.start(&mut reader).unwrap();
        source.read(&mut reader, &mut out[..1], false).unwrap();
        source.read(&mut reader, &mut out[1..], true).unwrap();
        let expected: [Stereo; 8] = std::array::from_fn(|i| SAMPLES[i % 3]);
        assert_eq!(out, expected);
        source.start(&mut reader).unwrap();
        let opens = reader.opens;
        out.fill([0.; 2]);
        source.read(&mut reader, &mut out[..2], true).unwrap();
        source.read(&mut reader, &mut out[2..], true).unwrap();
        assert_eq!(out, expected);
        assert_eq!(reader.opens, opens);
    }
}
