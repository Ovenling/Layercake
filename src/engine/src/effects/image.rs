//! Pixels are native-endian 0xAARRGGBB. The caller specifies straight or
//! premultiplied channels by choosing the matching painting operation.
//! Read one visible row at a time. Wrapped images may have extra stride
//! containing padding that must neither be read nor overwritten.

pub(super) fn channels(pixel: u32) -> [u8; 4] {
    let [a, r, g, b] = pixel.to_be_bytes();
    [r, g, b, a]
}

pub(super) fn rgba([r, g, b, a]: [u8; 4]) -> u32 {
    u32::from_be_bytes([a, r, g, b])
}

// Match the backing rasterizer for positive channel values. On x86
// adding the half unit in f32 before truncation is observable immediately
// below 0.5, particularly when many translucent samples are averaged.
pub(super) fn byte32(value: f32) -> u8 {
    if cfg!(target_arch = "aarch64") {
        value.round() as u8
    } else {
        (value + 0.5) as u8
    }
}

#[derive(Clone, Copy)]
struct Size {
    width: i32,
    height: i32,
    stride: usize,
}

impl Size {
    fn valid(self) -> bool {
        self.width > 0
            && self.height > 0
            && self.stride >= self.width as usize
            && self.stride <= isize::MAX as usize / 4 / self.height as usize
    }
}

#[derive(Clone, Copy)]
pub(super) struct Image<'a> {
    pixels: &'a [u32],
    size: Size,
}

impl<'a> Image<'a> {
    pub fn width(self) -> i32 {
        self.size.width
    }
    pub fn height(self) -> i32 {
        self.size.height
    }
    pub fn valid(self) -> bool {
        self.size.valid()
    }
    pub fn same_size(self, other: Image) -> bool {
        self.width() == other.width() && self.height() == other.height()
    }

    pub fn row(self, y: i32) -> &'a [u32] {
        assert!(self.valid() && y >= 0 && y < self.height());
        let start = y as usize * self.size.stride;
        &self.pixels[start..start + self.size.width as usize]
    }
    pub fn at(self, x: i32, y: i32) -> u32 {
        self.row(y)[x as usize]
    }
    pub fn clamped(self, x: i32, y: i32) -> u32 {
        self.at(x.clamp(0, self.width() - 1), y.clamp(0, self.height() - 1))
    }

    pub fn pixels(data: &'a [u32], width: i32, height: i32, stride: usize) -> Self {
        let size = Size {
            width,
            height,
            stride,
        };
        assert!(size.valid() && data.len() >= stride * height as usize);
        Self { pixels: data, size }
    }
}

pub(super) struct Target<'a> {
    pixels: &'a mut [u32],
    size: Size,
}

pub(super) type Surface<'a> = Target<'a>;

impl Target<'_> {
    pub fn accepts(&self, source: Image) -> bool {
        self.size.valid()
            && source.valid()
            && self.size.width == source.width()
            && self.size.height == source.height()
    }
    pub fn row(&mut self, y: i32) -> &mut [u32] {
        assert!(self.size.valid() && y >= 0 && y < self.size.height);
        let start = y as usize * self.size.stride;
        &mut self.pixels[start..start + self.size.width as usize]
    }
}

impl<'a> Target<'a> {
    pub fn draw(&mut self, mut pixel: impl FnMut(i32, i32) -> u32) {
        for y in 0..self.size.height {
            let row = self.row(y);
            for (x, out) in row.iter_mut().enumerate() {
                *out = pixel(x as i32, y);
            }
        }
    }
    pub fn pixels(data: &'a mut [u32], width: i32, height: i32, stride: usize) -> Self {
        let size = Size {
            width,
            height,
            stride,
        };
        assert!(size.valid() && data.len() >= stride * height as usize);
        Self { pixels: data, size }
    }
}

pub(super) fn byte(value: f64) -> u8 {
    if cfg!(target_arch = "aarch64") {
        value.round() as u8
    } else {
        (value + 0.5) as u8
    }
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub(super) struct Bounds {
    pub x: i32,
    pub y: i32,
    pub width: i32,
    pub height: i32,
}
impl Image<'_> {
    pub fn bounds(self) -> Bounds {
        Bounds {
            x: 0,
            y: 0,
            width: self.width(),
            height: self.height(),
        }
    }
    pub fn alpha_bounds(self) -> Option<Bounds> {
        let mut left = self.width();
        let mut right = -1;
        let mut top = self.height();
        let mut bottom = -1;
        for y in 0..self.height() {
            let row = self.row(y);
            if let Some(x) = row.iter().position(|v| v >> 24 != 0) {
                left = left.min(x as i32);
                right = right.max(row.iter().rposition(|v| v >> 24 != 0).unwrap_or(x) as i32);
                top = top.min(y);
                bottom = y;
            }
        }
        (right >= left).then_some(Bounds {
            x: left,
            y: top,
            width: right - left + 1,
            height: bottom - top + 1,
        })
    }
}

// Texture coordinates are pixel centers. Beyond the half-pixel border
// samples are transparent, inside it taps clamp to the nearest texel.
impl Image<'_> {
    pub fn inside(self, x: f64, y: f64) -> bool {
        x >= -0.5 && y >= -0.5 && x <= self.width() as f64 - 0.5 && y <= self.height() as f64 - 0.5
    }

    pub fn accumulate(self, x: f64, y: f64, sum: &mut [f64; 4]) {
        let (left, top) = (x.floor() as i32, y.floor() as i32);
        let (fx, fy) = (x - left as f64, y - top as f64);
        for (dy, wy) in [1. - fy, fy].into_iter().enumerate() {
            for (dx, wx) in [1. - fx, fx].into_iter().enumerate() {
                let weight = wx * wy;
                let pixel = channels(self.clamped(left + dx as i32, top + dy as i32));
                for i in 0..4 {
                    sum[i] += pixel[i] as f64 * weight;
                }
            }
        }
    }
}

/// Keep the pixel in its original storage format while changing coverage.
/// Premultiplied RGB follows the same change of alpha as in blend.frag.
pub(super) fn with_alpha(pixel: u32, alpha: u8, premultiplied: bool) -> u32 {
    let old = pixel >> 24;
    if !premultiplied {
        return (pixel & 0x00ffffff) | ((alpha as u32) << 24);
    }
    if old == 0 || alpha == 0 {
        return 0;
    }
    let [r, g, b, _] = channels(pixel);
    let scale = |v: u8| {
        // Apply coverage at 16-bit precision before returning to bytes.
        let straight = ((v as u32 * 65535 + old / 2) / old).min(65535);
        let product = (straight * alpha as u32 + 127) / 255;
        ((product + 128) / 257) as u8
    };
    rgba([scale(r), scale(g), scale(b), alpha])
}

impl Surface<'_> {
    pub fn zip(&mut self, src: Image, mut f: impl FnMut(u32, u32) -> u32) {
        for y in 0..self.size.height {
            for (to, &from) in self.row(y).iter_mut().zip(src.row(y)) {
                *to = f(*to, from);
            }
        }
    }
}

impl<'a> Target<'a> {
    pub fn surface(data: &'a mut [u32], width: i32, height: i32) -> Self {
        let size = Size {
            width,
            height,
            stride: width as usize,
        };
        assert!(size.valid() && data.len() >= width as usize * height as usize);
        Self { pixels: data, size }
    }
}
