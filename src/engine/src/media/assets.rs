//! Image decoding. The renderer consumes straight sRGBA. Animated images
//! have a bounded frame cache and are reopened on seeks beyond it.
use super::lottie::Lottie;
use image::{AnimationDecoder, DynamicImage, ImageDecoder, ImageReader, RgbaImage};
use serde_json::{Value as Json, json};
use std::{
    fs,
    io::{BufRead, BufReader, Cursor},
    path::{Path, PathBuf},
};

enum SourceFile {
    Svg,
    JpegXl,
    Avif,
    Bitmap(ImageReader<BufReader<fs::File>>),
}
fn is_jxl(bytes: &[u8]) -> bool {
    bytes.starts_with(b"\xff\x0a") || bytes.starts_with(b"\0\0\0\x0cJXL \x0d\x0a\x87\x0a")
}

fn source(path: &Path) -> Result<SourceFile, String> {
    // A downloaded image, including a negotiated AVIF or JPEG XL, can have
    // an unrelated URL suffix. Inspect the stream before using the extension.
    let open = |e| format!("Cannot read image {}: {e}", path.display());
    let mut stream = BufReader::new(fs::File::open(path).map_err(open)?);
    let head = stream.fill_buf().map_err(open)?;
    if is_jxl(head) {
        return Ok(SourceFile::JpegXl);
    }
    if matches!(head.get(4..12), Some(b"ftypavif" | b"ftypavis")) {
        return Ok(SourceFile::Avif);
    }
    let suffix = path
        .extension()
        .and_then(|p| p.to_str())
        .unwrap_or_default()
        .to_ascii_lowercase();
    if image::guess_format(head).is_err() {
        match suffix.as_str() {
            "svg" | "svgz" => return Ok(SourceFile::Svg),
            "avif" => return Ok(SourceFile::Avif),
            "jxl" => return Ok(SourceFile::JpegXl),
            _ => {}
        }
    }
    let mut reader = ImageReader::new(stream);
    if let Some(format) = image::ImageFormat::from_extension(suffix) {
        reader.set_format(format)
    }
    Ok(SourceFile::Bitmap(
        reader.with_guessed_format().map_err(open)?,
    ))
}
fn dimensions(w: u32, h: u32) -> Result<(), String> {
    crate::paint::Raster::validate(w, h).map_err(|_| format!("Invalid or oversized image: {w}×{h}"))
}
fn svg(path: &Path) -> Result<resvg::usvg::Tree, String> {
    let bytes = fs::read(path).map_err(|e| e.to_string())?;
    let mut options = resvg::usvg::Options::default();
    if bytes.windows(5).any(|b| b == b"<text") {
        options.fontdb_mut().load_system_fonts()
    }
    resvg::usvg::Tree::from_data(&bytes, &options).map_err(|e| e.to_string())
}
fn jxl(path: &Path) -> Result<jxl_oxide::JxlImage, String> {
    jxl_builder().open(path).map_err(|e| e.to_string())
}

fn jxl_builder() -> jxl_oxide::JxlImageBuilder {
    jxl_oxide::JxlImage::builder().alloc_tracker(jxl_oxide::AllocTracker::with_limit(1 << 30))
}

