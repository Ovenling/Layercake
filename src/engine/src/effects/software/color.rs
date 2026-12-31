use super::Options;
use crate::effects::{channels, rgba};

pub(super) struct Adjustment {
    brightness: f64,
    contrast: f64,
    saturation: f64,
    hue: f64,
}

fn word(c: f32) -> u32 {
    (c.clamp(0., 1.) * 65535. + 0.5) as u32
}
fn norm(c: f32) -> f32 {
    word(c) as f32 / 65535.
}
fn byte(c: f32) -> u8 {
    ((word(c) + 128) / 257) as u8
}

// Preserve the 16-bit color and hundredth-of-a-degree hue quantization
// used by the painting backend. Only chromatic pixels have a hue.
fn rotate(rgb: [f32; 3], degrees: f64) -> [f32; 3] {
    // Take differences before normalization. Rounding each component
    // first can move a midpoint across a lightness or hue boundary.
    let [r, g, b] = rgb.map(|v| word(v) as f32);
    let max = r.max(g).max(b);
    let min = r.min(g).min(b);
    let delta = max - min;
    if delta == 0. {
        return rgb.map(norm);
    }
    let sum = max + min;
    let s = norm(delta / sum.min(131070. - sum));
    let hue = if r == max {
        (g - b) / delta
    } else if g == max {
        2. + (b - r) / delta
    } else {
        4. + (r - g) / delta
    };
    let h = (hue.rem_euclid(6.) * 6000.).round() / 36000.;
    let shifted = (h as f64 + degrees / 360. + 1.) % 1.;
    if shifted < 0. {
        return rgb.map(norm);
    }
    let hue = (shifted as f32 * 36000.).round() / 36000.;
    let l = (sum * 0.5).round() / 65535.;
    let upper = if l < 0.5 { l * (1. + s) } else { l + s - l * s };
    let lower = 2. * l - upper;
    [hue + 1. / 3., hue, hue - 1. / 3.].map(|t| {
        let t = t.rem_euclid(1.);
        if t * 6. < 1. {
            lower + (upper - lower) * t * 6.
        } else if t * 2. < 1. {
            upper
        } else if t * 3. < 2. {
            lower + (upper - lower) * (2. / 3. - t) * 6.
        } else {
            lower
        }
    })
}
impl Adjustment {
    pub fn new(o: Options) -> Self {
        Self {
            brightness: o.number("brightness", 0.),
            contrast: o.number("contrast", 1.),
            saturation: o.number("saturation", 1.),
            hue: o.number("hue", 0.),
        }
    }
    pub fn apply(&self, value: u32) -> u32 {
        let [r, g, b, a] = channels(value);
        let c = [r, g, b]
            .map(|n| ((n as f32 / 255.) as f64 - 0.5) * self.contrast + 0.5 + self.brightness);
        let luma = c[0] * 0.2126 + c[1] * 0.7152 + c[2] * 0.0722;
        let mut rgb = c.map(|v| (luma + (v - luma) * self.saturation).clamp(0., 1.) as f32);
        if self.hue.abs() > 1e-12 {
            rgb = rotate(rgb, self.hue);
        }
        let [r, g, b] = rgb.map(byte);
        rgba([r, g, b, a])
    }
}
