use super::*;

impl Kernel<'_> {
    pub(super) fn spatial(&self, uv: Point, a: Color, b: Color) -> Color {
        let o = self.options;
        let p = o.progress;
        let ease = smooth(0.0, 1.0, p);
        let envelope = (PI * p).sin();
        let grid = pt(o.columns as f32, o.rows as f32);
        let g = pt(uv.x * grid.x, uv.y * grid.y);
        let pixel = (grid.x / self.from.width() as f32).max(grid.y / self.from.height() as f32);
        if o.style == Style::Shatter {
            // Every cell is cut into two triangles. Their common radial expansion
            // has an analytic inverse, so only the nine nearby source cells can hit.
            let origin = pt(o.center_x * grid.x, o.center_y * grid.y);
            let expansion = 1.0 + 2.8 * o.intensity * ease * ease;
            let base = origin + (g - origin) * (1.0 / expansion);
            let mut result = b;
            let mut depth = -1.0;
            for y in -1..=1 {
                for x in -1..=1 {
                    for half in 0..2 {
                        let c = pt(base.x.floor() + x as f32, base.y.floor() + y as f32);
                        if c.x < 0.0 || c.y < 0.0 || c.x >= grid.x || c.y >= grid.y {
                            continue;
                        }
                        let key = hash(c.x * 2.0 + half as f32, c.y, o.seed);
                        let delay = o.stagger * key;
                        let t = smooth(0.0, 1.0, clamp((p - delay) / (1.0 - delay)));
                        let scale = 1.0 - t;
                        if scale < 0.0001 {
                            continue;
                        }
                        let centroid = pt(
                            if half != 0 { 2.0 / 3.0 } else { 1.0 / 3.0 },
                            if half != 0 { 2.0 / 3.0 } else { 1.0 / 3.0 },
                        );
                        let pivot = origin + (c + centroid - origin) * expansion;
                        let jitter = pt(
                            0.15 * o.intensity * envelope * (2.0 * key - 1.0),
                            0.15 * o.intensity
                                * envelope
                                * (2.0 * hash(c.x, c.y, o.seed + 3) - 1.0),
                        );
                        let angle = (2.0 * key - 1.0) * PI * t * o.intensity;
                        let q = centroid + rotate(g - pivot - jitter, -angle) * (1.0 / scale);
                        let distance = if half != 0 {
                            (1.0 - q.x)
                                .min(1.0 - q.y)
                                .min((q.x + q.y - 1.0) * HALF_DIAGONAL)
                        } else {
                            q.x.min(q.y).min((1.0 - q.x - q.y) * HALF_DIAGONAL)
                        };
                        let edge = (pixel * 0.4 * envelope).max(0.00001);
                        let mask = coverage(distance * scale, edge)
                            * (scale * scale / (edge * edge)).min(1.0);
                        if mask > 0.0 && key > depth {
                            let fragment =
                                sample(self.from, pt((c.x + q.x) / grid.x, (c.y + q.y) / grid.y));
                            result = lerp(b, fragment.shade(0.55 + 0.45 * angle.cos().abs()), mask);
                            depth = key;
                        }
                    }
                }
            }
            return result;
        }
        let q = orient(uv, o.direction);
        let canonical_aspect = if o.direction >= 2 {
            1.0 / self.aspect
        } else {
            self.aspect
        };
        if o.style == Style::Sand {
            let density = o.frequency * 8.0;
            let point = pt(q.x * canonical_aspect * density, q.y * density);
            let drift = pt(
                0.9 * ease * ease * density * o.intensity,
                -0.12 * ease * ease * density * o.intensity,
            );
            let base = point - drift;
            let pixels = if o.direction >= 2 {
                self.from.width() as f32
            } else {
                self.from.height() as f32
            };
            let mut result = b;
            let mut depth = -1.0;
            for y in -1..=1 {
                for x in -1..=1 {
                    let c = pt(base.x.floor() + x as f32, base.y.floor() + y as f32);
                    if c.x < 0.0 || c.y < 0.0 || c.x >= canonical_aspect * density || c.y >= density
                    {
                        continue;
                    }
                    let key = hash(c.x, c.y, o.seed);
                    let delay = o.stagger * key;
                    let t = smooth(0.0, 1.0, clamp((p - delay) / (1.0 - delay)));
                    let scale = 1.0 - t;
                    if scale < 0.0001 {
                        continue;
                    }
                    let jitter = pt(
                        0.6 * o.intensity * ease * (1.0 - ease) * (2.0 * key - 1.0),
                        0.6 * o.intensity
                            * ease
                            * (1.0 - ease)
                            * (2.0 * hash(c.x, c.y, o.seed + 1) - 1.0),
                    );
                    let local = (point - c - pt(0.5, 0.5) - drift - jitter) * (1.0 / scale);
                    let shape = mix(local.x.abs().max(local.y.abs()), length(local), t);
                    let edge = (density / pixels * 0.35 * envelope).max(0.00001);
                    let mask = coverage((0.5 - shape) * scale, edge)
                        * (scale * scale / (edge * edge)).min(1.0);
                    if mask > 0.0 && key > depth {
                        let source = pt(
                            (c.x + 0.5 + local.x) / (canonical_aspect * density),
                            (c.y + 0.5 + local.y) / density,
                        );
                        result = lerp(b, sample(self.from, unorient(source, o.direction)), mask);
                        depth = key;
                    }
                }
            }
            return result;
        }
        if o.style == Style::Ribbons {
            let strip = (q.y * o.columns as f32).floor();
            let across = fract(q.y * o.columns as f32);
            let delay = o.stagger
                * (0.6 * strip / 1_i32.max(o.columns - 1) as f32 + 0.4 * hash(strip, 0.0, o.seed));
            let t = smooth(0.0, 1.0, clamp((p - delay) / (1.0 - delay)));
            let r = o.curl_radius;
            let front =
                mix(-r, 1.0 + r, t) + 0.07 * o.intensity * (PI * across).sin() * (PI * t).sin();
            let d = q.x - front;
            if d >= r {
                return a;
            }
            let background = b.shade(1.0 - 0.18 * (-d.abs() / r * 3.0).exp() * (PI * t).sin());
            if d <= 0.0 {
                return background;
            }
            let bend = clamp(d / r).acos();
            let mut ribbon = sample(
                self.from,
                unorient(pt(front + r + bend * r, q.y), o.direction),
            );
            let underside = 0.45 * bend.sin();
            ribbon = Color::new(
                mix(ribbon.r, ribbon.a, underside),
                mix(ribbon.g, ribbon.a, underside),
                mix(ribbon.b, ribbon.a, underside),
                ribbon.a,
            );
            ribbon = ribbon.shade(0.55 + 0.45 * d / r);
            let edge = 1.0
                / (if o.direction >= 2 {
                    self.from.height()
                } else {
                    self.from.width()
                }) as f32;
            return lerp(background, ribbon, smooth(0.0, edge, d));
        }
        if o.style == Style::Weave {
            let c = pt((q.x * grid.x).floor(), (q.y * grid.y).floor());
            let fibre = pt(fract(q.x * grid.x), fract(q.y * grid.y));
            let horizontal_reverse = c.y as i32 % 2 != 0;
            let vertical_reverse = c.x as i32 % 2 != 0;
            let dh = o.stagger * hash(c.y, 0.0, o.seed);
            let dv = o.stagger * hash(c.x, 1.0, o.seed);
            let ph = smooth(0.0, 1.0, clamp((p - dh) / (1.0 - dh)));
            let pv = smooth(0.0, 1.0, clamp((p - dv) / (1.0 - dv)));
            let h = if horizontal_reverse { 1.0 - q.x } else { q.x };
            let v = if vertical_reverse { 1.0 - q.y } else { q.y };
            let edge = 1.0 / self.from.width().min(self.from.height()) as f32;
            let half_width = 0.5 - 0.12 * envelope;
            let mh = coverage(ph - h, edge)
                * coverage(half_width - (fibre.y - 0.5).abs(), edge * grid.y)
                / coverage(0.5 - (fibre.y - 0.5).abs(), edge * grid.y).max(0.00001);
            let mv = coverage(pv - v, edge)
                * coverage(half_width - (fibre.x - 0.5).abs(), edge * grid.x)
                / coverage(0.5 - (fibre.x - 0.5).abs(), edge * grid.x).max(0.00001);
            let hc = sample(
                self.to,
                unorient(
                    pt(
                        q.x + (if horizontal_reverse { -1 } else { 1 }) as f32 * (1.0 - ph),
                        q.y,
                    ),
                    o.direction,
                ),
            );
            let vc = sample(
                self.to,
                unorient(
                    pt(
                        q.x,
                        q.y + (if vertical_reverse { -1 } else { 1 }) as f32 * (1.0 - pv),
                    ),
                    o.direction,
                ),
            );
            let shadow = 1.0 - 0.22 * envelope;
            return if (c.x + c.y) as i32 % 2 != 0 {
                lerp(lerp(a, hc.shade(shadow), mh), vc, mv)
            } else {
                lerp(lerp(a, vc.shade(shadow), mv), hc, mh)
            };
        }
        if o.style == Style::Zipper {
            let opening = 0.65 * smooth(0.0, 1.1, 2.2 * ease - q.x);
            let side = if q.y < 0.5 { -1.0 } else { 1.0 };
            let teeth = (q.x * o.frequency * 8.0 * PI + side * PI * 0.5).sin();
            let edge = opening + 0.012 * envelope * teeth;
            let d = (q.y - 0.5).abs() - edge;
            let pixel = 1.0 / self.from.width().min(self.from.height()) as f32;
            let source = pt(
                q.x + 0.06 * o.intensity * envelope * (PI * q.x).sin(),
                q.y - side * opening,
            );
            let mut panel = sample(self.from, unorient(source, o.direction))
                .shade(1.0 - 0.2 * envelope * (-d.abs() * 35.0).exp());
            let tooth = 0.55 * envelope * (1.0 - smooth(0.002, 0.012, d.abs()));
            panel = Color::new(
                mix(panel.r, panel.a, tooth),
                mix(panel.g, panel.a, tooth),
                mix(panel.b, panel.a, tooth),
                panel.a,
            );
            return lerp(b, panel, coverage(d, pixel));
        }
        if o.style == Style::Brush {
            let mut mask: f32 = 0.0;
            let row = (q.y * o.rows as f32).floor();
            for i in -1..=1 {
                let stroke = row + i as f32;
                if stroke < 0.0 || stroke >= o.rows as f32 {
                    continue;
                }
                let along = if stroke as i32 % 2 != 0 {
                    1.0 - q.x
                } else {
                    q.x
                };
                let wobble =
                    0.06 * o.intensity * (along * 7.0 + hash(stroke, 0.0, o.seed) * 2.0 * PI).sin();
                let across = (q.y * o.rows as f32 - (stroke + 0.5 + wobble)).abs();
                let bristle = hash(
                    (q.y * o.rows as f32 * o.frequency * 8.0).floor(),
                    stroke,
                    o.seed,
                );
                let threshold =
                    0.75 * along + 0.15 * (across / 0.7) * (across / 0.7) + 0.1 * bristle;
                let delay = o.stagger * stroke / 1_i32.max(o.rows - 1) as f32;
                let local = clamp((p - delay) / (1.0 - delay));
                let stroke_mask = self.reveal(threshold, local) * (1.0 - smooth(0.62, 0.7, across));
                mask = mask.max(stroke_mask);
            }
            return lerp(a, b, mask);
        }
        if o.style == Style::Cube {
            // Ray/plane intersections with the front and right faces of a box.
            // The camera distance controls perspective; both endpoint faces exactly
            // fill the canvas. Empty corners show a dimmed interpolation underneath.
            let theta = ease * PI * 0.5;
            let c = theta.cos();
            let s = theta.sin();
            let camera = mix(8.0, 2.5, o.perspective);
            let ox = camera * s;
            let oz = -camera * c;
            let rx = 2.0 * q.x - 1.0;
            let ry = (2.0 * q.y - 1.0) / canonical_aspect;
            let dx = c * rx - s * (camera - 1.0);
            let dz = s * rx + c * (camera - 1.0);
            let mut result = lerp(a, b, ease).shade(1.0 - 0.35 * envelope);
            let mut nearest = 100000.0;
            if dz.abs() > 0.000001 {
                let t = (-1.0 - oz) / dz;
                let x = ox + t * dx;
                let y = t * ry;
                if t > 0.0 && x.abs() <= 1.0 && y.abs() * canonical_aspect <= 1.0 {
                    result = sample(
                        self.from,
                        unorient(
                            pt((x + 1.0) * 0.5, (y * canonical_aspect + 1.0) * 0.5),
                            o.direction,
                        ),
                    )
                    .shade(0.65 + 0.35 * c);
                    nearest = t;
                }
            }
            if dx.abs() > 0.000001 {
                let t = (1.0 - ox) / dx;
                let z = oz + t * dz;
                let y = t * ry;
                if t > 0.0 && t < nearest && z.abs() <= 1.0 && y.abs() * canonical_aspect <= 1.0 {
                    result = sample(
                        self.to,
                        unorient(
                            pt((z + 1.0) * 0.5, (y * canonical_aspect + 1.0) * 0.5),
                            o.direction,
                        ),
                    )
                    .shade(0.65 + 0.35 * s);
                }
            }
            return result;
        }
        b
    }
}
