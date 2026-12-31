//! Vulkan input is resolved on the device thread, after the frame plan has
//! crossed the producer queue. Only the path and requested clock cross threads.
use super::*;
use crate::media::{
    hardware::VideoDevice,
    native::{AGAIN, EOF},
};
use std::rc::Rc;

#[derive(Clone)]
pub(crate) struct VideoRequest {
    path: PathBuf,
    micros: i64,
    budget: usize,
    pub size: (u32, u32),
}

#[derive(Clone)]
pub(super) struct Source {
    size: (u32, u32),
    transform: String,
}

impl VideoCache {
    pub fn request(&mut self, path: &Path, seconds: f64) -> Result<Option<(VideoRequest, String)>> {
        let micros = timestamp(seconds)?;
        let path = path.canonicalize().unwrap_or_else(|_| path.to_path_buf());
        let stamp = Version::read(&path).unwrap_or_default();
        let info = if let Some(info) = self.sources.get(&path, stamp, true) {
            info.clone()
        } else {
            let input = input::Input::open(&path)?;
            let stream = input
                .stream(AVMEDIA_TYPE_VIDEO)
                .ok_or("File has no video track")?;
            let params = unsafe { &*stream.codecpar };
            let size = (params.width as u32, params.height as u32);
            Raster::validate(size.0, size.1)?;
            let info = Source {
                size,
                transform: input::orientation(stream).0,
            };
            self.sources.insert(path.clone(), stamp, info.clone(), 1);
            info
        };
        // Arbitrary rotations need a sized resampling surface. Retain the
        // software transform path for these uncommon display matrices.
        if info.transform.starts_with("rotate=") {
            return Ok(None);
        }
        Ok(Some((
            VideoRequest {
                path,
                micros,
                budget: self.device_budget,
                size: info.size,
            },
            info.transform,
        )))
    }
}

struct Stream {
    decoder: Decoder,
    filter: Option<Filters>,
    last: Option<i64>,
    current: Option<(i64, Rc<Frame>)>,
    flushed: bool,
    next_pts: i64,
}

impl Stream {
    fn open(path: &Path, device: &VideoDevice) -> Result<Self> {
        let decoder = Decoder::on_device(path, AVMEDIA_TYPE_VIDEO, Some(device))?;
        Ok(Self {
            decoder,
            filter: None,
            last: None,
            current: None,
            flushed: false,
            next_pts: 0,
        })
    }

    fn at(&mut self, micros: i64, seek: bool) -> Result<Option<Rc<Frame>>> {
        let base = self.decoder.stream().time_base;
        let start = unsafe { (*self.decoder.input.format).start_time };
        let start = if start == NO_PTS {
            0
        } else {
            scale(start, US, base)
        };
        let target = start.saturating_add(scale(micros, US, base));
        if seek
            && self.last.map_or(micros > 2_000_000, |last| {
                micros < last || micros - last > 2_000_000
            })
        {
            self.filter = None;
            self.current = None;
            self.flushed = false;
            if self.decoder.seek(target).is_err() {
                return Ok(None);
            }
        }
        self.last = Some(micros);
        if let Some((time, frame)) = &self.current
            && *time >= target
        {
            return Ok(Some(frame.clone()));
        }
        let step = interval(self.decoder.stream(), base);
        loop {
            // The color filter can buffer input. Always drain it first and
            // flush the final frame once the compressed stream ends.
            if let Some(filter) = &mut self.filter {
                let status = filter.pull();
                if status == EOF {
                    return Ok(None);
                }
                if status != AGAIN {
                    check(status, "Converting decoded Vulkan texture")?;
                    let pts = scale(filter.output.pts, filter.output_time_base(), base);
                    if pts < target {
                        continue;
                    }
                    let frame = Rc::new(std::mem::replace(&mut filter.output, Frame::new()?));
                    self.current = Some((pts, frame.clone()));
                    return Ok(Some(frame));
                }
            }
            if self.flushed {
                return Ok(None);
            }
            if !self.decoder.next()? {
                if let Some(filter) = &mut self.filter {
                    filter.push(None)?;
                    self.flushed = true;
                    continue;
                }
                return Ok(None);
            }
            let decoded = &mut self.decoder.frame;
            decoded.pts = if decoded.best_effort_timestamp != NO_PTS {
                decoded.best_effort_timestamp
            } else if seek {
                return Ok(None);
            } else {
                start.saturating_add(self.next_pts)
            };
            self.next_pts = self.next_pts.saturating_add(if decoded.duration > 0 {
                decoded.duration
            } else {
                step
            });
            decoded.sample_aspect_ratio = AVRational { num: 1, den: 1 };
            if self.filter.is_none() {
                self.filter = Some(Filters::convert_vulkan(decoded, base, AV_PIX_FMT_RGBA)?);
            }
            self.filter.as_mut().unwrap().write(decoded)?;
        }
    }
}

/// Keep a small set of open decoders. Each texture is a reference to a
/// converted hardware frame, independent of the decoder's reorder buffers.
pub(crate) struct DeviceCache {
    textures: Lru<(PathBuf, i64), Rc<Frame>>,
    decoders: Lru<PathBuf, Stream>,
}
impl Default for DeviceCache {
    fn default() -> Self {
        Self {
            textures: Lru::new(0),
            decoders: Lru::new(4),
        }
    }
}
impl DeviceCache {
    pub fn load(
        &mut self,
        request: &VideoRequest,
        device: &VideoDevice,
    ) -> Result<(Rc<Frame>, bool)> {
        let VideoRequest {
            path,
            micros,
            budget,
            ..
        } = request;
        self.textures.resize(*budget);
        let stamp = Version::read(path);
        let enabled =
            stamp.is_some() && std::env::var_os("LAYERCAKE_DISABLE_VIDEO_RETENTION").is_none();
        let stamp = stamp.unwrap_or_default();
        let key = (path.clone(), *micros);
        if let Some(frame) = self.textures.get(&key, stamp, enabled) {
            return Ok((frame.clone(), true));
        }
        let fresh = || {
            Stream::open(path, device)?
                .at(*micros, false)?
                .ok_or_else(|| "No frame at requested video time".to_owned())
        };
        if !enabled {
            return Ok((fresh()?, false));
        }
        if self.decoders.get(path, stamp, true).is_none() {
            self.decoders
                .insert(path.clone(), stamp, Stream::open(path, device)?, 1);
        }
        let result = self
            .decoders
            .get_mut(path, stamp, true)
            .unwrap()
            .at(*micros, true);
        let frame = match result {
            Ok(Some(frame)) => frame,
            other => {
                self.decoders.remove(path);
                other?;
                fresh()?
            }
        };
        Raster::validate(frame.width as u32, frame.height as u32)?;
        let cost = frame.width as usize * frame.height as usize * 4;
        self.textures.insert(key, stamp, frame.clone(), cost);
        Ok((frame, false))
    }
}