fn jxl_frame(image: &jxl_oxide::JxlImage, index: usize) -> Result<RgbaImage, String> {
    let (w, h) = (image.width(), image.height());
    let render = image.render_frame(index).map_err(|e| e.to_string())?;
    let mut stream = render.stream();
    let n = stream.channels() as usize;
    if !(1..=4).contains(&n) {
        return Err("Unsupported JPEG XL channel count".into());
    }
    let mut buf = vec![0u8; w as usize * h as usize * n];
    if stream.write_to_buffer(&mut buf) != buf.len() {
        return Err("Incomplete JPEG XL image".into());
    }
    let mut pixels = RgbaImage::new(w, h);
    for (out, p) in pixels.pixels_mut().zip(buf.chunks_exact(n)) {
        out.0 = match p {
            [l] => [*l, *l, *l, 255],
            [l, a] => [*l, *l, *l, *a],
            [r, g, b] => [*r, *g, *b, 255],
            [r, g, b, a] => [*r, *g, *b, *a],
            _ => return Err("Unsupported JPEG XL channel count".into()),
        };
    }
    Ok(pixels)
}
pub(crate) fn image_info(path: &Path) -> Result<Json, String> {
    let (w, h) = match source(path)? {
        SourceFile::Svg => {
            let size = svg(path)?.size().to_int_size();
            (size.width(), size.height())
        }
        SourceFile::JpegXl => {
            let image = jxl(path)?;
            (image.width(), image.height())
        }
        SourceFile::Avif => super::video::avif::size(path)?,
        SourceFile::Bitmap(reader) => {
            use image::metadata::Orientation::*;
            let mut decoder = reader
                .into_decoder()
                .map_err(|e| format!("Cannot read image {}: {e}", path.display()))?;
            let (w, h) = decoder.dimensions();
            match decoder.orientation().map_err(|e| e.to_string())? {
                Rotate90 | Rotate270 | Rotate90FlipH | Rotate270FlipH => (h, w),
                _ => (w, h),
            }
        }
    };
    dimensions(w, h)?;
    Ok(json!({"width":w,"height":h}))
}
pub(crate) fn load_image(path: &Path, target: Option<(u32, u32)>) -> Result<RgbaImage, String> {
    match source(path)? {
        SourceFile::Svg => {
            let tree = svg(path)?;
            let size = tree.size();
            let (w, h) =
                target.unwrap_or((size.width().ceil() as u32, size.height().ceil() as u32));
            dimensions(w, h)?;
            let mut pix = tiny_skia::Pixmap::new(w, h).ok_or("Invalid SVG size")?;
            resvg::render(
                &tree,
                tiny_skia::Transform::from_scale(w as f32 / size.width(), h as f32 / size.height()),
                &mut pix.as_mut(),
            );
            let mut bytes = pix.take();
            demultiply(&mut bytes);
            RgbaImage::from_raw(w, h, bytes).ok_or("Invalid SVG dimensions".into())
        }
        SourceFile::Avif => super::video::avif::load(path),
        SourceFile::JpegXl => {
            let image = jxl(path)?;
            let (w, h) = (image.width(), image.height());
            dimensions(w, h)?;
            jxl_frame(&image, 0)
        }
        SourceFile::Bitmap(reader) => {
            let mut decoder = reader.into_decoder().map_err(|e| e.to_string())?;
            let (w, h) = decoder.dimensions();
            dimensions(w, h)?;
            let orientation = decoder.orientation().map_err(|e| e.to_string())?;
            let mut image = DynamicImage::from_decoder(decoder).map_err(|e| e.to_string())?;
            image.apply_orientation(orientation);
            Ok(image.into_rgba8())
        }
    }
}
pub(crate) fn demultiply(rgba: &mut [u8]) {
    for p in rgba.chunks_exact_mut(4) {
        let a = u32::from(p[3]);
        if a == 0 {
            p[..3].fill(0)
        } else if a != 255 {
            for c in &mut p[..3] {
                *c = ((u32::from(*c) * 255 + a / 2) / a).min(255) as u8
            }
        }
    }
}

