//! Frame-local software effects use straight alpha except for the two
//! blur passes, which average premultiplied samples to avoid color halos.
mod color;
pub(super) mod focus;
mod generated;
mod lut;
mod stylize;

use super::{
    Image, Options, Rgba, Target, channels,
    image::{Bounds, byte},
    rgba,
};
use std::f64::consts::PI;

#[derive(Clone, Copy, Default, Debug, PartialEq)]
struct Pixel {
    rgb: [f64; 3],
    a: f64,
}

fn clamp(x: f64) -> f64 {
    x.clamp(0., 1.)
}
fn smooth(lo: f64, hi: f64, v: f64) -> f64 {
    if hi <= lo {
        return f64::from(v >= hi);
    }
    let x = clamp((v - lo) / (hi - lo));
    x * x * (3. - 2. * x)
}
fn noise(x: i32, y: i32, seed: i32) -> f64 {
    let v =
        (x as u32).wrapping_mul(0x9e37_79b9) ^ (y as u32).wrapping_mul(0x85eb_ca6b) ^ seed as u32;
    super::scramble(v) as f64 / u32::MAX as f64
}

impl From<Rgba> for Pixel {
    fn from(c: Rgba) -> Self {
        Self {
            rgb: [c.r, c.g, c.b].map(f64::from),
            a: c.a as f64,
        }
    }
}
impl Pixel {
    fn read(value: u32) -> Self {
        let [r, g, b, a] = channels(value).map(|n| n as f64 / 255.);
        Self { rgb: [r, g, b], a }
    }
    fn pack(self) -> u32 {
        let [r, g, b] = self.rgb.map(|c| byte(c * 255.));
        rgba([r, g, b, byte(self.a * 255.)])
    }
    fn luma(self) -> f64 {
        self.rgb[0] * 0.2126 + self.rgb[1] * 0.7152 + self.rgb[2] * 0.0722
    }
    fn mix(self, other: Self, amount: f64) -> Self {
        let t = clamp(amount);
        let lerp = |a: f64, b: f64| a + (b - a) * t;
        Self {
            rgb: std::array::from_fn(|i| lerp(self.rgb[i], other.rgb[i])),
            a: lerp(self.a, other.a),
        }
    }
    fn over(self, below: Self) -> Self {
        let a = self.a + below.a * (1. - self.a);
        if a <= 0. {
            return Self::default();
        }
        Self {
            rgb: std::array::from_fn(|i| {
                (self.rgb[i] * self.a + below.rgb[i] * below.a * (1. - self.a)) / a
            }),
            a,
        }
    }
    fn map(self, f: impl Fn(f64) -> f64) -> Self {
        Self {
            rgb: self.rgb.map(f),
            ..self
        }
    }
}
fn named(o: Options, key: &str, default: &str) -> Pixel {
    o.named(key, default).into()
}
fn sample(source: Image, x: i32, y: i32) -> Pixel {
    Pixel::read(source.clamped(x, y))
}

