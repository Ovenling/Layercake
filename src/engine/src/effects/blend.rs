//! Layer composition. The shader and the scene planner define the mode
//! order. Composite directly on premultiplied channels.
use super::{
    Image, channels,
    image::{Surface, with_alpha},
    rgba,
};

#[derive(Clone, Copy, PartialEq, Eq)]
enum Mode {
    Normal,
    Multiply,
    Screen,
    Overlay,
    Darken,
    Lighten,
    Dodge,
    Burn,
    HardLight,
    SoftLight,
    Difference,
    Exclusion,
    Plus,
}
impl From<i32> for Mode {
    fn from(value: i32) -> Self {
        match value {
            1 => Self::Multiply,
            2 => Self::Screen,
            3 => Self::Overlay,
            4 => Self::Darken,
            5 => Self::Lighten,
            6 => Self::Dodge,
            7 => Self::Burn,
            8 => Self::HardLight,
            9 => Self::SoftLight,
            // Software subtract has historically drawn Difference.
            10 | 14 => Self::Difference,
            11 => Self::Exclusion,
            12 | 13 => Self::Plus,
            _ => Self::Normal,
        }
    }
}

// Fixed-point scaling by 255 or 65535. Preserve the native 32-bit
// correction term even for the double product used by Difference.
fn scale<const BITS: u32>(product: u64) -> u64 {
    (product + ((product as u32 >> BITS) as u64) + (1 << (BITS - 1))) >> BITS
}

// Use the normalized background for the cubic part of soft light, then
// return to premultiplied space for the overlap. Compute the polynomial
// before the division to avoid losing precision near the dark endpoint.
fn soft_light(d: u64, da: u64, s: u64, sa: u64, n: u64) -> u64 {
    if da == 0 {
        return 0;
    }
    let u = d * n / da;
    if 2 * s <= sa {
        return d * (sa * n - (sa - 2 * s) * (n - u)) / n;
    }
    let lifted = if d * 4 <= da {
        let cubic = 16 * u * u + 3 * n * n - 12 * n * u;
        cubic * u / (n * n)
    } else {
        (((u as f64 / n as f64).sqrt() * n as f64) as u64).saturating_sub(u)
    };
    d * sa + da * (2 * s - sa) * lifted / n
}

fn channel<const BITS: u32>(mode: Mode, d: u64, da: u64, s: u64, sa: u64) -> u64 {
    use Mode::*;
    let n = (1 << BITS) - 1;
    let inner = match mode {
        Normal => return s + scale::<BITS>(d * (n - sa)),
        Plus => return (s + d).min(n),
        Screen => return n - scale::<BITS>((n - s) * (n - d)),
        Difference => return s + d - scale::<BITS>(2 * (d * sa).min(s * da)),
        Exclusion => return s + d - ((s * d) >> (BITS - 1)),
        Multiply => s * d,
        Darken => (s * da).min(d * sa),
        Lighten => (s * da).max(d * sa),
        HardLight | Overlay => {
            let low = if mode == Overlay {
                2 * d < da
            } else {
                2 * s < sa
            };
            if low {
                2 * d * s
            } else {
                da * sa - 2 * (da - d) * (sa - s)
            }
        }
        Dodge => {
            if d == 0 {
                0
            } else if s >= sa || d * sa > da * (sa - s) {
                sa * da
            } else {
                d * sa * n / (n - s * n / sa)
            }
        }
        Burn => {
            if d == da {
                sa * da
            } else {
                ((sa * d + s * da).saturating_sub(sa * da) * sa)
                    .checked_div(s)
                    .unwrap_or(0)
            }
        }
        SoftLight => soft_light(d, da, s, sa, n),
    };
    let outside = s * (n - da) + d * (n - sa);
    if mode == SoftLight {
        (inner + outside) / n
    } else {
        scale::<BITS>(inner + outside)
    }
}

fn blend<const BITS: u32>(mode: Mode, back: [u64; 4], front: [u64; 4]) -> [u64; 4] {
    let n = (1 << BITS) - 1;
    let da = back[3];
    let sa = front[3];
    if sa == 0 {
        return back;
    }
    if da == 0 || (mode == Mode::Normal && sa == n) {
        return front;
    }
    let alpha = match mode {
        Mode::Normal => sa + scale::<BITS>(da * (n - sa)),
        Mode::Plus => (da + sa).min(n),
        _ => n - scale::<BITS>((n - sa) * (n - da)),
    };
    let color = |i: usize| channel::<BITS>(mode, back[i].min(da), da, front[i].min(sa), sa);
    [color(0), color(1), color(2), alpha]
}

