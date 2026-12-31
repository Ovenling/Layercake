//! Outgoing coverage, in the style order of effects/transition.glsl.
//! Adapted from Noctalia's lockscreen_transition_program.cpp (MIT).
//! See src/third_party/noctalia for attribution and changes.
use super::{Image, Options, Target, channels, clamp, fract, hash, mix, rgba, smooth};
use std::f32::consts::PI;

#[derive(Clone, Copy, PartialEq)]
#[repr(i32)]
enum Style {
    Fade,
    Wipe,
    Disc,
    Stripes,
    Zoom,
    Honeycomb,
    Vortex,
    Pixel,
    Diamond,
    Golden,
    Melt,
}
use Style::*;

pub(super) struct Transition {
    style: Style,
    pub(super) progress: f32,
    edge_smoothness: f32,
    center_x: f32,
    center_y: f32,
    direction: i32,
    stripe_count: i32,
    angle: f32,
    cell_size: f32,
    pub(super) invert: bool,
}

impl Transition {
    pub fn uniforms(&self) -> [[f32; 4]; 3] {
        [
            [
                self.style as i32 as f32,
                self.progress,
                self.edge_smoothness,
                self.direction as f32,
            ],
            [
                self.center_x,
                self.center_y,
                self.stripe_count as f32,
                self.angle,
            ],
            [self.cell_size, f32::from(self.invert), 0., 0.],
        ]
    }

    pub fn parse(o: Options) -> Option<Self> {
        let style = match o.text("style", "") {
            "fade" => Fade,
            "wipe" => Wipe,
            "disc" => Disc,
            "stripes" => Stripes,
            "zoom" => Zoom,
            "honeycomb" => Honeycomb,
            "vortex" => Vortex,
            "pixel" => Pixel,
            "diamond" => Diamond,
            "golden" => Golden,
            "melt" => Melt,
            _ => return None,
        };
        let cell_size = o.scalar("cell-size", 0.08, 0., 1.)?;
        if cell_size <= 0. {
            return None;
        }
        Some(Self {
            style,
            progress: o.scalar("progress", 0., 0., 1.)?,
            edge_smoothness: o.scalar("edge-smoothness", 0.3, 0., 1.)?,
            center_x: o.scalar("center-x", 0.5, 0., 1.)?,
            center_y: o.scalar("center-y", 0.5, 0., 1.)?,
            direction: o.direction("right")?,
            stripe_count: o.integer("stripe-count", 10, 1, 64)?,
            angle: o.angle()?,
            cell_size,
            invert: o.boolean("invert")?,
        })
    }
}

