//! Video sources and Preview playback share stream selection, orientation
//! and color conversion. Preserve a sequential decoder across adjacent reads.
use super::{
    av::*,
    decode::{self, Decoder},
    input::{self, check},
    native::{Filters, Frame, Result, Scaler},
};
use crate::{
    cache::{self, Lru, Version},
    paint::Raster,
};
use serde_json::{Value as Json, json};
use std::path::{Path, PathBuf};
const NO_PTS: i64 = i64::MIN;
const US: AVRational = AVRational {
    num: 1,
    den: 1_000_000,
};
fn scale(value: i64, from: AVRational, to: AVRational) -> i64 {
    if from.den <= 0 || to.num <= 0 {
        return 0;
    }
    unsafe { av_rescale_q(value, from, to) }
}
fn interval(stream: &AVStream, unit: AVRational) -> i64 {
    let rate = stream.avg_frame_rate;
    if rate.num > 0 && rate.den > 0 {
        scale(
            1,
            AVRational {
                num: rate.den,
                den: rate.num,
            },
            unit,
        )
        .max(1)
    } else if unit.den == 1_000_000 {
        33333
    } else {
        1
    }
}
fn orientation(stream: &AVStream, frame: &Frame) -> (String, bool) {
    unsafe {
        let data = av_frame_get_side_data(frame.0, AV_FRAME_DATA_DISPLAYMATRIX);
        if data.is_null() || (*data).size < 36 || (*data).data.is_null() {
            return input::orientation(stream);
        }
        let matrix = (*data).data.cast::<i32>();
        decode::transform(
            av_display_rotation_get(matrix),
            *matrix,
            *matrix.add(3),
            *matrix.add(4),
        )
    }
}
fn rgba(frame: &Frame) -> Result<Raster> {
    let (w, h) = (frame.width as u32, frame.height as u32);
    Raster::validate(w, h)?;
    let wide = frame.format == AV_PIX_FMT_RGBA64LE;
    let step = if wide { 8 } else { 4 };
    let stride = frame.linesize[0] as isize;
    let row = w as usize * step;
    if !matches!(frame.format, AV_PIX_FMT_RGBA | AV_PIX_FMT_RGBA64LE)
        || frame.data[0].is_null()
        || stride.unsigned_abs() < row
    {
        return Err("Invalid video pixel layout".into());
    }
    let mut output = Raster::new(w, h);
    for (y, dest) in output.pixels_mut().chunks_exact_mut(w as usize).enumerate() {
        // Only read active pixels. Frames may have padding or negative stride.
        let bytes =
            unsafe { std::slice::from_raw_parts(frame.data[0].offset(y as isize * stride), row) };
        for (src, p) in bytes.chunks_exact(step).zip(dest) {
            let color = if wide {
                std::array::from_fn(|i| {
                    ((u16::from_le_bytes([src[i * 2], src[i * 2 + 1]]) as u32 + 128) / 257) as u8
                })
            } else {
                [src[0], src[1], src[2], src[3]]
            };
            *p = crate::paint::pack(color);
        }
    }
    Ok(output)
}
#[derive(PartialEq)]
struct Format {
    chain: String,
    w: i32,
    h: i32,
    format: i32,
    space: AVColorSpace,
    range: AVColorRange,
    chroma: AVChromaLocation,
    #[cfg(av_src_alpha_mode)]
    alpha: AVAlphaMode,
}
#[derive(Default)]
struct Convert {
    filter: Option<(Format, Filters)>,
    scale: Option<Scaler>,
}
impl Convert {
    fn image(&mut self, stream: &AVStream, frame: &Frame, preview: bool) -> Result<(Raster, bool)> {
        Raster::validate(frame.width as u32, frame.height as u32)?;
        let (mut chain, swaps) = orientation(stream, frame);
        if preview {
            if !chain.is_empty() {
                chain.push(',')
            }
            chain.push_str(
                "scale=640:360:force_original_aspect_ratio=decrease:flags=bilinear,format=rgba",
            );
        }
        let source = if chain.is_empty() {
            frame
        } else {
            let key = Format {
                chain,
                w: frame.width,
                h: frame.height,
                format: frame.format,
                space: frame.colorspace,
                range: frame.color_range,
                chroma: frame.chroma_location,
                #[cfg(av_src_alpha_mode)]
                alpha: frame.alpha_mode,
            };
            if self.filter.as_ref().is_none_or(|(old, _)| *old != key) {
                let mut filter = Filters::new()?;
                filter.video_input(frame, stream.time_base)?;
                filter.connect(c"buffersink", &key.chain)?;
                self.filter = Some((key, filter));
            }
            let (_, filter) = self.filter.as_mut().unwrap();
            filter.write(frame)?;
            check(filter.pull(), "Cannot transform video")?;
            &filter.output
        };
        if preview || matches!(source.format, AV_PIX_FMT_RGBA | AV_PIX_FMT_RGBA64LE) {
            return Ok((rgba(source)?, swaps));
        }
        let mut rgb = Frame::new()?;
        let desc = unsafe { av_pix_fmt_desc_get(source.format) };
        if desc.is_null() {
            return Err("Unknown pixel format".into());
        }
        let high = unsafe { (*desc).comp[0].depth > 8 };
        rgb.width = source.width;
        rgb.height = source.height;
        rgb.format = if high {
            AV_PIX_FMT_RGBA64LE
        } else {
            AV_PIX_FMT_RGBA
        };
        rgb.color_range = AVCOL_RANGE_JPEG;
        rgb.colorspace = AVCOL_SPC_RGB;
        rgb.color_primaries = source.color_primaries;
        rgb.color_trc = source.color_trc;
        if self.scale.is_none() {
            self.scale = Some(Scaler::new()?)
        }
        self.scale.as_mut().unwrap().scale(&mut rgb, source)?;
        Ok((rgba(&rgb)?, swaps))
    }
}

