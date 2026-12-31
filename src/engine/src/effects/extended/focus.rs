use super::{Effect, Filter, Image, PI, Pixel, Target, channels, named, rgba, sample, smooth};

pub(in crate::effects) fn box_radius(kind: &str, value: f64) -> i32 {
    match super::effect(kind) {
        Some(
            Effect::RegionBlur | Effect::LinearProgressiveBlur | Effect::RadialProgressiveBlur,
        ) => (value.round() as i32).clamp(0, 128),
        _ => 0,
    }
}

// Each partial sum is at most 257 * 255. Divide and truncate after
// each pass, including at the clamped edges of a one-pixel image.
#[derive(Clone, Copy, Default)]
struct Sum([u32; 4]);
impl Sum {
    fn slide(&mut self, add: [u8; 4], remove: [u8; 4]) {
        for i in 0..4 {
            self.0[i] += add[i] as u32;
            self.0[i] -= remove[i] as u32;
        }
    }
    fn average(self, count: u32) -> [u8; 4] {
        self.0.map(|s| (s / count) as u8)
    }
}

// Vertical sliding sums advance one row at a time for cache locality.
// Work in the renderer's premultiplied format for both passes.
pub(in crate::effects) fn box_blur(src: Image, mut out: Target, radius: i32) -> bool {
    if !out.accepts(src) || !(1..=128).contains(&radius) {
        return false;
    }
    let w = src.width() as usize;
    let h = src.height() as usize;
    let r = radius as usize;
    let count = 2 * radius as u32 + 1;
    let mut sums = vec![Sum::default(); w];
    let mut horizontal = Vec::with_capacity(w * h);
    let mut pixels = vec![[0; 4]; w];
    for y in 0..h {
        for (p, c) in pixels.iter_mut().zip(src.row(y as i32)) {
            *p = channels(*c);
        }
        let mut sum = Sum::default();
        for i in -radius..=radius {
            sum.slide(pixels[i.clamp(0, w as i32 - 1) as usize], [0; 4]);
        }
        for x in 0..w {
            horizontal.push(sum.average(count));
            sum.slide(pixels[(x + r + 1).min(w - 1)], pixels[x.saturating_sub(r)]);
        }
    }
    for i in -radius..=radius {
        let row = i.clamp(0, h as i32 - 1) as usize * w;
        for (sum, p) in sums.iter_mut().zip(&horizontal[row..]) {
            sum.slide(*p, [0; 4]);
        }
    }
    for y in 0..h {
        let add = (y + r + 1).min(h - 1) * w;
        let remove = y.saturating_sub(r) * w;
        let dest = out.row(y as i32);
        for x in 0..w {
            dest[x] = rgba(sums[x].average(count));
            sums[x].slide(horizontal[add + x], horizontal[remove + x]);
        }
    }
    true
}