struct Raster {
    data: Vec<u8>,
    ends: Vec<f64>,
    cached: Vec<RgbaImage>,
}
enum Source {
    Vector(Box<Lottie>, usize),
    Bitmap(Raster),
    JpegXl(Box<jxl_oxide::JxlImage>, Vec<f64>),
}
pub(crate) struct Animated {
    pub width: u32,
    pub height: u32,
    pub duration: f64,
    pub fps: f64,
    pub resources: Vec<PathBuf>,
    source: Source,
}
fn frames(data: &[u8]) -> Result<image::Frames<'_>, String> {
    use image::{
        ImageFormat::*,
        codecs::{gif::GifDecoder, png::PngDecoder, webp::WebPDecoder},
    };
    let stream = Cursor::new(data);
    let frame = match image::guess_format(data).map_err(|e| e.to_string())? {
        Gif => GifDecoder::new(stream)
            .map_err(|e| e.to_string())?
            .into_frames(),
        WebP => WebPDecoder::new(stream)
            .map_err(|e| e.to_string())?
            .into_frames(),
        Png if super::animation::animated_png(data) => PngDecoder::new(stream)
            .and_then(|v| v.apng())
            .map_err(|e| e.to_string())?
            .into_frames(),
        _ => {
            let image = image::load_from_memory(data).map_err(|e| e.to_string())?;
            image::Frames::new(Box::new(std::iter::once(Ok(image::Frame::new(
                image.into_rgba8(),
            )))))
        }
    };
    Ok(frame)
}
impl Animated {
    pub fn open(path: &Path, format: &str) -> Result<Self, String> {
        if !fs::metadata(path).is_ok_and(|m| m.is_file() && m.len() <= 64 << 20) {
            return Err(format!(
                "Missing animation asset or file exceeds 64 MiB: {}",
                path.display()
            ));
        }
        let data = fs::read(path).map_err(|e| e.to_string())?;
        let mut resources = vec![];
        if format == "lottie" {
            let desc: Json = serde_json::from_slice(&data)
                .map_err(|_| "Lottie requires a JSON animation file.")?;
            if !desc.is_object() {
                return Err("Lottie requires a JSON animation file.".into());
            }
            let parent = path.parent().unwrap_or(Path::new("."));
            for entry in desc["assets"].as_array().into_iter().flatten() {
                if let Some(name) = entry["p"]
                    .as_str()
                    .filter(|p| !p.is_empty() && !p.starts_with("data:"))
                {
                    let resource = parent.join(entry["u"].as_str().unwrap_or("")).join(name);
                    if !resource.exists() {
                        return Err(format!("Missing external Lottie image: {name}"));
                    }
                    resources.push(resource)
                }
            }
            let art = Box::new(Lottie::new(desc, parent)?);
            let (w, h) = (art.composition.width, art.composition.height);
            if w == 0 || h == 0 || w.saturating_mul(h) > 16_777_216 {
                return Err("Invalid Lottie dimensions.".into());
            }
            let fps = art.composition.frame_rate;
            let count = (art.composition.frames.end - art.composition.frames.start).ceil() as usize;
            let duration = count as f64 / fps;
            if !duration.is_finite() || duration <= 0. {
                return Err("Invalid Lottie duration.".into());
            }
            return Ok(Self {
                width: w as u32,
                height: h as u32,
                fps,
                duration,
                resources,
                source: Source::Vector(art, count),
            });
        }
        if format != "image" {
            return Err(format!("Unknown animated asset format: {format}"));
        }
        // Recognize both bare codestreams and boxed JPEG XL by signature.
        // Downloaded assets need not retain the extension.
        if is_jxl(&data) {
            return Self::jpeg_xl(&data);
        }
        let (width, height) = ImageReader::new(Cursor::new(&data))
            .with_guessed_format()
            .map_err(|e| e.to_string())?
            .into_dimensions()
            .map_err(|e| e.to_string())?;
        if width == 0 || height == 0 || u64::from(width) * u64::from(height) > 16_777_216 {
            return Err("Invalid or oversized animated image".into());
        }
        let mut duration = 0.;
        let (mut size, mut ends, mut cached) = (0usize, vec![], vec![]);
        for item in frames(&data)? {
            let f = item.map_err(|e| e.to_string())?;
            let (n, d) = f.delay().numer_denom_ms();
            duration += if d == 0 || n == 0 {
                0.1
            } else {
                n as f64 / d as f64 / 1000.
            };
            ends.push(duration);
            if ends.len() > 1_000_000 {
                return Err("Animated image has too many frames.".into());
            }
            size = size.saturating_add(f.buffer().len());
            if size <= 128 << 20 {
                cached.push(f.into_buffer())
            }
        }
        if ends.is_empty() {
            return Err("No frames in animated image".into());
        }
        let fps = ends.len() as f64 / duration;
        Ok(Self {
            width,
            height,
            duration,
            fps,
            resources,
            source: Source::Bitmap(Raster { data, ends, cached }),
        })
    }
    fn jpeg_xl(data: &[u8]) -> Result<Self, String> {
        let image = jxl_builder().read(data).map_err(|e| e.to_string())?;
        let (width, height) = (image.width(), image.height());
        let count = image.num_loaded_keyframes();
        if !image.is_loading_done() || !(1..=1_000_000).contains(&count) {
            return Err("Incomplete or oversized JPEG XL animation".into());
        }
        if width == 0 || height == 0 || u64::from(width) * u64::from(height) > 16_777_216 {
            return Err("Invalid or oversized animated image".into());
        }
        let tick = image
            .image_header()
            .metadata
            .animation
            .as_ref()
            .map(|a| f64::from(a.tps_denominator) / f64::from(a.tps_numerator))
            .unwrap_or(0.);
        // Only displayed keyframes advance the clock. Keep reference frames
        // inside the decoder so seeking backwards preserves compositing.
        let mut ends = Vec::with_capacity(count);
        let mut duration = 0.;
        for i in 0..count {
            let header = image.frame_header(i).ok_or("Missing JPEG XL frame")?;
            let delay = f64::from(header.duration) * tick;
            duration += if delay.is_finite() && delay > 0. {
                delay
            } else {
                0.1
            };
            ends.push(duration);
        }
        Ok(Self {
            width,
            height,
            duration,
            fps: count as f64 / duration,
            resources: vec![],
            source: Source::JpegXl(Box::new(image), ends),
        })
    }

    pub fn render(&self, seconds: f64, width: u32, height: u32) -> Result<RgbaImage, String> {
        dimensions(width, height)?;
        match &self.source {
            Source::Vector(animation, count) => {
                let frame = super::animation::lottie_frame(seconds, self.fps, *count);
                animation.render(frame, width, height)
            }
            Source::JpegXl(image, ends) => {
                jxl_frame(image, super::animation::animation_frame(ends, seconds))
            }
            Source::Bitmap(raster) => {
                let index = super::animation::animation_frame(&raster.ends, seconds);
                if let Some(frame) = raster.cached.get(index) {
                    return Ok(frame.clone());
                }
                frames(&raster.data)?
                    .nth(index)
                    .ok_or("Missing animation frame")?
                    .map(|f| f.into_buffer())
                    .map_err(|e| e.to_string())
            }
        }
    }
}
pub(crate) fn animation_info(path: &Path, format: &str) -> Result<Json, String> {
    let asset = Animated::open(path, format)?;
    Ok(
        json!({"width":asset.width,"height":asset.height,"fps":asset.fps,"duration":asset.duration,"resources":asset.resources}),
    )
}
