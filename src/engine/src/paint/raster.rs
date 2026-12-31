//! One copy-on-write frame format for raster drawing, compositing and GPU
//! transfers. Pixels are premultiplied 0xAARRGGBB. BGRA byte order on desktop
//! lets graphics APIs upload the buffer without a per-layer channel shuffle.
use glam::Affine2;
use image::RgbaImage;
use std::sync::Arc;
use tiny_skia::{PixmapMut, PixmapRef, Transform};

#[derive(Clone)]
pub(crate) struct Raster {
    pub w: u32,
    pub h: u32,
    pixels: Arc<Vec<u32>>,
}

pub(crate) fn transform(m: Affine2) -> Transform {
    let [a, b, c, d, x, y] = m.to_cols_array();
    Transform::from_row(a, b, c, d, x, y)
}
pub(crate) fn pack([r, g, b, a]: [u8; 4]) -> u32 {
    let premul = |v: u8| ((v as u32 * a as u32 + 127) / 255) as u8;
    u32::from_be_bytes([a, premul(r), premul(g), premul(b)])
}
pub(crate) fn unpack(pixel: u32) -> [u8; 4] {
    let [a, r, g, b] = pixel.to_be_bytes();
    if a == 255 {
        return [r, g, b, a];
    }
    if a == 0 {
        return [0; 4];
    }
    let straight = |v: u8| ((v as u32 * 255 + a as u32 / 2) / a as u32).min(255) as u8;
    [straight(r), straight(g), straight(b), a]
}

impl Raster {
    pub fn validate(w: u32, h: u32) -> Result<(), String> {
        let n = w as u64 * h as u64;
        if n == 0 || n > 64 * 1024 * 1024 || w > 65536 || h > 65536 {
            return Err(format!("Unsupported surface size {w}×{h}"));
        }
        Ok(())
    }
    pub fn new(w: u32, h: u32) -> Self {
        assert!(Self::validate(w, h).is_ok());
        Self {
            w,
            h,
            pixels: Arc::new(vec![0; w as usize * h as usize]),
        }
    }
    pub fn like(&self) -> Self {
        Self::new(self.w, self.h)
    }
    pub fn from_pixels(w: u32, h: u32, pixels: Vec<u32>) -> Self {
        assert_eq!(w as usize * h as usize, pixels.len());
        Self {
            w,
            h,
            pixels: Arc::new(pixels),
        }
    }
    pub fn from_rgba(image: &RgbaImage) -> Self {
        Self::from_pixels(
            image.width(),
            image.height(),
            image.pixels().map(|p| pack(p.0)).collect(),
        )
    }
    pub fn rgba(&self, premultiplied: bool) -> Vec<u8> {
        let mut rgba = vec![0u8; self.pixels.len() * 4];
        if premultiplied {
            for (p, &v) in rgba.chunks_exact_mut(4).zip(self.pixels()) {
                let [a, r, g, b] = v.to_be_bytes();
                p.copy_from_slice(&[r, g, b, a])
            }
        } else {
            for (p, &v) in rgba.chunks_exact_mut(4).zip(self.pixels()) {
                p.copy_from_slice(&unpack(v))
            }
        }
        rgba
    }
    pub fn identity(&self) -> std::sync::Weak<Vec<u32>> {
        Arc::downgrade(&self.pixels)
    }
    pub fn pixels(&self) -> &[u32] {
        &self.pixels
    }
    pub fn pixels_mut(&mut self) -> &mut [u32] {
        Arc::make_mut(&mut self.pixels).as_mut_slice()
    }
    pub fn bytes(&self) -> &[u8] {
        bytemuck::cast_slice(self.pixels())
    }
    pub fn bytes_mut(&mut self) -> &mut [u8] {
        bytemuck::cast_slice_mut(self.pixels_mut())
    }
    pub fn surface(&mut self) -> PixmapMut<'_> {
        let (w, h) = (self.w, self.h);
        PixmapMut::from_bytes(self.bytes_mut(), w, h).expect("valid raster")
    }
    pub fn pixmap(&self) -> PixmapRef<'_> {
        PixmapRef::from_bytes(self.bytes(), self.w, self.h).expect("valid raster")
    }
    pub fn blit(&mut self, input: &Self, at: Affine2, opacity: f64) {
        if opacity <= 0. || !at.is_finite() || at.matrix2.determinant() == 0. {
            return;
        }
        if at == Affine2::IDENTITY && opacity >= 1. && self.w == input.w && self.h == input.h {
            self.composite(input, 0);
            return;
        }
        let paint = tiny_skia::PixmapPaint {
            opacity: opacity.clamp(0., 1.) as f32,
            quality: tiny_skia::FilterQuality::Bilinear,
            ..Default::default()
        };
        self.surface()
            .draw_pixmap(0, 0, input.pixmap(), &paint, transform(at), None)
    }
    pub fn resized(&self, w: u32, h: u32) -> Self {
        if self.w == w && self.h == h {
            return self.clone();
        }
        let raw = image::ImageBuffer::<image::Rgba<u8>, _>::from_raw(self.w, self.h, self.bytes())
            .unwrap();
        let pixels = image::imageops::resize(&raw, w, h, image::imageops::FilterType::Triangle);
        Self::from_pixels(
            w,
            h,
            pixels.pixels().map(|p| u32::from_ne_bytes(p.0)).collect(),
        )
    }
    pub fn faded(&self, opacity: f64) -> Self {
        if opacity >= 1. {
            return self.clone();
        }
        let mut out = self.clone();
        let k = (opacity.clamp(0., 1.) * 65535.).round() as u32;
        for p in out.pixels_mut() {
            *p = u32::from_ne_bytes(
                p.to_ne_bytes()
                    .map(|v| ((v as u32 * k + 32767) / 65535) as u8),
            )
        }
        out
    }
}
