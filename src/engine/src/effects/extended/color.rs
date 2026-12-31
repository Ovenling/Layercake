use super::{Effect, Filter, Pixel, clamp, lut::Cube, named, smooth};
use crate::scene::value::Value;

impl Filter<'_, '_, '_> {
    pub(super) fn color(&mut self, kind: Effect) {
        use Effect::*;
        let o = self.options;
        let amount = o.number(
            "amount",
            if matches!(kind, Tint | Vibrance) {
                0.5
            } else {
                1.
            },
        );
        match kind {
            ColorKey => {
                let key = named(o, "key-color", "#00ff00");
                let similarity = o.unit("similarity", 0.18);
                let smoothness = o.number("smoothness", 0.08).max(0.0001);
                let spill = o.unit("spill-suppression", 0.25);
                self.map(|_, _, mut c| {
                    let [r, g, b] = std::array::from_fn(|i| c.rgb[i] - key.rgb[i]);
                    let distance = (r * r + g * g + b * b).sqrt() / 3_f64.sqrt();
                    c.a *= smooth(similarity, similarity + smoothness, distance);
                    if key.rgb[1] > key.rgb[0].max(key.rgb[2]) {
                        c.rgb[1] = c.rgb[1].min(c.rgb[0].max(c.rgb[2]) + spill * (1. - c.a));
                    }
                    c
                });
            }
            Duotone => {
                let low = named(o, "shadow-color", "#10284a");
                let high = named(o, "highlight-color", "#ffe7a0");
                self.map(|_, _, c| {
                    c.mix(
                        Pixel {
                            rgb: low.mix(high, c.luma()).rgb,
                            ..c
                        },
                        amount,
                    )
                });
            }
            Exposure => {
                let exposure = o.number("stops", 0.).exp2();
                self.map(|_, _, c| c.map(|v| v * exposure));
            }
            Levels => {
                let black = o.number("input-black", 0.);
                let range = (o.number("input-white", 1.) - black).max(0.0001);
                let bias = o.number("output-black", 0.);
                let scale = o.number("output-white", 1.) - bias;
                let power = 1. / o.number("gamma", 1.).max(0.01);
                self.map(|_, _, c| {
                    c.map(|v| bias + scale * clamp((v - black) / range).powf(power))
                });
            }
            Lut => {
                let table = match o.get("content") {
                    Some(Value::String(s)) => Cube::load(s),
                    _ => None,
                };
                if let Some(cube) = table {
                    self.map(|_, _, c| c.mix(cube.map(c), amount));
                } else {
                    self.output.draw(|x, y| self.input.at(x, y));
                }
            }
            ShadowsHighlights => {
                let shadows = o.number("shadows", 0.);
                let highlights = o.number("highlights", 0.);
                self.map(|_, _, c| {
                    let l = c.luma();
                    let shadow = shadows * (1. - l).powi(2);
                    let highlight = highlights * l * l;
                    c.map(|v| v + shadow * (1. - v) + highlight * v)
                });
            }
            Tint => {
                let tint = named(o, "color", "#ffb86b");
                self.map(|_, _, c| Pixel {
                    a: c.a,
                    ..c.mix(tint, amount)
                });
            }
            WhiteBalance => {
                let temp = o.number("temperature", 0.);
                let shift = o.number("tint", 0.);
                let gain = [
                    1. + temp * 0.25 - shift * 0.08,
                    1. + shift * 0.16,
                    1. - temp * 0.25 - shift * 0.08,
                ];
                self.map(|_, _, c| Pixel {
                    rgb: std::array::from_fn(|i| c.rgb[i] * gain[i]),
                    ..c
                });
            }
            Vibrance => {
                self.map(|_, _, c| {
                    let [r, g, b] = c.rgb;
                    let l = c.luma();
                    let saturation = r.max(g).max(b) - r.min(g).min(b);
                    let k = 1. + amount * (1. - saturation);
                    c.map(|v| l + (v - l) * k)
                });
            }
            ThermalVision => {
                self.map(|_, _, c| {
                    let cold = Pixel {
                        rgb: [0.04, 0.09, 0.32],
                        ..c
                    };
                    let mid = Pixel {
                        rgb: [0.9, 0.16, 0.06],
                        ..c
                    };
                    let hot = Pixel {
                        rgb: [1., 0.96, 0.45],
                        ..c
                    };
                    let l = c.luma();
                    c.mix(
                        if l < 0.5 {
                            cold.mix(mid, l * 2.)
                        } else {
                            mid.mix(hot, (l - 0.5) * 2.)
                        },
                        amount,
                    )
                });
            }
            _ => unreachable!("color filters only"),
        }
    }
}
