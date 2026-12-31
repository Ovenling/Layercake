//! CPU pixels and GPU parameters share the same effect descriptions.
mod blend;
mod extended;
mod flag;
pub(crate) mod gpu;
mod image;
mod options;
mod outline;
pub(crate) use outline::Paint as Outline;
mod paired;
pub(crate) use paired::blend_params;
mod software;
pub(crate) use software::History;
mod transition;

use image::{Image, Target, channels, rgba};
use options::{Options, Rgba};

fn fract(x: f32) -> f32 {
    x - x.floor()
}
fn mix(a: f32, b: f32, t: f32) -> f32 {
    a + (b - a) * t
}
fn clamp(x: f32) -> f32 {
    x.clamp(0., 1.)
}
fn smooth(a: f32, b: f32, x: f32) -> f32 {
    let t = clamp((x - a) / (b - a));
    t * t * (3. - 2. * t)
}

// These constants and the low 24 bits match both GLSL transition kernels.
fn hash(x: f32, y: f32, seed: i32) -> f32 {
    let mut n = (x as i32 as u32).wrapping_mul(1_664_525)
        ^ (y as i32 as u32).wrapping_mul(1_013_904_223)
        ^ (seed as u32).wrapping_mul(747_796_405);
    n ^= n >> 16;
    n = n.wrapping_mul(2_246_822_519);
    n ^= n >> 13;
    (n & 0x00ff_ffff) as f32 / 16_777_216.
}

fn scramble(mut bits: u32) -> u32 {
    bits ^= bits >> 16;
    bits = bits.wrapping_mul(0x7feb_352d);
    bits ^= bits >> 15;
    bits = bits.wrapping_mul(0x846c_a68b);
    bits ^ (bits >> 16)
}

pub(crate) fn normalize(value: &str) -> std::borrow::Cow<'_, str> {
    if value.bytes().any(|b| b.is_ascii_uppercase() || b == b'_') {
        value.to_ascii_lowercase().replace('_', "-").into()
    } else {
        value.into()
    }
}

use crate::{paint::Raster, scene::value::Value};
use serde_json::Value as Json;

#[inline]
pub(crate) fn over(dst: u32, src: u32) -> u32 {
    let a = src >> 24;
    if a == 0 {
        return dst;
    }
    if a == 255 || dst == 0 {
        return src;
    }
    // Parallel 8-bit lanes with a guard byte for the rounding.
    let scale = |v: u32| {
        let x = (v & 0x00ff00ff) * (255 - a) + 0x00800080;
        ((x + ((x >> 8) & 0x00ff00ff)) >> 8) & 0x00ff00ff
    };
    src.wrapping_add(scale(dst) | (scale(dst >> 8) << 8))
}
impl Raster {
    fn read(&self) -> Image<'_> {
        Image::pixels(self.pixels(), self.w as i32, self.h as i32, self.w as usize)
    }
    fn write(&mut self) -> Target<'_> {
        let (w, h) = (self.w, self.h);
        Target::pixels(self.pixels_mut(), w as i32, h as i32, w as usize)
    }
    fn edit(&mut self) -> image::Surface<'_> {
        let (w, h) = (self.w, self.h);
        image::Surface::surface(self.pixels_mut(), w as i32, h as i32)
    }
    pub fn composite(&mut self, top: &Raster, mode: i32) {
        if self.w != top.w || self.h != top.h {
            return;
        }
        if mode == 0 {
            let top = top.pixels();
            let bottom = self.pixels_mut();
            for (dst, &src) in bottom.iter_mut().zip(top) {
                *dst = over(*dst, src);
            }
        } else {
            blend::blend_argb32(mode, top.read(), self.edit());
        }
    }
    pub fn combine_mask(&mut self, other: &Raster, mode: &str) {
        blend::combine_mask(mode, other.read(), self.edit())
    }
    pub fn matte(&mut self, mask: &Raster, mode: i32) {
        blend::apply_matte(mode, mask.read(), self.edit(), true, true);
    }
    pub fn paired(&mut self, other: &Raster, options: &Json) -> Result<(), String> {
        let v = Value::from_json(options);
        let opt = paired::Paired::parse(Options(v.object().ok_or("Invalid transition")?))
            .ok_or("Invalid paired transition parameters")?;
        if opt.progress <= 0. {
            return Ok(());
        }
        if opt.progress >= 1. {
            *self = other.clone();
            return Ok(());
        }
        let mut out = self.like();
        if !paired::paired_transition(self.read(), other.read(), out.write(), &opt) {
            return Err("Cannot render paired transition".into());
        }
        *self = out;
        Ok(())
    }
    pub fn filter_fallback(&self, name: &str, params: &Json, seconds: f64) -> Option<Self> {
        let apply = match name {
            "flag_wave" | "flag-wave" => flag::flag_wave,
            "dashed_outline" | "dashed-outline" => outline::dashed_outline,
            _ => return None,
        };
        let data = Value::from_json(params);
        let Some(fields) = data.object() else {
            return Some(self.clone());
        };
        let mut output = self.like();
        Some(
            if apply(self.read(), output.write(), Options(fields), seconds) {
                output
            } else {
                self.clone()
            },
        )
    }
    fn straight(&self) -> Self {
        let mut dest = self.clone();
        for v in dest.pixels_mut() {
            if *v >> 24 != 255 {
                *v = rgba(crate::paint::unpack(*v));
            }
        }
        dest
    }
    fn premultiply(&mut self) {
        for pixel in self.pixels_mut() {
            if *pixel >> 24 < 255 {
                let [r, g, b, a] = channels(*pixel);
                let pm = |n| ((u32::from(n) * a as u32 + 127) / 255) as u8;
                *pixel = rgba([pm(r), pm(g), pm(b), a]);
            }
        }
    }
}
