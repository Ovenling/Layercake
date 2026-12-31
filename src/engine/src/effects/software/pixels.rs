use super::{Adjustment, Image, Options, Target};
use crate::effects::{
    Rgba, channels,
    image::{byte, byte32, with_alpha},
    rgba, scramble,
};
use std::f64::consts::TAU;

pub(super) enum Clip {
    Blinds {
        horizontal: bool,
        count: i32,
        progress: f64,
    },
    Gradient {
        direction: i32,
        progress: f64,
        softness: f64,
    },
    Diagonal {
        right: bool,
        bottom: bool,
        progress: f64,
    },
    Iris {
        radius: f64,
    },
    Radial {
        angle: f64,
    },
}

impl Clip {
    pub fn parse(kind: &str, o: Options, w: f64, h: f64) -> Self {
        let progress = o.unit("progress", 0.);
        match kind {
            "clip-blinds" => Self::Blinds {
                horizontal: o.text("axis", "") == "horizontal",
                count: o.int("count", 8).clamp(2, 32),
                progress,
            },
            "clip-gradient" => Self::Gradient {
                direction: o.direction("right").unwrap_or(0),
                progress,
                softness: o.number("softness", 0.18).clamp(0.001, 1.),
            },
            "clip-diagonal" => {
                let corner = o.text("corner", "top_left");
                Self::Diagonal {
                    right: corner.ends_with("right"),
                    bottom: corner.starts_with("bottom"),
                    progress,
                }
            }
            "clip-iris" => Self::Iris {
                radius: progress * w.hypot(h) * 0.5,
            },
            _ => Self::Radial {
                angle: progress * TAU,
            },
        }
    }

    fn coverage(&self, nx: f64, ny: f64, w: f64, h: f64) -> f64 {
        match *self {
            Self::Blinds {
                horizontal,
                count,
                progress,
            } => {
                let cell = if horizontal { ny } else { nx } * count as f64;
                f64::from(cell.fract() < progress)
            }
            Self::Gradient {
                direction,
                progress,
                softness,
            } => {
                let position = match direction {
                    1 => 1. - nx,
                    2 => 1. - ny,
                    3 => ny,
                    _ => nx,
                };
                ((progress * (1. + softness) - position) / softness).clamp(0., 1.)
            }
            Self::Diagonal {
                right,
                bottom,
                progress,
            } => {
                let px = if right { 1. - nx } else { nx };
                let py = if bottom { 1. - ny } else { ny };
                f64::from(px + py <= 2. * progress)
            }
            Self::Iris { radius } => f64::from(((nx - 0.5) * w).hypot((ny - 0.5) * h) <= radius),
            Self::Radial { angle } => {
                let a = (nx - 0.5).atan2(0.5 - ny);
                f64::from((if a < 0. { a + TAU } else { a }) <= angle)
            }
        }
    }
}

pub(super) enum Kernel {
    Adjust(Adjustment),
    Grain {
        strength: f64,
        seed: u32,
    },
    Displace {
        x: f64,
        y: f64,
        frequency: f64,
        phase: f64,
    },
    Motion {
        x: f64,
        y: f64,
        samples: i32,
    },
    FrameBlend(u32),
    Pixelate(i32),
    Clip(Clip),
    PathMask,
    Tint(Rgba),
}

impl Kernel {
    pub fn run(&self, image: Image, other: Image, out: &mut Target, premultiplied: bool) -> bool {
        let (w, h) = (image.width() as f64, image.height() as f64);
        match *self {
            Self::Adjust(ref c) => out.draw(|x, y| c.apply(image.at(x, y))),
            Self::Tint(color) => {
                let [r, g, b] = [color.r, color.g, color.b].map(|v| byte32(v * 255.));
                out.draw(|x, y| rgba([r, g, b, byte32((image.at(x, y) >> 24) as f32 * color.a)]));
            }
            Self::Grain { strength, seed } => {
                out.draw(|x, y| {
                    let pixel = image.at(x, y);
                    if pixel >> 24 == 0 {
                        return pixel;
                    }
                    let bits = (x as u32).wrapping_mul(0x9e37_79b1)
                        ^ (y as u32).wrapping_mul(0x85eb_ca77)
                        ^ seed.wrapping_mul(0xc2b2_ae3d);
                    let delta = (scramble(bits) as f64 / u32::MAX as f64 - 0.5) * strength;
                    let mut c = channels(pixel);
                    for v in &mut c[..3] {
                        *v = byte(*v as f64 + delta);
                    }
                    rgba(c)
                });
            }
            Self::Displace {
                x,
                y,
                frequency,
                phase,
            } => {
                let dx: Vec<_> = (0..image.height())
                    .map(|j| (j as f64 * frequency + phase).sin() * x)
                    .collect();
                let dy: Vec<_> = (0..image.width())
                    .map(|i| (i as f64 * frequency + phase).cos() * y)
                    .collect();
                out.draw(|i, j| {
                    image.clamped(
                        (i as f64 + dx[j as usize]).round() as i32,
                        (j as f64 + dy[i as usize]).round() as i32,
                    )
                });
            }
            Self::Pixelate(block) => {
                // A solid raster fill quantizes its color after applying
                // opacity. Later effects can observe this even when the
                // standalone block looks identical on the canvas.
                out.draw(|x, y| {
                    let pixel = image.at(x / block * block, y / block * block);
                    if premultiplied {
                        return pixel;
                    }
                    let [r, g, b, a] = channels(pixel);
                    let mul = |v: u8| ((v as u32 * a as u32 + 127) / 255) as u8;
                    rgba([mul(r), mul(g), mul(b), a])
                })
            }
            Self::Motion { x, y, samples } => {
                // Keep transparent samples in the denominator. Do not blend
                // successive translucent taps into an eight-bit accumulator.
                let offset = |i| {
                    let t = i as f64 / (samples - 1) as f64 - 0.5;
                    (x * t, y * t)
                };
                out.draw(|i, j| {
                    let mut sum = [0.; 4];
                    for s in 0..samples {
                        let (dx, dy) = offset(s);
                        let (sx, sy) = (i as f64 - dx, j as f64 - dy);
                        if image.inside(sx, sy) {
                            image.accumulate(sx, sy, &mut sum);
                        }
                    }
                    rgba(sum.map(|c| byte(c / samples as f64)))
                });
            }
            Self::FrameBlend(weight) => {
                if !out.accepts(other) {
                    return false;
                }
                out.draw(|x, y| {
                    let a = channels(image.at(x, y)).map(u32::from);
                    let b = channels(other.at(x, y)).map(u32::from);
                    rgba(std::array::from_fn(|i| {
                        ((a[i] * (255 - weight) + b[i] * weight + 127) / 255) as u8
                    }))
                });
            }
            Self::Clip(ref clip) => {
                out.draw(|x, y| {
                    let c = image.at(x, y);
                    let factor = clip.coverage((x as f64 + 0.5) / w, (y as f64 + 0.5) / h, w, h);
                    with_alpha(c, byte((c >> 24) as f64 * factor), premultiplied)
                });
            }
            Self::PathMask => {
                if !out.accepts(other) {
                    return false;
                }
                out.draw(|x, y| {
                    let c = image.at(x, y);
                    with_alpha(
                        c,
                        ((c >> 24) * (other.at(x, y) >> 24) / 255) as u8,
                        premultiplied,
                    )
                });
            }
        }
        true
    }
}
