//! Color glyphs share advances, baselines and transforms with ordinary text.
//! PNG strikes (CBDT or sbix) use their own pixels-per-em. A COLR v0 glyph
//! consists of ordered outlines in the first CPAL palette.
use super::*;
use crate::paint::{Raster, shapes::fill};
use glam::{Affine2, Vec2};
use rustybuzz::ttf_parser::{RasterImageFormat, RgbaColor, Transform, colr};
use unicode_properties::{EmojiStatus, UnicodeEmoji};

pub(super) fn emoji(cluster: &str) -> Option<char> {
    let c = cluster.chars().next()?;
    if cluster.contains('\u{fe0e}') {
        return None;
    }
    use EmojiStatus::*;
    let default = matches!(
        c.emoji_status(),
        EmojiPresentation
            | EmojiPresentationAndModifierBase
            | EmojiPresentationAndEmojiComponent
            | EmojiPresentationAndModifierAndEmojiComponent
    );
    (default || c.is_emoji_char() && cluster.contains(['\u{fe0f}', '\u{200d}', '\u{20e3}']))
        .then_some(c)
}

pub(super) fn supported(face: &rustybuzz::Face<'_>) -> bool {
    let t = face.tables();
    t.colr.is_some() || t.cbdt.is_some() || t.sbix.is_some()
}

#[derive(Clone)]
pub(super) enum Layer {
    Image(Raster, Rect),
    Shape(Outline, Option<[u8; 4]>),
}
impl Layer {
    pub(super) fn bytes(&self) -> usize {
        match self {
            Self::Image(image, _) => image.bytes().len(),
            Self::Shape(path, _) => path.elements().len() * 24,
        }
    }
    pub(super) fn bounds(&self) -> Rect {
        match self {
            Self::Image(_, r) => *r,
            Self::Shape(path, _) => path.bounds(),
        }
    }
    pub(super) fn draw(
        &self,
        canvas: &mut Raster,
        matrix: Affine2,
        foreground: [u8; 4],
        opacity: f64,
    ) {
        let alpha = opacity * f64::from(foreground[3]) / 255.;
        match self {
            Self::Image(bitmap, r) => {
                let offset = Vec2::new(r.x as f32, r.y as f32);
                let size = Vec2::new(
                    r.width as f32 / bitmap.w as f32,
                    r.height as f32 / bitmap.h as f32,
                );
                canvas.blit(
                    bitmap,
                    matrix * Affine2::from_translation(offset) * Affine2::from_scale(size),
                    alpha,
                );
            }
            Self::Shape(path, Some(color)) => fill(canvas, path, matrix, *color, alpha),
            Self::Shape(path, None) => fill(canvas, path, matrix, foreground, opacity),
        }
    }
}

#[derive(Default)]
struct Palette {
    previous: Option<GlyphId>,
    layers: Vec<(GlyphId, Option<[u8; 4]>)>,
    unsupported: bool,
}
// The palette reader substitutes the supplied foreground for currentColor.
// Use a transparent non-black token to preserve the authored foreground.
const FOREGROUND: RgbaColor = RgbaColor {
    red: 1,
    green: 0,
    blue: 0,
    alpha: 0,
};
impl<'a> colr::Painter<'a> for Palette {
    fn outline_glyph(&mut self, id: GlyphId) {
        self.previous = Some(id)
    }
    fn paint(&mut self, paint: colr::Paint<'a>) {
        if let (Some(id), colr::Paint::Solid(c)) = (self.previous.take(), paint) {
            let color = (c != FOREGROUND).then_some([c.red, c.green, c.blue, c.alpha]);
            self.layers.push((id, color));
        } else {
            self.unsupported = true;
        }
    }
    // Complex COLR v1 paint graphs require a full gradient and compositing
    // engine. Fall back to the base outline for the complete glyph.
    fn push_clip(&mut self) {
        self.unsupported = true;
    }
    fn push_clip_box(&mut self, _: colr::ClipBox) {
        self.unsupported = true;
    }
    fn pop_clip(&mut self) {}
    fn push_layer(&mut self, _: colr::CompositeMode) {
        self.unsupported = true;
    }
    fn pop_layer(&mut self) {}
    fn push_transform(&mut self, _: Transform) {
        self.unsupported = true;
    }
    fn pop_transform(&mut self) {}
}

fn bitmap(bytes: &[u8]) -> Option<Raster> {
    use image::{ImageDecoder, codecs::png::PngDecoder};
    let decoder = PngDecoder::new(std::io::Cursor::new(bytes)).ok()?;
    let (w, h) = decoder.dimensions();
    if w > 2048 || h > 2048 || w == 0 || h == 0 {
        return None;
    }
    let image = image::DynamicImage::from_decoder(decoder)
        .ok()?
        .into_rgba8();
    Some(Raster::from_rgba(&image))
}

pub(super) fn layers(
    face: &rustybuzz::Face<'_>,
    id: GlyphId,
    style: &Font,
    origin: Point,
    images: &mut HashMap<GlyphId, Raster>,
) -> Vec<Layer> {
    let strike = style.size.ceil().max(1.) as u16;
    if let Some(img) = face.glyph_raster_image(id, strike)
        && img.format == RasterImageFormat::PNG
        && img.pixels_per_em > 0
    {
        let cached = match images.entry(id) {
            std::collections::hash_map::Entry::Occupied(data) => data.into_mut(),
            std::collections::hash_map::Entry::Vacant(data) => {
                let Some(decoded) = bitmap(img.data) else {
                    return vec![];
                };
                data.insert(decoded)
            }
        };
        let sy = style.size / f64::from(img.pixels_per_em);
        let sx = sy * style.stretch;
        let r = Rect {
            x: origin.x + sx * f64::from(img.x),
            y: origin.y - sy * (f64::from(img.y) + f64::from(cached.h)),
            width: sx * f64::from(cached.w),
            height: sy * f64::from(cached.h),
        };
        return vec![Layer::Image(cached.clone(), r)];
    }
    if !face.is_color_glyph(id) {
        return vec![];
    }
    let mut paint = Palette::default();
    if face
        .paint_color_glyph(id, 0, FOREGROUND, &mut paint)
        .is_none()
        || paint.unsupported
    {
        return vec![];
    }
    let sy = style.size / f64::from(face.units_per_em());
    paint
        .layers
        .into_iter()
        .map(|(gid, rgba)| {
            let mut sink = OutlineSink {
                path: Outline::with_rule(true),
                origin,
                sx: sy * style.stretch,
                sy,
            };
            face.outline_glyph(gid, &mut sink);
            Layer::Shape(sink.path, rgba)
        })
        .collect()
}