pub(crate) fn preview(
    path: &Path,
    mut emit: impl FnMut(Json, &Raster) -> Result<()>,
) -> Result<i64> {
    let mut decoder = Decoder::open(path, AVMEDIA_TYPE_VIDEO, false)?;
    let duration = (decoder.input.duration(decoder.stream()) * 1000.).max(0.) as i64;
    let audio = decoder.input.stream(AVMEDIA_TYPE_AUDIO).is_some();
    let interval = interval(decoder.stream(), US);
    let time_base = decoder.stream().time_base;
    let mut convert = Convert::default();
    let mut first = NO_PTS;
    let mut next = 0;
    let mut any = false;
    while decoder.next()? {
        let f = &decoder.frame;
        let (pixels, swap) = convert.image(decoder.stream(), f, true)?;
        let (w, h) = if swap {
            (f.height, f.width)
        } else {
            (f.width, f.height)
        };
        let mut time = next;
        if f.best_effort_timestamp != NO_PTS {
            if first == NO_PTS {
                first = f.best_effort_timestamp
            }
            time = scale(f.best_effort_timestamp.saturating_sub(first), time_base, US).max(0);
        }
        next = time.saturating_add(if f.duration > 0 {
            scale(f.duration, time_base, US)
        } else {
            interval
        });
        emit(
            json!({"originalWidth":w,"originalHeight":h,"ptsUs":time,"ms":duration,"audio":audio}),
            &pixels,
        )?;
        any = true;
    }
    if !any {
        return Err("No video frames".into());
    }
    Ok(next)
}