pub(in crate::effects) fn blend_argb32(mode: i32, src: Image, mut dst: Surface) {
    if !dst.accepts(src) {
        return;
    }
    let mode = Mode::from(mode);
    dst.zip(src, |old, pixel| {
        if pixel >> 24 == 0 {
            return old;
        }
        let value = blend::<8>(
            mode,
            channels(old).map(u64::from),
            channels(pixel).map(u64::from),
        );
        rgba(value.map(|c| c as u8))
    });
}

#[derive(Clone, Copy, PartialEq)]
pub(super) enum Mask {
    Add,
    Subtract,
    Exclude,
    Intersect,
}

impl Mask {
    pub fn parse(mode: &str) -> Self {
        match mode {
            "add" => Self::Add,
            "subtract" => Self::Subtract,
            "exclude" => Self::Exclude,
            _ => Self::Intersect,
        }
    }
    fn combine(self, back: u32, front: u32) -> u32 {
        match self {
            Self::Add => back.max(front),
            Self::Subtract => back * (255 - front) / 255,
            Self::Exclude => back.abs_diff(front),
            Self::Intersect => back * front / 255,
        }
    }
}

pub(in crate::effects) fn combine_mask(mode: &str, mask: Image, mut dst: Surface) {
    if !dst.accepts(mask) {
        return;
    }
    let mode = Mask::parse(mode);
    dst.zip(mask, |old, pixel| {
        let alpha = mode.combine(old >> 24, pixel >> 24);
        0x00ffffff | (alpha << 24)
    });
}

pub(in crate::effects) fn apply_matte(
    mode: i32,
    mask: Image,
    mut dst: Surface,
    premultiplied: bool,
    mask_premultiplied: bool,
) {
    if !dst.accepts(mask) {
        return;
    }
    dst.zip(mask, |old, pixel| {
        let mut factor = pixel >> 24;
        if mode & 2 != 0 {
            // Match the integer luma and truncation points in blend.frag.
            let [r, g, b, _] = channels(pixel).map(|v| {
                let v = u32::from(v);
                if mask_premultiplied && factor > 0 {
                    ((v * 255 + factor / 2) / factor).min(255)
                } else {
                    v
                }
            });
            factor = ((11 * r + 16 * g + 5 * b) / 32) * factor / 255;
        }
        if mode & 1 != 0 {
            factor = 255 - factor;
        }
        let alpha = (old >> 24) * factor / 255;
        with_alpha(old, alpha as u8, premultiplied)
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn transparent_and_opaque_blends_match_at_8_and_16_bits() {
        for mode in 0..=14 {
            let m = Mode::from(mode);
            let mut seed = 12345u32;
            for _ in 0..4096 {
                let mut color = || {
                    seed = super::super::scramble(seed.wrapping_add(1));
                    let [r, g, b, _] = seed.to_be_bytes();
                    [r, g, b, 255].map(u64::from)
                };
                let (a, b) = (color(), color());
                let wide = |p: [u64; 4]| p.map(|v| v * 257);
                let v = blend::<8>(m, a, b);
                let reference = blend::<16>(m, wide(a), wide(b));
                for (x, y) in v.into_iter().zip(reference) {
                    assert!(
                        x.abs_diff((y + 128) / 257) <= 3,
                        "mode {mode}, {a:?} over {b:?} yielded {v:?} and {reference:?}"
                    );
                }
                assert_eq!(blend::<8>(m, a, [0; 4]), a);
            }
        }
    }

    #[test]
    fn premultiplied_coverage_preserves_opaque_inputs_and_never_leaks_color() {
        for old in 0..=255u8 {
            for channel in 0..=old {
                let pixel = rgba([channel, channel, channel, old]);
                assert_eq!(with_alpha(pixel, old, true), pixel);
                assert_eq!(with_alpha(pixel, 0, true), 0);
                let alpha = old / 3;
                let [r, g, b, a] = channels(with_alpha(pixel, alpha, true));
                assert_eq!(a, alpha);
                assert!(r <= a && g <= a && b <= a);
            }
        }
    }
}
