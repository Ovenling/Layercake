use super::*;

impl Kernel<'_> {
    pub(super) fn material(&self, uv: Point, a: Color, b: Color) -> Color {
        let o = self.options;
        let p = o.progress;
        let ease = smooth(0.0, 1.0, p);
        let envelope = (PI * p).sin();
        let q = orient(uv, o.direction);
        let along_pixels = if o.direction >= 2 {
            self.from.height() as f32
        } else {
            self.from.width() as f32
        };
        let across_pixels = if o.direction >= 2 {
            self.from.width() as f32
        } else {
            self.from.height() as f32
        };
        let edge = 0.5 / along_pixels.min(across_pixels);
        if o.style == Style::Tear {
            let seam = 0.5
                + o.roughness
                    * (0.12 * (noise(pt(q.x * o.frequency, 1.0), o.seed) - 0.5)
                        + 0.035 * (noise(pt(q.x * o.frequency * 8.0, 3.0), o.seed) - 0.5));
            let opening = 0.75 * smooth(0.0, 1.0, 2.2 * ease - q.x);
            let side = if q.y < seam { -1.0 } else { 1.0 };
            let d = (q.y - seam).abs() - opening;
            let source = pt(
                q.x + 0.035 * o.intensity * opening * (PI * q.x).sin(),
                q.y - side * opening,
            );
            let torn = smooth(0.01, 0.06, opening) * envelope;
            let mut paper = sample(self.from, unorient(source, o.direction))
                .shade(1.0 - 0.18 * torn * (-d.abs() * 40.0).exp());
            let fibre =
                0.004 + 0.01 * o.roughness * hash((q.x * o.frequency * 80.0).floor(), 0.0, o.seed);
            let white = torn * (1.0 - smooth(fibre, fibre + 0.004, d.abs()));
            paper = Color::new(
                mix(paper.r, paper.a, white),
                mix(paper.g, paper.a, white),
                mix(paper.b, paper.a, white),
                paper.a,
            );
            let mask = coverage(d, edge) / coverage((q.y - seam).abs(), edge).max(0.00001);
            return lerp(b, paper, mask);
        }
        if o.style == Style::Curtain {
            let width = 0.5 * (1.0 - ease);
            let inward = q.x.min(1.0 - q.x);
            if width < 0.00001 {
                return b;
            }
            let mut source = pt(
                if q.x < 0.5 {
                    q.x / (2.0 * width)
                } else {
                    1.0 - (1.0 - q.x) / (2.0 * width)
                },
                q.y,
            );
            let phase = source.x * o.frequency * 2.0 * PI
                + hash((if q.x < 0.5 { 0 } else { 1 }) as f32, 7.0, o.seed) * 2.0 * PI;
            source.x += 0.025 * o.intensity * envelope * phase.sin();
            source.y +=
                0.035 * o.intensity * envelope * (0.5 + 0.5 * phase.cos()) * (PI * q.y).sin();
            let fabric = sample(self.from, unorient(source, o.direction))
                .shade(1.0 - 0.4 * envelope * (0.5 + 0.5 * phase.sin()));
            let pixel = 0.5 / along_pixels;
            let mask = coverage(width - inward, pixel) / coverage(0.5 - inward, pixel).max(0.00001)
                * (width / pixel).min(1.0);
            return lerp(
                b.shade(1.0 - 0.18 * envelope * (-(inward - width).abs() * 30.0).exp()),
                fabric,
                mask,
            );
        }
        if o.style == Style::Frost {
            let pos = pt(uv.x * self.aspect, uv.y);
            let grid = pos * (1.0 / o.cell_size);
            let base = pt(grid.x.floor(), grid.y.floor());
            let growth = 2.0 * p.min(1.0 - p);
            let pixel = 0.5 / (self.from.height() as f32 * o.cell_size);
            let mut mask: f32 = 0.0;
            let mut highlight: f32 = 0.0;
            for y in -1..=1 {
                for x in -1..=1 {
                    let c = base + pt(x as f32, y as f32);
                    let key = hash(c.x, c.y, o.seed);
                    let site = c + pt(0.3 + 0.4 * key, 0.3 + 0.4 * hash(c.x, c.y, o.seed + 1));
                    let delay = 0.3 * length(site * o.cell_size - self.center)
                        / (self.farthest + o.cell_size)
                        + 0.15 * key;
                    let grow = clamp((growth - delay) / (1.0 - delay));
                    let arm = 0.8 * grow;
                    let mut v = rotate(grid - site, key * 2.0 * PI);
                    let sector = PI / 3.0;
                    let angle = (v.y.atan2(v.x) / sector + 0.5).floor() * sector;
                    v = rotate(v, -angle);
                    v.y = v.y.abs();
                    let mut distance = segment_distance(v, pt(0.0, 0.0), pt(arm, 0.0));
                    for branch in 1..=4 {
                        let start = 0.16 * branch as f32;
                        if arm <= start {
                            continue;
                        }
                        let size = (arm - start) * 0.7;
                        distance = distance.min(segment_distance(
                            v,
                            pt(start, 0.0),
                            pt(start + size * 0.5, size * 0.8660254),
                        ));
                    }
                    let width = 0.006 + 0.012 * o.roughness + 0.55 * smooth(0.28, 1.0, grow);
                    mask = mask.max(coverage(width - distance, pixel) * smooth(0.0, 0.05, grow));
                    highlight = highlight.max((-distance * 8.0).exp() * grow);
                }
            }
            // The scene changes beneath a complete ice sheet, before it thaws.
            mask = mask.max(1.0 - smooth(0.04, 0.06, (p - 0.5).abs()));
            let base_color = lerp(a, b, smooth(0.47, 0.53, p));
            let grain = o.roughness * noise(pos * (o.frequency * 3.0), o.seed);
            let ice = Color::new(
                (0.65 + 0.16 * highlight + 0.1 * grain) * base_color.a,
                (0.8 + 0.1 * highlight + 0.07 * grain) * base_color.a,
                (0.9 + 0.07 * highlight + 0.03 * grain) * base_color.a,
                base_color.a,
            );
            return lerp(base_color, ice, mask);
        }
        if o.style == Style::Waterline {
            let phase = hash(2.0, 7.0, o.seed) * 2.0 * PI;
            let wave = o.intensity
                * envelope
                * (0.025 * (2.0 * PI * (q.y * o.frequency - p) + phase).sin()
                    + 0.012 * (2.0 * PI * (q.y * o.frequency * 0.43 + p * 0.7)).sin());
            let d = mix(-0.1, 1.1, ease) + wave - q.x;
            let bend = 0.025
                * o.intensity
                * envelope
                * (q.y * o.frequency * 2.0 * PI - p * 4.0).sin()
                * (-d.abs() * 25.0).exp();
            let dry = sample(self.from, unorient(pt(q.x - bend, q.y), o.direction));
            let mut wet = sample(
                self.to,
                unorient(
                    pt(
                        q.x + bend * 0.4,
                        q.y + 0.005 * o.intensity * envelope * (q.x * 16.0).sin(),
                    ),
                    o.direction,
                ),
            );
            let tint = 0.08 * o.intensity * envelope;
            wet = Color::new(
                mix(wet.r, wet.a * 0.25, tint),
                mix(wet.g, wet.a * 0.65, tint),
                mix(wet.b, wet.a * 0.8, tint),
                wet.a,
            );
            let result = lerp(dry, wet, coverage(d, 0.003 + 0.015 * o.edge_smoothness));
            let shine = 0.15 * o.intensity * envelope * (-d * d * 8000.0).exp();
            return Color::new(
                mix(result.r, result.a, shine),
                mix(result.g, result.a, shine),
                mix(result.b, result.a, shine),
                result.a,
            );
        }
        if o.style == Style::Crt {
            let height = smooth(0.0, 1.0, (1.0 - 2.0 * p).abs());
            let pixel = 0.5 / across_pixels;
            let line = o.center_y;
            let mut source = pt(q.x, (q.y - line) / height.max(0.00001) + line);
            source.x +=
                0.003 * o.intensity * envelope * (q.y * o.frequency * 10.0 + p * 2.0 * PI).sin();
            source.x = 0.5
                + (source.x - 0.5)
                    * (1.0 + 0.04 * o.intensity * envelope * (q.y - 0.5) * (q.y - 0.5));
            let mask =
                coverage(source.y.min(1.0 - source.y) * height, pixel) * (height / pixel).min(1.0);
            let background = lerp(a, b, ease).shade(0.0);
            let scan = 1.0
                - 0.15
                    * o.intensity
                    * envelope
                    * (0.5 + 0.5 * (q.y * o.frequency * 32.0 * PI).cos());
            let result = lerp(
                background,
                sample(
                    if p < 0.5 { self.from } else { self.to },
                    unorient(source, o.direction),
                )
                .shade(scan),
                mask,
            );
            let radius = 0.004 + 0.012 * envelope * o.glow;
            let z = (q.y - line) / radius;
            let light = clamp(o.glow * envelope * 0.95 * (-z * z).exp());
            return Color::new(
                mix(result.r, result.a * 0.85, light),
                mix(result.g, result.a, light),
                mix(result.b, result.a * 0.9, light),
                result.a,
            );
        }
        if o.style == Style::Shuffle {
            let travel = 4.0 * ease * (1.0 - ease);
            let card = |incoming: bool, mut under: Color| {
                let sign = if incoming { 1.0 } else { -1.0 };
                let scale = if incoming {
                    0.55 + 0.45 * ease
                } else {
                    1.0 - 0.45 * ease
                };
                let middle = pt(0.5 + sign * 0.55 * travel, 0.5 + sign * 0.035 * travel);
                let local = rotate(q - middle, -sign * 0.15 * o.intensity * travel);
                let yaw = sign * 0.6 * o.intensity * travel;
                let c = yaw.cos();
                let s = yaw.sin();
                let denominator = scale * c - o.perspective * s * local.x;
                if denominator <= 0.00001 {
                    return under;
                }
                let x = local.x / denominator;
                let source = pt(
                    x + 0.5,
                    local.y * (1.0 + o.perspective * s * x) / scale + 0.5,
                );
                let distance = source
                    .x
                    .min(source.y)
                    .min(1.0 - source.x)
                    .min(1.0 - source.y)
                    * scale;
                let mask = coverage(distance, edge);
                let face = sample(
                    if incoming { self.to } else { self.from },
                    unorient(source, o.direction),
                )
                .shade(0.75 + 0.25 * c);
                under = under.shade(1.0 - 0.18 * travel * (-distance.abs() * 40.0).exp());
                lerp(under, face, mask)
            };
            let background = lerp(a, b, ease).shade(1.0 - 0.65 * travel);
            return if p < 0.5 {
                card(false, card(true, background))
            } else {
                card(true, card(false, background))
            };
        }
        if o.style == Style::FilmStrip {
            let film = |point: Point| {
                let border = o.border_width * envelope;
                let gap = 0.08 * envelope;
                let pitch = 1.0 + gap;
                let mut along = point.x - ease * pitch;
                let incoming = along < 0.0;
                if incoming {
                    along += pitch;
                }
                let source = pt(along, (point.y - border) / (1.0 - 2.0 * border).max(0.1));
                let backdrop = lerp(a, b, ease);
                let picture = coverage(along, 0.5 / along_pixels)
                    * coverage(1.0 - along, 0.5 / along_pixels)
                    * coverage(point.y - border, 0.5 / across_pixels)
                    * coverage(1.0 - border - point.y, 0.5 / across_pixels);
                let result = lerp(
                    backdrop.shade(0.025),
                    sample(
                        if incoming { self.to } else { self.from },
                        unorient(source, o.direction),
                    ),
                    picture,
                );
                let perforation = (0.22 * border
                    - (point.y.min(1.0 - point.y) - border * 0.5).abs())
                .min((0.26 - (fract(along * o.frequency) - 0.5).abs()) / o.frequency);
                let holes = coverage(perforation, edge) * smooth(0.0, 0.005, border);
                lerp(result, backdrop.shade(0.65), holes)
            };
            let mut result = Color::default();
            let blur = 0.035 * o.intensity * envelope * envelope;
            for tap in -4..=4 {
                result = result + film(pt(q.x + blur * tap as f32 * 0.25, q.y)) * (1.0 / 9.0);
            }
            return result;
        }
        let grid = pt(o.columns as f32, o.rows as f32);
        let g = pt(uv.x * grid.x, uv.y * grid.y);
        let pixel = (0.35
            * envelope
            * (grid.x / self.from.width() as f32).max(grid.y / self.from.height() as f32))
        .max(0.00001);
        let mut paint = Color::default();
        let mut opacity = 0.0;
        let mut total = 0.0;
        let mut put = |c: Point, local: Point, mask: f32, shade: f32| {
            if mask <= 0.0 {
                return;
            }
            let piece = sample(
                self.to,
                pt((c.x + local.x) / grid.x, (c.y + local.y) / grid.y),
            )
            .shade(shade);
            paint = lerp(paint, piece, mask);
            opacity = mix(opacity, 1.0, mask);
            total += mask;
        };
        {
            let directions = [pt(1.0, 0.0), pt(-1.0, 0.0), pt(0.0, -1.0), pt(0.0, 1.0)];
            for group in 0..4 {
                let delay = o.stagger * group as f32 * 0.2;
                let t = smooth(0.0, 1.0, clamp((p - delay) / (1.0 - delay)));
                let direction = directions[group as usize];
                let travel = (if group < 2 { grid.x } else { grid.y }) + 0.5;
                let offset =
                    direction * (travel * (1.0 + 0.04 * o.intensity * envelope) * (1.0 - t));
                let base = g - offset;
                for y in -1..=1 {
                    for x in -1..=1 {
                        let c = pt(base.x.floor() + x as f32, base.y.floor() + y as f32);
                        if c.x < 0.0 || c.y < 0.0 || c.x >= grid.x || c.y >= grid.y {
                            continue;
                        }
                        let key = hash(c.x, c.y, o.seed);
                        // Lead each group with a boundary piece so assembly starts visibly.
                        let arrival = if c.x == 0.0 {
                            0
                        } else {
                            if c.x == grid.x - 1.0 {
                                1
                            } else {
                                if c.y == 0.0 {
                                    3
                                } else {
                                    if c.y == grid.y - 1.0 {
                                        2
                                    } else {
                                        (key * 4.0) as i32
                                    }
                                }
                            }
                        };
                        if arrival != group {
                            continue;
                        }
                        let turn = 0.22
                            * (1.0 - t)
                            * o.intensity
                            * (2.0 * hash(c.x, c.y, o.seed + 3) - 1.0);
                        let local = rotate(g - c - pt(0.5, 0.5) - offset, -turn) + pt(0.5, 0.5);
                        let distance = puzzle_distance(local, c, grid, o.seed, o.tab_size);
                        let mask = coverage(distance, pixel);
                        let rim =
                            1.0 - 0.35 * envelope * (1.0 - smooth(0.0, 0.025, distance.abs()));
                        put(c, local, mask, rim);
                    }
                }
            }
        }
        // Normalize complementary edge coverage, so assembled tabs do not leave
        // a hairline of the old scene between adjacent, antialiased pieces.
        if opacity > 0.0 {
            lerp(a, paint * (1.0 / opacity), total.min(1.0))
        } else {
            a
        }
    }
}