struct Cursor {
    decoder: Decoder,
    convert: Convert,
    last: i64,
    selected: i64,
}
impl Cursor {
    fn open(path: &Path, hardware: bool) -> Result<Self> {
        let decoder = Decoder::open(path, AVMEDIA_TYPE_VIDEO, hardware)
            .map_err(|e| format!("Cannot decode video {}: {e}", path.display()))?;
        Ok(Self {
            decoder,
            convert: Convert::default(),
            last: 0,
            selected: NO_PTS,
        })
    }
    fn at(&mut self, micros: i64, seek: bool) -> Result<Option<Raster>> {
        let decoder = &mut self.decoder;
        let stream = decoder.stream();
        let base = stream.time_base;
        let start = unsafe { (*decoder.input.format).start_time };
        let start = if start == NO_PTS {
            0
        } else {
            scale(start, US, base)
        };
        let target = start.saturating_add(scale(micros, US, base));
        let step = interval(stream, base);
        if seek && (micros < self.last || micros - self.last > 2_000_000) {
            if decoder.seek(target).is_err() {
                return Ok(None);
            }
            self.selected = NO_PTS;
        }
        self.last = micros;
        while self.selected == NO_PTS || self.selected < target {
            if !decoder.next()? {
                return Err("No frame at the requested video time.".into());
            }
            let frame = &decoder.frame;
            let pts = frame.best_effort_timestamp;
            if pts != NO_PTS {
                self.selected = pts
            } else if seek {
                return Ok(None);
            } else if self.selected == NO_PTS {
                self.selected = start
            } else {
                self.selected = self.selected.saturating_add(if frame.duration > 0 {
                    frame.duration
                } else {
                    step
                })
            }
        }
        let frame = decoder.transfer()?;
        self.convert
            .image(decoder.stream(), &frame, false)
            .map(|(image, _)| Some(image))
    }
}
pub(crate) mod avif;
mod hardware;
pub(crate) use hardware::{DeviceCache, VideoRequest};

fn timestamp(seconds: f64) -> Result<i64> {
    if !seconds.is_finite() || seconds < 0. {
        return Err("Video source time must be finite and non-negative.".into());
    }
    if seconds * 1_000_000. >= i64::MAX as f64 {
        return Err("Video source time is out of range.".into());
    }
    let micros = ((seconds * 1_000_000_000.).round() / 1000.) as i64;
    Ok(micros)
}

pub(crate) struct VideoCache {
    sources: Lru<PathBuf, hardware::Source>,
    device_budget: usize,
    images: Lru<(PathBuf, bool, i64), Raster>,
    decoders: Lru<(PathBuf, bool), Cursor>,
}
impl Default for VideoCache {
    fn default() -> Self {
        Self {
            images: Lru::new(cache::video_budget(1)),
            sources: Lru::new(32),
            device_budget: 128 << 20,
            decoders: Lru::new(4),
        }
    }
}
impl VideoCache {
    pub fn retained(&self) -> usize {
        self.images.retained()
    }
    pub fn resize(&mut self, workers: usize) {
        self.device_budget = (128usize << 20) / workers.max(1);
        self.images.resize(cache::video_budget(workers))
    }
    pub fn load(&mut self, path: &Path, seconds: f64, hardware: bool) -> Result<(Raster, bool)> {
        let micros = timestamp(seconds)?;
        let path = path.canonicalize().unwrap_or_else(|_| path.into());
        let stamp = Version::read(&path);
        let enabled =
            stamp.is_some() && std::env::var_os("LAYERCAKE_DISABLE_VIDEO_RETENTION").is_none();
        let stamp = stamp.unwrap_or_default();
        let key = (path.clone(), hardware, micros);
        if let Some(image) = self.images.get(&key, stamp, enabled) {
            return Ok((image.clone(), true));
        }
        let entry = (path.clone(), hardware);
        if !enabled {
            let image = Cursor::open(&path, hardware)?
                .at(micros, false)?
                .ok_or("No frame at requested time")?;
            return Ok((image, false));
        }
        if self.decoders.get(&entry, stamp, true).is_none() {
            self.decoders
                .insert(entry.clone(), stamp, Cursor::open(&path, hardware)?, 1);
        }
        let result = self
            .decoders
            .get_mut(&entry, stamp, true)
            .unwrap()
            .at(micros, true);
        let image = match result {
            Ok(Some(image)) => image,
            status => {
                self.decoders.remove(&entry);
                status?;
                // Non-seekable or untimestamped media. Synthetic timestamps
                // stay confined to a fresh sequential decoder.
                Cursor::open(&path, hardware)?
                    .at(micros, false)?
                    .ok_or("No frame at requested time")?
            }
        };
        self.images
            .insert(key, stamp, image.clone(), image.bytes().len());
        Ok((image, false))
    }
}