struct Filter<'a, 'b, 'dst> {
    input: Image<'a>,
    blurred: Image<'a>,
    output: &'b mut Target<'dst>,
    options: Options<'a>,
}
impl Filter<'_, '_, '_> {
    fn map(&mut self, mut f: impl FnMut(i32, i32, Pixel) -> Pixel) {
        self.output
            .draw(|x, y| f(x, y, Pixel::read(self.input.at(x, y))).pack());
    }

    fn pixels(
        &mut self,
        area: Bounds,
        limit_alpha: bool,
        mut f: impl FnMut(f64, f64, Pixel) -> Pixel,
    ) {
        self.output.draw(|x, y| {
            let (dx, dy) = (x - area.x, y - area.y);
            if dx < 0 || dy < 0 || dx >= area.width || dy >= area.height {
                return 0;
            }
            let src = Pixel::read(self.input.at(x, y));
            if src.a <= 0. && limit_alpha {
                return 0;
            }
            let mut effect = f(dx as f64, dy as f64, src);
            if limit_alpha {
                effect.a = effect.a.min(src.a);
                if byte(effect.a * 255.) == 0 {
                    return 0;
                }
            }
            effect.pack()
        });
    }

    fn apply(&mut self, kind: Effect) -> bool {
        use Effect::*;
        match kind {
            ColorKey | Duotone | Exposure | Levels | Lut | ShadowsHighlights | Tint
            | WhiteBalance | Vibrance | ThermalVision => self.color(kind),
            RegionBlur | LinearProgressiveBlur | RadialProgressiveBlur | Outline | LightTrail => {
                self.focus(kind)
            }
            Halftone
            | Paper
            | RoughenEdges
            | PixelDissolve
            | Speckle
            | Shine
            | Shrinkwrap
            | LinearProgressivePixelate
            | RadialProgressivePixelate => self.stylize(kind),
            LiquidContours | Gridlines | LightLeak | Starburst | StarburstStripes
            | StarburstGlow | TvSignalOff | FilmBurn => return self.generate(kind),
        }
        true
    }
}

#[derive(Clone, Copy, PartialEq, Eq)]
enum Effect {
    ColorKey,
    Duotone,
    Exposure,
    Levels,
    Lut,
    ShadowsHighlights,
    Tint,
    WhiteBalance,
    Vibrance,
    ThermalVision,
    RegionBlur,
    LinearProgressiveBlur,
    RadialProgressiveBlur,
    Outline,
    LightTrail,
    Halftone,
    Paper,
    RoughenEdges,
    PixelDissolve,
    Speckle,
    Shine,
    Shrinkwrap,
    LinearProgressivePixelate,
    RadialProgressivePixelate,
    LiquidContours,
    Gridlines,
    LightLeak,
    Starburst,
    StarburstStripes,
    StarburstGlow,
    TvSignalOff,
    FilmBurn,
}

fn effect(name: &str) -> Option<Effect> {
    use Effect::*;
    Some(match name {
        "color-key" => ColorKey,
        "duotone" => Duotone,
        "exposure" => Exposure,
        "levels" => Levels,
        "lut" => Lut,
        "shadows-highlights" => ShadowsHighlights,
        "tint" => Tint,
        "white-balance" => WhiteBalance,
        "vibrance" => Vibrance,
        "thermal-vision" => ThermalVision,
        "region-blur" => RegionBlur,
        "linear-progressive-blur" => LinearProgressiveBlur,
        "radial-progressive-blur" => RadialProgressiveBlur,
        "outline" => Outline,
        "light-trail" => LightTrail,
        "halftone" => Halftone,
        "paper" => Paper,
        "roughen-edges" => RoughenEdges,
        "pixel-dissolve" => PixelDissolve,
        "speckle" => Speckle,
        "shine" => Shine,
        "shrinkwrap" => Shrinkwrap,
        "linear-progressive-pixelate" => LinearProgressivePixelate,
        "radial-progressive-pixelate" => RadialProgressivePixelate,
        "liquid-contours" => LiquidContours,
        "gridlines" => Gridlines,
        "light-leak" => LightLeak,
        "starburst" => Starburst,
        "starburst-stripes" => StarburstStripes,
        "starburst-glow" => StarburstGlow,
        "tv-signal-off" => TvSignalOff,
        "film-burn" => FilmBurn,
        _ => return None,
    })
}

pub(in crate::effects) fn extended_apply(
    name: &str,
    options: Options,
    input: Image,
    blurred: Image,
    mut out: Target,
) -> bool {
    if !out.accepts(input) || !out.accepts(blurred) {
        return false;
    }
    let Some(kind) = effect(name) else {
        return false;
    };
    if options.flag("disabled") {
        return false;
    }
    Filter {
        input,
        blurred,
        output: &mut out,
        options,
    }
    .apply(kind)
}

pub(super) fn registered(name: &str) -> bool {
    effect(name).is_some()
}
