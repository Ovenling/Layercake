use super::*;

impl Kernel<'_> {
    pub(super) fn graphic(&self, uv: Point, a: Color, b: Color) -> Color {
        let o = self.options;
        let p = o.progress;
        let ease = smooth(0.0, 1.0, p);
        let envelope = (PI * p).sin();
        let q = orient(uv, o.direction);
        let along = if o.direction >= 2 {
            self.from.height() as f32
        } else {
            self.from.width() as f32
        };
        let pixel = 0.5 / along;
        if o.style == Style::BurnAway {
            let grain = fbm(pt(q.x * o.frequency, q.y * o.frequency), o.seed);
            let d = mix(-0.16, 1.16, p) + 0.2 * o.roughness * (grain - 0.5) - q.x;
            let heat = (-d.abs() * 30.0).exp();
            let source = pt(
                q.x,
                q.y + 0.01
                    * o.intensity
                    * envelope
                    * heat
                    * (q.y * o.frequency * 20.0 + p * 12.0).sin(),
            );
            let charred = sample(self.from, unorient(source, o.direction))
                .shade(1.0 - 0.85 * envelope * heat);
            let base = lerp(charred, b, coverage(d, 0.002 + 0.012 * o.edge_smoothness));
            let fire = clamp(o.glow * envelope * (-d.abs() * 70.0).exp() * (0.5 + 0.5 * grain));
            return Color::new(
                mix(base.r, base.a, fire),
                mix(base.g, (0.25 + 0.4 * grain) * base.a, fire),
                mix(base.b, 0.03 * base.a, fire),
                base.a,
            );
        }
        if o.style == Style::Lightning {
            let y = q.y * o.frequency + p * 0.8;
            let cell = y.floor();
            let jag = mix(
                hash(cell, 0.0, o.seed),
                hash(cell + 1.0, 0.0, o.seed),
                fract(y),
            );
            let d = mix(-0.12, 1.12, p) + 0.08 * o.intensity * envelope * (2.0 * jag - 1.0) - q.x;
            let fork = (d - 0.1 * o.intensity * envelope * (PI * fract(q.y * 3.0)).sin()).abs();
            let light = clamp(
                o.glow
                    * envelope
                    * ((-d * d * 70000.0).exp()
                        + 0.35 * (-fork * fork * 70000.0).exp()
                        + 0.3 * (-d.abs() * 80.0).exp()),
            );
            let base = lerp(a, b, coverage(d, 0.001 + 0.01 * o.edge_smoothness));
            return Color::new(
                mix(base.r, 0.65 * base.a, light),
                mix(base.g, 0.85 * base.a, light),
                mix(base.b, base.a, light),
                base.a,
            );
        }
        if o.style == Style::Radar {
            let v = pt(uv.x * self.aspect, uv.y) - self.center;
            let radius = length(v) / self.farthest.max(0.001);
            let angle = if length(v) > 0.0 { v.y.atan2(v.x) } else { 0.0 };
            let mut phase = fract(angle / (2.0 * PI) + 0.5 - o.angle / 360.0);
            if !(0.00001..=0.99999).contains(&phase) {
                phase = 0.0;
            }
            let mask = self.reveal(phase, p);
            let distance = (phase - p).abs().min(1.0 - (phase - p).abs());
            let ring = fract(radius * o.frequency) - 0.5;
            let trail = (-fract(p - phase) * 12.0).exp();
            let source = self.center
                + v * (1.0
                    + 0.015
                        * o.intensity
                        * envelope
                        * (radius * o.frequency * 2.0 * PI - p * 4.0).sin());
            let base = lerp(
                a,
                sample(self.to, pt(source.x / self.aspect, source.y)),
                mask,
            );
            let light = clamp(
                o.glow
                    * envelope
                    * (0.6 * (-distance * 120.0).exp()
                        + 0.25 * (-ring * ring * 600.0).exp() * trail * mask),
            );
            return Color::new(
                mix(base.r, 0.18 * base.a, light),
                mix(base.g, base.a, light),
                mix(base.b, 0.45 * base.a, light),
                base.a,
            );
        }
        if o.style == Style::Shred {
            let strip = q.y * o.columns as f32;
            let cell = strip.floor();
            let delay = o.stagger * hash(cell, 0.0, o.seed);
            let t = clamp((p - delay) / (1.0 - delay));
            let travel = (1.0 + 0.3 * o.intensity) * t;
            let ragged =
                0.02 * o.roughness * envelope * (noise(pt(q.y * o.frequency, 2.0), o.seed) - 0.5);
            let source = pt(
                q.x - travel - ragged,
                q.y + 0.008 * o.intensity * envelope * (cell + p * 4.0).sin(),
            );
            let mask = clamp(coverage(source.x, pixel) / coverage(q.x, pixel).max(0.00001));
            let crease = (-fract(strip).min(1.0 - fract(strip)) * 80.0).exp();
            let paper = sample(self.from, unorient(source, o.direction))
                .shade(1.0 - 0.15 * o.intensity * envelope - 0.12 * envelope * crease);
            return lerp(b, paper, mask);
        }
        if o.style == Style::Chevron {
            let slope = 0.25 + 0.75 * o.intensity;
            let reach = 1.0 + slope * o.center_y.max(1.0 - o.center_y);
            let d = mix(-0.04, reach + 0.04, p) - q.x - slope * (q.y - o.center_y).abs();
            let base = lerp(a, b, coverage(d, 0.001 + 0.03 * o.edge_smoothness));
            let stripe = fract(d * o.frequency) - 0.5;
            let light = clamp(
                0.18 * o.glow
                    * envelope
                    * (-stripe * stripe * 300.0).exp()
                    * smooth(0.0, 0.1, d)
                    * (-d.max(0.0) * 4.0).exp(),
            );
            return Color::new(
                mix(base.r, base.a, light),
                mix(base.g, base.a, light),
                mix(base.b, base.a, light),
                base.a,
            );
        }
        if o.style == Style::Liquid {
            let pos = pt(uv.x * self.aspect * o.frequency, uv.y * o.frequency);
            let x = fbm(pos + pt(p * 2.0, -p), o.seed);
            let y = fbm(pos + pt(-p, p * 1.5), o.seed + 9);
            let curl = fbm(
                pos + pt(2.0 * o.roughness * x, 2.0 * o.roughness * y),
                o.seed + 4,
            );
            let offset = pt(
                (x - 0.5) * 0.32 * o.intensity * envelope * envelope / self.aspect,
                (y - 0.5) * 0.32 * o.intensity * envelope * envelope,
            );
            return lerp(
                sample(self.from, uv + offset),
                sample(self.to, uv - offset),
                smooth(0.2, 0.8, p + 0.25 * (curl - 0.5) * envelope),
            );
        }
        if o.style == Style::Halftone {
            let angle = o.angle * PI / 180.0;
            let edge = 0.5 / (self.from.height() as f32 * o.cell_size) + 0.04 * o.edge_smoothness;
            let pos = pt(uv.x * self.aspect, uv.y);
            let g = (self.center + rotate(pos - self.center, -angle)) * (1.0 / o.cell_size);
            let cell = pt(g.x.floor(), g.y.floor());
            let local = g - cell - pt(0.5, 0.5);
            let site =
                self.center + rotate((cell + pt(0.5, 0.5)) * o.cell_size - self.center, angle);
            let tone = sample(self.to, pt(site.x / self.aspect, site.y));
            let luma =
                clamp((0.2126 * tone.r + 0.7152 * tone.g + 0.0722 * tone.b) / tone.a.max(0.00001));
            let delay = o.stagger * clamp(0.5 + 0.5 * o.intensity * (luma - 0.5));
            let radius = 1.1 * clamp((p - delay) / (1.0 - delay));
            let mask = if edge > 0.25 {
                clamp(PI * radius * radius)
            } else {
                coverage(radius - length(local), edge) * (radius * radius / (edge * edge)).min(1.0)
            };
            let ink = lerp(
                tone.shade(1.0 - 0.12 * o.intensity * envelope),
                b,
                smooth(0.35, 0.95, p),
            );
            return lerp(a, ink, mask);
        }
        let v = pt(uv.x * self.aspect, uv.y) - self.center;
        let angle = (if length(v) > 0.0 { v.y.atan2(v.x) } else { 0.0 })
            - o.angle * PI / 180.0
            - 0.4 * o.intensity * ease;
        let lobes = (o.frequency + 0.5).floor().clamp(3.0, 12.0);
        let amplitude = 0.15 + 0.125 * o.intensity;
        let threshold = length(v) * (1.0 - amplitude)
            / (self.farthest.max(0.001) * (1.0 + amplitude * (lobes * angle).cos()));
        let base = lerp(a, b, self.reveal(threshold, p));
        let light = clamp(0.12 * o.glow * envelope * (-(threshold - p).abs() * 90.0).exp());
        Color::new(
            mix(base.r, base.a, light),
            mix(base.g, base.a, light),
            mix(base.b, base.a, light),
            base.a,
        )
    }

    pub(super) fn kinetic(&self, uv: Point, a: Color, b: Color) -> Color {
        let o = self.options;
        let p = o.progress;
        let ease = smooth(0.0, 1.0, p);
        let envelope = (PI * p).sin();
        let q = orient(uv, o.direction);
        let origin = pt(o.center_x, o.center_y);
        let along = if o.direction >= 2 {
            self.from.height() as f32
        } else {
            self.from.width() as f32
        };
        if o.style == Style::Pinwheel {
            let v = pt(uv.x * self.aspect, uv.y) - self.center;
            let angle = if length(v) > 0.0 { v.y.atan2(v.x) } else { 0.0 };
            let blades = (o.frequency + 0.5).floor().clamp(1.0, 24.0);
            let phase =
                fract((angle / (2.0 * PI) + o.angle / 360.0 + 0.2 * o.intensity * ease) * blades);
            let source = self.center + rotate(v, 0.12 * o.intensity * envelope);
            return lerp(
                a,
                sample(self.to, pt(source.x / self.aspect, source.y)),
                self.reveal(phase, p),
            );
        }
        if o.style == Style::Accordion {
            let width = 1.0 - ease;
            let edge = 0.5 / along;
            if width < 0.00001 || q.x > width + edge {
                return b;
            }
            let x = q.x / width;
            let fold = fract(x * o.columns as f32);
            let facet = if fold < 0.5 { -1.0 } else { 1.0 };
            let ridge = 1.0 - (2.0 * fold - 1.0).abs();
            let source = pt(
                x,
                (q.y - 0.5) * (1.0 + 0.3 * o.perspective * envelope * ridge) + 0.5,
            );
            let mut paper = sample(self.from, unorient(source, o.direction));
            paper =
                paper.shade(1.0 - o.intensity * envelope * (if facet > 0.0 { 0.25 } else { 0.06 }));
            let mask = coverage(width - q.x, edge) / coverage(1.0 - q.x, edge).max(0.00001);
            return lerp(b, paper, mask);
        }
        if o.style == Style::Raindrop {
            let pos = pt(uv.x * self.aspect, uv.y);
            let g = pos * (1.0 / o.cell_size);
            let base = pt(g.x.floor(), g.y.floor());
            let edge = 0.5 / (self.from.height() as f32 * o.cell_size);
            let mut best: f32 = 0.0;
            let mut weight = 0.0;
            let mut coverage_sum = 0.0;
            let mut offset = pt(0.0, 0.0);
            let mut rim = 0.0;
            for y in -1..=1 {
                for x in -1..=1 {
                    let cell = base + pt(x as f32, y as f32);
                    let key = hash(cell.x, cell.y, o.seed);
                    let delay = o.stagger * key;
                    let t = clamp((p - delay) / (1.0 - delay));
                    let radius = 1.25 * smooth(0.0, 1.0, t);
                    let site = cell
                        + pt(
                            0.3 + 0.4 * key,
                            0.3 + 0.4 * hash(cell.x, cell.y, o.seed + 1),
                        );
                    let v = g - site;
                    let d = radius - length(v);
                    let mask = coverage(d, edge) * (radius * radius / (edge * edge)).min(1.0);
                    let w = d.max(0.0) * mask;
                    best = best.max(mask);
                    weight += w;
                    coverage_sum += mask;
                    offset = offset + v * (-0.18 * o.intensity * envelope * o.cell_size * w);
                    rim += mask * 0.18 * envelope * (-d.abs() * 35.0).exp();
                }
            }
            offset = offset * (1.0 / weight.max(0.000001));
            rim /= coverage_sum.max(1.0);
            let mut wet = sample(self.to, pt(uv.x + offset.x / self.aspect, uv.y + offset.y));
            wet = Color::new(
                mix(wet.r, wet.a, rim),
                mix(wet.g, wet.a, rim),
                mix(wet.b, wet.a, rim),
                wet.a,
            );
            return lerp(a, wet, best);
        }
        if o.style == Style::Smoke {
            let flow = pt(q.x * o.frequency - p * 1.7, q.y * o.frequency + p * 0.8);
            let warp = fbm(flow, o.seed);
            let n = fbm(
                flow + pt(
                    (1.0 + 2.0 * o.roughness) * warp,
                    (1.0 + 2.0 * o.roughness) * warp,
                ),
                o.seed + 7,
            );
            let mut mask: f32 = coverage(
                (1.0 - (2.0 * p - 1.0).abs()) * 1.6 - 0.3 - n,
                0.12 + 0.08 * o.roughness,
            );
            mask = mask.max(1.0 - smooth(0.06, 0.10, (p - 0.5).abs()));
            let source = unorient(
                q + pt(
                    0.025 * (n - 0.5) * o.intensity * envelope,
                    0.04 * (warp - 0.5) * o.intensity * envelope,
                ),
                o.direction,
            );
            let base = lerp(
                sample(self.from, source),
                sample(self.to, source),
                smooth(0.44, 0.56, p),
            );
            let light = 0.25 + 0.5 * n;
            return lerp(
                base,
                Color::new(
                    light * base.a,
                    (light + 0.03) * base.a,
                    (light + 0.06) * base.a,
                    base.a,
                ),
                mask,
            );
        }
        if o.style == Style::CrossZoom {
            let mut result = Color::default();
            let blend = smooth(0.2, 0.8, p);
            let blur = 0.25 * o.intensity * envelope * envelope;
            for tap in 0..33 {
                let offset = blur * (tap as f32 / 32.0 - 0.5);
                let front = origin + (uv - origin) * (1.0 - 0.5 * o.intensity * ease + offset);
                let back =
                    origin + (uv - origin) * (1.0 - 0.5 * o.intensity * (1.0 - ease) + offset);
                result = result
                    + lerp(sample(self.from, front), sample(self.to, back), blend) * (1.0 / 33.0);
            }
            return result;
        }
        if o.style == Style::Scanline {
            let d = mix(-0.04, 1.04, ease) - q.x;
            let trail = (-d.abs() * 30.0).exp();
            let scan = 0.5 + 0.5 * (q.x * o.frequency * 32.0 * PI).cos();
            let mut source = q;
            source.y += 0.008 * o.intensity * envelope * trail * (q.x * o.frequency * 12.0).sin();
            let next = sample(self.to, unorient(source, o.direction))
                .shade(1.0 - 0.2 * o.intensity * envelope * trail * scan);
            let result = lerp(a, next, coverage(d, 0.001 + 0.012 * o.edge_smoothness));
            let light = clamp(o.glow * envelope * 0.85 * (-d * d * 15000.0).exp());
            return Color::new(
                mix(result.r, 0.45 * result.a, light),
                mix(result.g, 0.95 * result.a, light),
                mix(result.b, result.a, light),
                result.a,
            );
        }
        if o.style == Style::HexFlip {
            let radius = o.cell_size * 0.6;
            let step = 1.7320508 * radius;
            let edge = 0.5 / self.from.height() as f32;
            let pos = pt(uv.x * self.aspect, uv.y);
            let column = (pos.x / (1.5 * radius) + 0.5).floor() as i32;
            let mut paint = Color::default();
            let mut opacity = 0.0;
            let mut total = 0.0;
            for x in -1..=1 {
                for y in -1..=1 {
                    let cx = (column + x) as f32;
                    let parity = fract(cx * 0.5) * 2.0;
                    let cy = (pos.y / step - 0.5 * parity).floor() + y as f32;
                    let middle = pt(cx * 1.5 * radius, (cy + 0.5 * parity) * step);
                    let v = pos - middle;
                    let order = clamp(length(middle - self.center) / self.farthest.max(0.001));
                    let delay = o.stagger * (0.6 * order + 0.4 * hash(cx, cy, o.seed));
                    let t = smooth(0.0, 1.0, clamp((p - delay) / (1.0 - delay)));
                    let scale = (PI * t).cos().abs();
                    if scale < 0.00001 {
                        continue;
                    }
                    let local = pt(v.x / scale, v.y);
                    let distance = 0.8660254 * radius
                        - (0.8660254 * local.x.abs() + 0.5 * local.y.abs()).max(local.y.abs());
                    let mask = coverage(distance * scale, edge) * (scale * radius / edge).min(1.0);
                    let source = middle + local;
                    let tile = sample(
                        if t < 0.5 { self.from } else { self.to },
                        pt(source.x / self.aspect, source.y),
                    )
                    .shade(1.0 - 0.3 * o.intensity * (1.0 - scale));
                    paint = lerp(paint, tile, mask);
                    opacity = mix(opacity, 1.0, mask);
                    total += mask;
                }
            }
            let background = lerp(a, b, ease).shade(1.0 - 0.6 * envelope);
            return if opacity > 0.0 {
                lerp(background, paint * (1.0 / opacity), total.min(1.0))
            } else {
                background
            };
        }
        if o.style == Style::Roller {
            let radius = o.curl_radius * envelope;
            let front = ease;
            let edge = 0.5 / along;
            if radius < 0.00001 {
                return if q.x >= front { a } else { b };
            }
            let u = clamp((q.x - front + radius) / radius);
            let arc = (2.0 * u - 1.0).clamp(-1.0, 1.0).acos();
            let source = pt(front + radius * arc / PI, q.y);
            let light = 1.0 - o.intensity * (0.12 + 0.28 * (1.0 - arc.sin()));
            let rolled = sample(self.from, unorient(source, o.direction)).shade(light);
            let roll = coverage(q.x - front + radius, edge) * coverage(front - q.x, edge);
            let result = lerp(
                b.shade(1.0 - 0.15 * envelope * (-(q.x - front + radius).abs() * 40.0).exp()),
                a,
                coverage(q.x - front, edge),
            );
            return lerp(result, rolled, roll);
        }
        b
    }
}