// Precompute canvas-dependent terms once. Coordinates are in screen heights.
struct Coverage<'a> {
    options: &'a Transition,
    aspect: f32,
    cx: f32,
    cy: f32,
    farthest: f32,
    feather: f32,
    sine: f32,
    cosine: f32,
}
impl<'a> Coverage<'a> {
    fn new(o: &'a Transition, aspect: f32) -> Self {
        let cx = o.center_x * aspect;
        let cy = o.center_y;
        let (sine, cosine) = (o.angle * PI / 180.).sin_cos();
        Self {
            options: o,
            aspect,
            cx,
            cy,
            farthest: cx.max(aspect - cx).hypot(cy.max(1. - cy)),
            feather: mix(0.001, 0.5, o.edge_smoothness * o.edge_smoothness),
            sine,
            cosine,
        }
    }
    fn at(&self, u: f32, v: f32) -> f32 {
        let o = self.options;
        let p = o.progress;
        let x = u * self.aspect;
        let y = v;
        let dx = x - self.cx;
        let dy = y - self.cy;
        let feather = self.feather;
        let radial = || dx.hypot(dy);
        let sweep = |value, range, softness| {
            let edge = p * (range + 2. * softness) - softness;
            smooth(edge - softness, edge + softness, value)
        };
        let delayed = |delay: f32| clamp((p - delay) / (1. - delay).max(0.0001));
        match o.style {
            Fade | Zoom => 1. - p,
            Wipe => sweep(
                match o.direction {
                    1 => 1. - u,
                    2 => 1. - v,
                    3 => v,
                    _ => u,
                },
                1.,
                feather,
            ),
            Disc => sweep(radial(), self.farthest, feather),
            Stripes => {
                let position = x * self.cosine + y * self.sine;
                let offset = -x * self.sine + y * self.cosine;
                let width =
                    (self.aspect * self.cosine.abs() + self.sine.abs()) / o.stripe_count as f32;
                let stripe = position / width.max(0.0001);
                let odd = fract(stripe.floor() * 0.5) > 0.25;
                let span = self.aspect * self.sine.abs() + self.cosine.abs();
                let t = delayed((offset / span.max(0.0001)).abs() * 0.3);
                let f = mix(0.001, 0.3, o.edge_smoothness * o.edge_smoothness);
                let edge = if odd {
                    mix(1. + f, -f, t)
                } else {
                    mix(-f, 1. + f, t)
                };
                let value = smooth(edge - f, edge + f, fract(stripe));
                if odd { 1. - value } else { value }
            }
            Honeycomb => {
                let size = o.cell_size.max(0.0001);
                let root = 3_f32.sqrt();
                let q = x * (2. / 3.) / size;
                let r = (-x / 3. + root / 3. * y) / size;
                let h = -q - r;
                let mut rx = (q + 0.5).floor();
                let ry = (h + 0.5).floor();
                let mut rz = (r + 0.5).floor();
                let (dx, dy, dz) = ((rx - q).abs(), (ry - h).abs(), (rz - r).abs());
                if dx > dy && dx > dz {
                    rx = -ry - rz;
                } else if dy <= dz {
                    rz = -rx - ry;
                }
                let cx = rx * 1.5 * size;
                let cy = (rx * root * 0.5 + rz * root) * size;
                // A boundary cell can be centered one circumradius off canvas.
                sweep(
                    (cx - self.cx).hypot(cy - self.cy),
                    self.farthest + size,
                    feather,
                )
            }
            Vortex => {
                let angle = dy.atan2(dx) + (1. - p) * PI;
                let spiral = radial() + fract((angle + PI) / (2. * PI) * 3.) * 0.25;
                sweep(spiral, self.farthest + 0.25, 0.015_f32.max(feather * 1.5))
            }
            Pixel => {
                let size = (o.cell_size * 0.75).max(0.02);
                let noise = hash((x / size).floor(), (y / size).floor(), 0);
                let threshold = mix(radial() / self.farthest.max(0.001), noise, 0.35);
                sweep(threshold, 1., 0.02_f32.max(feather * 1.5))
            }
            Diamond => {
                let size = (o.cell_size * 1.15).max(0.0345);
                let cx = ((x / size).floor() + 0.5) * size;
                let cy = ((y / size).floor() + 0.5) * size;
                let metric = ((x - cx).abs() + (y - cy).abs()) / (size * 0.5);
                let delay = (cx - self.cx).hypot(cy - self.cy) / self.farthest.max(0.001) * 0.4;
                let f = 0.05_f32.max(feather * 2.5);
                let edge = delayed(delay) * (2. + 2. * f) - f;
                smooth(edge - f, edge + f, metric)
            }
            Golden => {
                let phase = o.angle * PI / 180. + p * 2. * PI;
                let theta = fract((dy.atan2(dx) - phase) / (2. * PI)) * 2. * PI;
                let spiral = radial() / self.farthest.max(0.001) * (-0.306349 * theta).exp();
                sweep(spiral, 1., 0.02_f32.max(feather * 1.6))
            }
            Melt => {
                let angle = o.angle * PI / 180.;
                let wave = (u * 14. + angle).sin() * 0.05
                    + (u * 32. - angle * 1.5).sin() * 0.025
                    + (u * 7. + 1.2).cos() * 0.04;
                let f = 0.02_f32.max(feather * 1.5);
                let edge = p * (1.23 + 2. * f) - 0.115 - f;
                smooth(edge - f, edge + f, v + wave)
            }
        }
    }
}

fn zoom(image: Image, u: f32, v: f32, scale: f32) -> [f32; 4] {
    let x = ((u - 0.5) / scale + 0.5) * image.width() as f32 - 0.5;
    let y = ((v - 0.5) / scale + 0.5) * image.height() as f32 - 0.5;
    let (ix, iy) = (x.floor() as i32, y.floor() as i32);
    let at = |x, y| channels(image.clamped(x, y)).map(f32::from);
    let a = at(ix, iy);
    let b = at(ix + 1, iy);
    let c = at(ix, iy + 1);
    let d = at(ix + 1, iy + 1);
    std::array::from_fn(|i| {
        mix(
            mix(a[i], b[i], fract(x)),
            mix(c[i], d[i], fract(x)),
            fract(y),
        )
    })
}

pub(in crate::effects) fn transition(source: Image, mut out: Target, options: &Transition) -> bool {
    if !out.accepts(source) {
        return false;
    }
    let (w, h) = (source.width() as f32, source.height() as f32);
    let coverage = Coverage::new(options, w / h);
    out.draw(|x, y| {
        let u = (x as f32 + 0.5) / w;
        let v = (y as f32 + 0.5) / h;
        let weight = clamp(coverage.at(u, v));
        let alpha = if options.invert { 1. - weight } else { weight };
        // Only the outgoing layer zooms. The incoming texture stays fixed.
        let pixel = if options.style == Zoom && !options.invert {
            zoom(source, u, v, 1. + 0.15 * options.progress)
        } else {
            channels(source.at(x, y)).map(f32::from)
        };
        rgba(pixel.map(|c| super::image::byte32(c * alpha)))
    });
    true
}
