//! Generated overlays are positioned in the visible bounds of the layer.
//! Film burn can also be anchored to the full canvas.
use super::{Bounds, Effect, Filter, Options, PI, Pixel, clamp, named, noise, smooth};

fn remainder(value: f64, period: f64) -> f64 {
    let reduced = value % (2. * period);
    reduced - (reduced / period).round_ties_even() * period
}

impl Filter<'_, '_, '_> {
    pub(super) fn generate(&mut self, kind: Effect) -> bool {
        let o = self.options;
        let film = kind == Effect::FilmBurn;
        let area = if film && o.flag("canvas") {
            Some(self.input.bounds())
        } else {
            self.input.alpha_bounds()
        };
        let Some(area) = area.filter(|_| o.number("amount", 1.) > 0.) else {
            if film {
                return false;
            }
            self.output.draw(|x, y| self.input.at(x, y));
            return true;
        };
        match kind {
            Effect::FilmBurn => self.film_burn(area),
            Effect::StarburstGlow => self.glow(area),
            _ => self.overlay(area, kind),
        }
        true
    }

    fn film_burn(&mut self, area: Bounds) {
        let o = self.options;
        let seed = o.int("seed", 1);
        let amount = o.unit("amount", 1.);
        let progress = o.unit("progress", 0.5);
        let time = o.number("time", 0.);
        let width = o.number("width", 34.).clamp(2., 200.);
        let distortion = o.number("distortion", 24.).clamp(0., 150.);
        let hot = named(o, "color", "#ff943e");
        let core = named(o, "core-color", "#fff3bc");
        let origin = o.text("origin", "left");
        let horizontal = matches!(origin, "left" | "right");
        let (length, across) = if horizontal {
            (area.width, area.height)
        } else {
            (area.height, area.width)
        };
        let base = progress * (length as f64 + 2. * width) - width;
        let jitter: Vec<_> = (0..across)
            .map(|i| {
                let x = i as f64 * 0.025 + time * 0.8;
                let y = seed as f64 * 0.013;
                let ix = x.floor() as i32;
                let iy = y.floor() as i32;
                let sx = smooth(0., 1., x - ix as f64);
                let sy = smooth(0., 1., y - iy as f64);
                let value = |row| {
                    let a = noise(ix, row, seed);
                    a + (noise(ix.wrapping_add(1), row, seed) - a) * sx
                };
                (value(iy) * (1. - sy) + value(iy + 1) * sy - 0.5) * 2. * distortion
            })
            .collect();
        self.pixels(area, false, |x, y, src| {
            let direction = match origin {
                "right" => (area.width - 1) as f64 - x,
                "bottom" => (area.height - 1) as f64 - y,
                "left" => x,
                _ => y,
            };
            let d = direction - (base + jitter[if horizontal { y } else { x } as usize]);
            let reveal = smooth(-width * 0.22, width * 0.22, d);
            let source = src.a * ((1. - amount) + amount * reveal);
            let glow = amount * (-d.abs() / (width * 0.38)).exp() * 0.82;
            let t = (-d.abs() / (width * 0.12)).exp();
            let weight = source * (1. - glow);
            let edge = glow * src.a;
            let a = weight + edge;
            if a <= 0. {
                return Pixel::default();
            }
            Pixel {
                rgb: std::array::from_fn(|i| {
                    let color = hot.rgb[i] * (1. - t) + core.rgb[i] * t;
                    (src.rgb[i] * weight + color * edge) / a
                }),
                a,
            }
        });
    }

    fn glow(&mut self, area: Bounds) {
        struct Ray {
            angle: f64,
            length: f64,
            width: f64,
            intensity: f64,
            color: Pixel,
        }
        let o = self.options;
        let seed = o.int("seed", 1);
        let count = o.int("rays", 32).clamp(2, 128);
        let rotation = remainder(o.number("rotation", 0.), 360.) * PI / 180.;
        let spacing = 2. * PI / count as f64;
        let size = area.width.min(area.height) as f64;
        let length = o.number("length", 0.48).clamp(0.01, 2.) * size;
        let length_variation = o.unit("length-variation", 0.55);
        let ray_width = o.number("ray-width", 2.).clamp(0.1, 20.) * PI / 180.;
        let width_variation = o.unit("width-variation", 0.4);
        let angle_jitter = o.number("angle-jitter", 0.15).clamp(0., 0.4);
        let intensity = o.number("intensity", 1.).clamp(0., 4.);
        let intensity_variation = o.unit("intensity-variation", 0.7);
        let end_fade = o.unit("end-fade", 0.35);
        let core_radius = o.number("core-radius", 0.055).clamp(0.001, 2.) * size;
        let core_intensity = o.number("core-intensity", 1.1).clamp(0., 4.);
        let halo_radius = o.number("halo-radius", 0.25).clamp(0.001, 2.) * size;
        let halo_intensity = o.number("halo-intensity", 0.32).clamp(0., 4.);
        let amount = o.unit("amount", 1.);
        let cx = o.number("center-x", 0.5) * area.width as f64;
        let cy = o.number("center-y", 0.5) * area.height as f64;
        let warm = named(o, "color", "#ffd263");
        let pale = named(o, "second-color", "#fff5c7");
        let core_color = named(o, "core-color", "#ffffff");
        let halo_color = named(o, "halo-color", "#b45d24");
        let blend = o.text("blend", "screen");
        let overrides = o.array("ray-settings");
        let rays: Vec<_> = (0..count)
            .map(|i| {
                let jitter = (noise(i, 0, seed) - 0.5) * 2. * angle_jitter * spacing;
                let mut ray = Ray {
                    angle: rotation + i as f64 * spacing + jitter,
                    length: length * (1. - length_variation * noise(i, 1, seed)),
                    width: ray_width * (1. - width_variation * noise(i, 2, seed)),
                    intensity: intensity * (1. - intensity_variation * noise(i, 3, seed)),
                    color: warm.mix(pale, noise(i, 4, seed)),
                };
                if let Some(fields) = overrides.get(i as usize).and_then(|v| v.object()) {
                    let custom = Options(fields);
                    ray.angle += custom.number("angle-offset", 0.) * PI / 180.;
                    if fields.contains_key("length") {
                        ray.length = custom.number("length", 0.48).clamp(0.01, 2.) * size;
                    }
                    if fields.contains_key("width") {
                        ray.width = custom.number("width", 2.).clamp(0.1, 20.) * PI / 180.;
                    }
                    if fields.contains_key("intensity") {
                        ray.intensity = custom.number("intensity", 1.).clamp(0., 4.);
                    }
                    if fields.contains_key("color") {
                        ray.color = named(custom, "color", "#ffd263");
                    }
                }
                ray
            })
            .collect();
        self.pixels(area, true, |x, y, c| {
            let (dx, dy) = (x + 0.5 - cx, y + 0.5 - cy);
            let radius = dx.hypot(dy);
            let angle = dy.atan2(dx);
            let nearest = ((angle - rotation) / spacing).round() as i32;
            let falloff = |d: f64| (-0.5 * d.powi(2)).exp();
            let core = core_intensity * falloff(radius / core_radius);
            let halo = halo_intensity * falloff(radius / halo_radius);
            let mut light: [f64; 3] = std::array::from_fn(|i| {
                core * core_color.rgb[i] * core_color.a + halo * halo_color.rgb[i] * halo_color.a
            });
            for offset in -1..=1 {
                let ray = &rays[(nearest + offset).rem_euclid(count) as usize];
                if radius >= ray.length {
                    continue;
                }
                let delta = remainder(angle - ray.angle, 2. * PI);
                let fade = 1. - smooth(ray.length * (1. - end_fade), ray.length, radius);
                let energy = ray.intensity * falloff(delta / ray.width) * fade * ray.color.a;
                for (level, channel) in light.iter_mut().zip(ray.color.rgb) {
                    *level += energy * channel;
                }
            }
            let rgb = light.map(|v| clamp(v * amount));
            let coverage = rgb[0].max(rgb[1]).max(rgb[2]);
            Pixel {
                rgb: std::array::from_fn(|i| match blend {
                    "add" => clamp(c.rgb[i] + rgb[i]),
                    "normal" => c.rgb[i] * (1. - coverage) + rgb[i],
                    _ => 1. - (1. - c.rgb[i]) * (1. - rgb[i]),
                }),
                ..c
            }
        });
    }

    fn overlay(&mut self, area: Bounds, kind: Effect) {
        use Effect::*;
        let o = self.options;
        let (w, h) = (area.width as f64, area.height as f64);
        let amount = o.unit("amount", if kind == StarburstStripes { 1. } else { 0.7 });
        let scale = o.number("scale", 24.).max(1.);
        let (default, secondary) = match kind {
            StarburstStripes => ("#000000", "#ffffff"),
            LightLeak => ("#ff914d", "#ffdf8d"),
            _ => ("#ffffff", "#ffffff"),
        };
        let ink = named(o, "color", default);
        let other = named(o, "second-color", secondary);
        let background = named(o, "background", "#10172c");
        let width = o.number("width", 1.).max(1.);
        let cx = o.number("center-x", if kind == LightLeak { 0.2 } else { 0.5 });
        let cy = o.number("center-y", if kind == LightLeak { 0.3 } else { 0.5 });
        let falloff = o.number("falloff", 5.);
        let rays = o
            .int("rays", if kind == StarburstStripes { 36 } else { 12 })
            .clamp(2, 128) as f64;
        let rotation = remainder(o.number("rotation", 0.), 360.) * PI / 180.;
        let glow = o.unit("glow", 0.);
        let glow_color = named(o, "glow-color", "#ffffff");
        let glow_radius = o.number("glow-radius", 0.15).clamp(0.001, 2.);
        let seed = o.int("seed", 1);
        self.pixels(area, true, |x, y, c| {
            let (nx, ny) = ((x + 0.5) / w, (y + 0.5) / h);
            let (paint, coverage) = match kind {
                LiquidContours => {
                    let field = (nx * scale + (ny * scale * 0.6).sin() * 2.).sin()
                        + (ny * scale * 0.8).cos();
                    (background.mix(ink, smooth(-0.15, 0.15, field)), 1.)
                }
                Gridlines => {
                    let gap = scale.max(2.);
                    let d = |v: f64| (v % gap).min(gap - v % gap);
                    (ink, 1. - smooth(0., width, d(x).min(d(y))))
                }
                LightLeak => (
                    ink.mix(other, ny),
                    (-((nx - cx) * 1.5).hypot(ny - cy) * falloff).exp(),
                ),
                Starburst => {
                    let dx = (nx - cx) * w / w.min(h);
                    let dy = (ny - cy) * h / w.min(h);
                    let angle = dy.atan2(dx) - rotation;
                    let attenuation = (1. - dx.hypot(dy)).max(0.);
                    let beam = (angle * rays / 2.).cos().max(0.);
                    (
                        ink,
                        clamp(beam.powf(12.) * attenuation + glow * beam.powf(4.) * attenuation),
                    )
                }
                StarburstStripes => {
                    let mut samples = 0;
                    for sy in [0.25, 0.75] {
                        for sx in [0.25, 0.75] {
                            let angle = (y + sy - cy * h).atan2(x + sx - cx * w) - rotation;
                            if (angle * rays / PI).floor() as i32 % 2 == 0 {
                                samples += 1;
                            }
                        }
                    }
                    let mut stripe = other.mix(ink, samples as f64 / 4.);
                    if glow > 0. {
                        let r = (x + 0.5 - cx * w).hypot(y + 0.5 - cy * h);
                        let energy = glow
                            * glow_color.a
                            * (-0.5 * (r / (glow_radius * w.min(h))).powi(2)).exp();
                        stripe.rgb = std::array::from_fn(|i| {
                            1. - (1. - stripe.rgb[i]) * (1. - glow_color.rgb[i] * energy)
                        });
                    }
                    (stripe, stripe.a)
                }
                TvSignalOff => {
                    const BARS: [[f64; 3]; 7] = [
                        [1., 1., 1.],
                        [1., 1., 0.],
                        [0., 1., 1.],
                        [0., 1., 0.],
                        [1., 0., 1.],
                        [1., 0., 0.],
                        [0., 0., 1.],
                    ];
                    // Keep the legacy scanline phase, including its small drift.
                    #[expect(clippy::approx_constant, reason = "authored scanline phase")]
                    let scan = 0.9 + 0.1 * (y * 3.14159).sin();
                    let grain = (noise(x as i32, y as i32, seed) - 0.5) * 0.07;
                    let rgb = BARS[((nx * 7.) as usize).min(6)].map(|v| clamp(v * scan + grain));
                    (Pixel { rgb, a: 1. }, 1.)
                }
                _ => unreachable!("generated effects only"),
            };
            Pixel {
                a: coverage * amount,
                ..paint
            }
            .over(c)
        });
    }
}
