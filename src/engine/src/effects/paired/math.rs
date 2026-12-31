//! Sampling uses the pixel-center convention of the texture sampler.
use super::{Color, Image, clamp, fract, hash, mix, smooth};
use crate::effects::{channels, rgba};
use std::ops::{Add, Mul, Sub};

#[derive(Clone, Copy)]
pub(super) struct Point {
    pub x: f32,
    pub y: f32,
}
pub(super) fn pt(x: f32, y: f32) -> Point {
    Point { x, y }
}
impl Add for Point {
    type Output = Self;
    fn add(self, r: Self) -> Self {
        pt(self.x + r.x, self.y + r.y)
    }
}
impl Sub for Point {
    type Output = Self;
    fn sub(self, r: Self) -> Self {
        pt(self.x - r.x, self.y - r.y)
    }
}
impl Mul<f32> for Point {
    type Output = Self;
    fn mul(self, t: f32) -> Self {
        pt(self.x * t, self.y * t)
    }
}
pub(super) fn dot(a: Point, b: Point) -> f32 {
    a.x * b.x + a.y * b.y
}
pub(super) fn length(v: Point) -> f32 {
    dot(v, v).sqrt()
}
pub(super) fn rotate(p: Point, angle: f32) -> Point {
    let (s, c) = angle.sin_cos();
    pt(c * p.x - s * p.y, s * p.x + c * p.y)
}

// All four directions share one horizontal motion.
pub(super) fn orient(p: Point, direction: i32) -> Point {
    match direction {
        1 => pt(1. - p.x, p.y),
        2 => pt(1. - p.y, p.x),
        3 => pt(p.y, p.x),
        _ => p,
    }
}
pub(super) fn unorient(p: Point, direction: i32) -> Point {
    match direction {
        2 => pt(p.y, 1. - p.x),
        _ => orient(p, direction),
    }
}
pub(super) fn coverage(distance: f32, edge: f32) -> f32 {
    smooth(-edge, edge, distance)
}
pub(super) fn luminous_rim(distance: f32, width: f32) -> f32 {
    let d = distance.abs();
    0.78 * (1. - smooth(0.25 * width, 1.2 * width, d)) + 0.22 * (1. - smooth(width, 4. * width, d))
}
pub(super) fn noise(p: Point, seed: i32) -> f32 {
    let x = p.x.floor();
    let y = p.y.floor();
    let fade = |t: f32| t * t * (3. - 2. * t);
    let u = fade(fract(p.x));
    let v = fade(fract(p.y));
    mix(
        mix(hash(x, y, seed), hash(x + 1., y, seed), u),
        mix(hash(x, y + 1., seed), hash(x + 1., y + 1., seed), u),
        v,
    )
}

pub(super) fn fbm(p: Point, seed: i32) -> f32 {
    0.57 * noise(p, seed) + 0.28 * noise(p * 2., seed + 1) + 0.15 * noise(p * 4., seed + 2)
}

pub(super) fn segment_distance(p: Point, a: Point, b: Point) -> f32 {
    let edge = b - a;
    length(p - a - edge * clamp(dot(p - a, edge) / dot(edge, edge).max(0.000001)))
}
pub(super) fn puzzle_distance(p: Point, cell: Point, grid: Point, seed: i32, radius: f32) -> f32 {
    let mut distance = p.x.min(1. - p.x).min(p.y).min(1. - p.y);
    if radius <= 0. {
        return distance;
    }
    // Each shared edge uses the same circle in both cells, one tab and one socket.
    let mut edge = |middle, protruding| {
        let circle = radius - length(p - middle);
        distance = if protruding {
            distance.max(circle)
        } else {
            distance.min(-circle)
        };
    };
    let offset = |x, y, s| {
        if hash(x, y, s) > 0.5 {
            0.45 * radius
        } else {
            -0.45 * radius
        }
    };
    if cell.x > 0. {
        let s = offset(cell.x, cell.y, seed);
        edge(pt(s, 0.5), s < 0.);
    }
    if cell.x < grid.x - 1. {
        let s = offset(cell.x + 1., cell.y, seed);
        edge(pt(1. + s, 0.5), s > 0.);
    }
    if cell.y > 0. {
        let s = offset(cell.x, cell.y, seed + 1);
        edge(pt(0.5, s), s < 0.);
    }
    if cell.y < grid.y - 1. {
        let s = offset(cell.x, cell.y + 1., seed + 1);
        edge(pt(0.5, 1. + s), s > 0.);
    }
    distance
}

impl Color {
    pub fn new(r: f32, g: f32, b: f32, a: f32) -> Self {
        Self { r, g, b, a }
    }
    pub fn shade(self, t: f32) -> Self {
        Self::new(self.r * t, self.g * t, self.b * t, self.a)
    }
    pub fn tint(self, r: f32, g: f32, b: f32) -> Self {
        Self::new(r * self.a, g * self.a, b * self.a, self.a)
    }
    fn texel(pixel: u32) -> Self {
        let [r, g, b, a] = channels(pixel).map(|n| n as f32 / 255.);
        Self { r, g, b, a }
    }
    pub fn premultiplied(self) -> u32 {
        let byte = |n: f32| crate::effects::image::byte32(clamp(n) * 255.);
        let alpha = byte(self.a);
        let [r, g, b] = [self.r, self.g, self.b].map(|n| byte(n).min(alpha));
        rgba([r, g, b, alpha])
    }
}
impl Add for Color {
    type Output = Self;
    fn add(self, c: Self) -> Self {
        Self::new(self.r + c.r, self.g + c.g, self.b + c.b, self.a + c.a)
    }
}
impl Mul<f32> for Color {
    type Output = Self;
    fn mul(self, t: f32) -> Self {
        Self::new(self.r * t, self.g * t, self.b * t, self.a * t)
    }
}
pub(super) fn lerp(a: Color, b: Color, t: f32) -> Color {
    a * (1. - t) + b * t
}
pub(super) fn sample(image: Image, uv: Point) -> Color {
    let x = clamp(uv.x) * image.width() as f32 - 0.5;
    let y = clamp(uv.y) * image.height() as f32 - 0.5;
    let (left, top) = (x.floor(), y.floor());
    let (fx, fy) = (x - left, y - top);
    let (ix, iy) = (left as i32, top as i32);
    let row = |ry: i32| {
        let pixels = image.row(ry.clamp(0, image.height() - 1));
        let texel = |rx: i32| Color::texel(pixels[rx.clamp(0, image.width() - 1) as usize]);
        let a = texel(ix);
        if fx == 0. {
            a
        } else {
            lerp(a, texel(ix.saturating_add(1)), fx)
        }
    };
    // Exact pixel centers are common, but a float round trip through
    // texture coordinates can leave a real fractional contribution.
    let upper = row(iy);
    if fy == 0. {
        upper
    } else {
        lerp(upper, row(iy.saturating_add(1)), fy)
    }
}