impl Filter<'_, '_, '_> {
    fn blend_blur(&mut self, weight: impl Fn(f64, f64) -> f64) {
        let blurred = self.blurred;
        self.map(|x, y, c| {
            c.mix(
                Pixel::read(blurred.at(x, y)),
                weight(x as f64 + 0.5, y as f64 + 0.5),
            )
        });
    }

    pub(super) fn focus(&mut self, kind: Effect) {
        let o = self.options;
        let image = self.input;
        let (w, h) = (image.width() as f64, image.height() as f64);
        let radius = (o.number("radius", 12.).round() as i32).clamp(0, 128);
        match kind {
            Effect::Outline => {
                let ink = named(o, "color", "#ffffff");
                let opacity = o.unit("opacity", 1.);
                let r = radius.clamp(1, 32);
                let step = (r / 4).max(1) as usize;
                let mut offsets = Vec::new();
                for dy in (-r..=r).step_by(step) {
                    for dx in (-r..=r).step_by(step) {
                        if dx * dx + dy * dy <= r * r {
                            offsets.push((dx, dy));
                        }
                    }
                }
                self.map(|x, y, c| {
                    let mut alpha = 0_u32;
                    for &(dx, dy) in &offsets {
                        alpha = alpha.max(image.clamped(x + dx, y + dy) >> 24);
                        if alpha == 255 {
                            break;
                        }
                    }
                    c.over(Pixel {
                        a: alpha as f64 / 255. * opacity,
                        ..ink
                    })
                });
            }
            Effect::LightTrail => {
                let angle = o.number("direction", o.number("angle", 180.)) * PI / 180.;
                let distance = o.number("distance", o.number("radius", 80.)).max(0.);
                let intensity = o.number("intensity", o.number("strength", 1.)).max(0.);
                let decay = o.unit("decay", 0.9);
                let threshold = o.unit("threshold", 0.);
                let samples = o.int("samples", 32).clamp(1, 64);
                let tint = named(o, "color", "#ffffff");
                let trail: Vec<_> = (1..=samples)
                    .map(|i| {
                        let offset = distance * i as f64 / samples as f64;
                        (
                            angle.cos() * offset,
                            angle.sin() * offset,
                            decay.powf(i as f64),
                        )
                    })
                    .collect();
                self.map(|x, y, c| {
                    let mut sum = 0.;
                    let mut rgb = [0.; 3];
                    for &(dx, dy, gain) in &trail {
                        let p = sample(
                            image,
                            (x as f64 - dx).round() as i32,
                            (y as f64 - dy).round() as i32,
                        );
                        let active =
                            smooth(threshold, (threshold + 0.15).min(1.), p.luma().max(p.a));
                        let weight = gain * p.a * active;
                        for (channel, source) in rgb.iter_mut().zip(p.rgb) {
                            *channel += source * weight;
                        }
                        sum += weight;
                    }
                    let mut trail = tint;
                    if sum > 0. {
                        for (channel, t) in trail.rgb.iter_mut().zip(rgb) {
                            *channel *= t / sum;
                        }
                    }
                    trail.a = (sum * intensity / samples as f64 * 4.).clamp(0., 1.);
                    c.over(trail)
                });
            }
            Effect::RegionBlur => {
                let left = o.number("x", 0.);
                let top = o.number("y", 0.);
                let right = left + o.number("width", w);
                let bottom = top + o.number("height", h);
                let feather = o.number("feather", 0.).max(0.);
                let r = o.number("roundness", 0.).max(0.);
                self.blend_blur(|x, y| {
                    let corner = (x - left).min(right - x).min(y - top).min(bottom - y);
                    if corner < 0. {
                        return 0.;
                    }
                    let mut t = smooth(0., feather.max(0.001), corner);
                    if r > 0. && corner < r {
                        let cx = x.max(left + r).min(right - r);
                        let cy = y.max(top + r).min(bottom - r);
                        t *= 1. - smooth(r, (r + 0.001).max(r + feather), (x - cx).hypot(y - cy));
                    }
                    t
                });
            }
            Effect::LinearProgressiveBlur => {
                let (s, c) = (o.number("angle", 0.) * PI / 180.).sin_cos();
                let (start, end) = (o.number("start", 0.), o.number("end", 1.));
                self.blend_blur(|x, y| {
                    smooth(start, end, 0.5 + (x / w - 0.5) * c + (y / h - 0.5) * s)
                });
            }
            Effect::RadialProgressiveBlur => {
                let (cx, cy) = (o.number("center-x", 0.5), o.number("center-y", 0.5));
                let (inner, outer) = (o.number("inner-radius", 0.), o.number("outer-radius", 0.5));
                self.blend_blur(|x, y| {
                    smooth(
                        inner,
                        outer,
                        ((x / w - cx) * w).hypot((y / h - cy) * h) / w.min(h),
                    )
                });
            }
            _ => unreachable!("focus effects only"),
        }
    }
}
