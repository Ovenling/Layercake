use super::{Effect, Filter, PI, clamp, named, noise, sample, smooth};

impl Filter<'_, '_, '_> {
    pub(super) fn stylize(&mut self, kind: Effect) {
        use Effect::*;
        let o = self.options;
        let image = self.input;
        let (w, h) = (image.width() as f64, image.height() as f64);
        let seed = o.int("seed", 1);
        let amount = o.unit(
            "amount",
            if matches!(kind, Shrinkwrap | RoughenEdges) {
                1.
            } else {
                0.5
            },
        );
        let size = (o.number("size", 12.).round() as i32).clamp(2, 128);
        let progress = o.unit("progress", 0.5);
        match kind {
            Halftone => {
                let ink = named(o, "color", "#111111");
                let center = |i: i32| ((i % size) as f64 + 0.5) / size as f64 - 0.5;
                self.map(|x, y, c| {
                    let radius = 0.5 * (1. - c.luma()).max(0.).sqrt();
                    let dot = 1. - smooth(radius - 0.04, radius + 0.04, center(x).hypot(center(y)));
                    c.mix(super::Pixel { a: c.a, ..ink }, dot * amount)
                });
            }
            Paper => self.map(|x, y, c| {
                let texture = (noise(x, y, seed) - 0.5) * 0.35
                    + (noise(x / 5, y, seed.wrapping_add(9)) - 0.5) * 0.25;
                c.map(|v| v + texture * amount * 0.35)
            }),
            Shrinkwrap => {
                let displacement = o.number("displacement", 5.).max(0.);
                let highlight = o.number("highlight-intensity", 0.75).max(0.);
                let frequency = 12. + o.unit("wrinkle-density", 0.42) * 105.;
                let tension = o.unit("edge-tension", 0.45);
                let phase = o.number("phase", 0.);
                self.map(|x, y, c| {
                    let nx = (x as f64 + 0.5) / w;
                    let ny = (y as f64 + 0.5) / h;
                    let fold = (nx * frequency
                        + (ny * frequency * 0.37 + phase).sin() * 2.
                        + seed as f64 * 0.17
                        + phase)
                        .sin()
                        * (ny * frequency * 0.83 - nx * 8. + phase).cos();
                    let sx = x.saturating_add((fold * displacement * amount).round() as i32);
                    let sy = y.saturating_add(
                        ((fold * 4. + phase).sin() * displacement * amount * 0.45).round() as i32,
                    );
                    let edge = [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]
                        .into_iter()
                        .map(|(i, j)| (c.a - sample(image, i, j).a).abs())
                        .fold(0., f64::max);
                    let gleam =
                        amount * (highlight * fold.max(0.).powf(8.) * 0.6 + tension * edge * 0.35);
                    sample(image, sx, sy).map(|v| v + gleam)
                });
            }
            RoughenEdges => {
                let reach = o
                    .number("border", o.number("radius", 3.))
                    .round()
                    .clamp(0., 64.);
                let scale = o.number("scale", 0.07).max(0.01);
                self.map(|x, y, mut c| {
                    let pattern = noise(
                        (x as f64 * scale).round() as i32,
                        (y as f64 * scale).round() as i32,
                        seed,
                    );
                    let offset = ((pattern - 0.5) * 2. * reach * amount).round() as i32;
                    if offset == 0 {
                        return c;
                    }
                    let d = offset.abs();
                    for (dx, dy) in [
                        (d, 0),
                        (-d, 0),
                        (0, d),
                        (0, -d),
                        (d, d),
                        (-d, d),
                        (d, -d),
                        (-d, -d),
                    ] {
                        let p = sample(image, x.saturating_add(dx), y.saturating_add(dy));
                        if offset < 0 {
                            c.a = c.a.min(p.a);
                        } else if p.a > c.a {
                            c = p;
                        }
                    }
                    c
                });
            }
            PixelDissolve | Speckle => {
                let (span, threshold) = if kind == Speckle {
                    (1, amount * 0.4)
                } else {
                    (size, progress)
                };
                self.map(|x, y, mut c| {
                    if noise(x / span, y / span, seed) < threshold {
                        c.a = 0.;
                    }
                    c
                });
            }
            Shine => {
                let width = o.number("width", 0.12).max(0.001);
                self.map(|x, y, c| {
                    let position = (x as f64 + 0.5) / w + (y as f64 + 0.5) / h * 0.35;
                    let beam = 1. - smooth(0., width, (position - progress * 1.35).abs());
                    c.map(|v| v + beam * amount)
                });
            }
            LinearProgressivePixelate | RadialProgressivePixelate => {
                let (sin, cos) = (o.number("angle", 0.) * PI / 180.).sin_cos();
                let (start, end) = (o.number("start", 0.), o.number("end", 1.));
                let (cx, cy) = (o.number("center-x", 0.5), o.number("center-y", 0.5));
                let (inner, outer) = (o.number("inner-radius", 0.), o.number("outer-radius", 0.5));
                let block = o.number("pixel-size", 24.);
                self.output.draw(|x, y| {
                    let nx = (x as f64 + 0.5) / w;
                    let ny = (y as f64 + 0.5) / h;
                    let weight = if kind == LinearProgressivePixelate {
                        smooth(start, end, 0.5 + (nx - 0.5) * cos + (ny - 0.5) * sin)
                    } else {
                        let dx = (nx - cx) * w / w.min(h);
                        let dy = (ny - cy) * h / w.min(h);
                        smooth(inner, outer, dx.hypot(dy))
                    };
                    let step = ((1. + clamp(weight) * block).round() as i32).max(1);
                    image.at(x / step * step, y / step * step)
                });
            }
            _ => unreachable!("stylization only"),
        }
    }
}
