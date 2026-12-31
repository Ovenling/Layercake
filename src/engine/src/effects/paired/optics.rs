use super::*;

impl Kernel<'_> {
    // Geometry is measured in screen heights so apertures rotate without shearing.
    fn framed_optical(&self, uv: Point, a: Color, b: Color) -> Color {
        let o = self.options;
        let p = o.progress;
        let pixel = 0.5 / self.from.height() as f32;
        let edge = pixel + 0.014 * o.edge_smoothness * o.edge_smoothness;
        let unit = self.aspect.min(1.0);
        let angle = o.angle * PI / 180.0;
        let delta = pt(uv.x * self.aspect - self.center.x, uv.y - self.center.y);
        let extent = pt(
            self.center.x.max(self.aspect - self.center.x),
            self.center.y.max(1.0 - self.center.y),
        );
        let time_to_cut = p.min(1.0 - p);
        if o.style == Style::BlinkCut {
            let local = rotate(delta, -angle);
            let c = angle.cos().abs();
            let s = angle.sin().abs();
            let wide = c * extent.x + s * extent.y;
            let high = s * extent.x + c * extent.y;
            let lateral = clamp(local.x.abs() / pixel.max(0.96 * wide));
            let curve = high * (0.24 + 0.23 * o.intensity);
            let open = 1.0 - smooth(0.0, 0.44, time_to_cut);
            let profile = (1.0 - lateral * lateral).max(0.0).sqrt();
            let gap = (high + curve + 2.0 * edge) * open - 2.0 * edge - curve * (1.0 - profile);
            // Blend capture alpha while the two lids fully cover their RGB.
            let scene = lerp(a, b, smooth(0.46, 0.54, p));
            return scene.shade(coverage(gap - local.y.abs(), edge));
        }
        let appear = smooth(0.015, 0.22, p);
        let local = rotate(delta, -angle);
        let side = local.y.max(0.8660254 * local.x.abs() - 0.5 * local.y);
        let ease = smooth(0.0, 1.0, p);
        let radius = mix(
            0.045 * unit,
            self.farthest + 2.0 * edge,
            smooth(0.12, 0.94, p),
        );
        let distance = radius - side;
        let active = appear * (1.0 - smooth(0.72, 0.99, p));
        let base = lerp(
            a.shade(1.0 - 0.58 * active),
            b,
            appear * coverage(distance, edge),
        );
        if o.border_width <= 0.0 || o.glow <= 0.0 {
            return base;
        }
        let width = pixel + 0.08 * o.border_width;
        let light = o.glow * active;
        let middle = distance + unit * (0.065 + 0.13 * o.intensity * ease);
        let outer = distance + unit * (0.18 + 0.30 * o.intensity * ease * ease);
        let cyan = Color::new(0.18 * base.a, 0.88 * base.a, base.a, base.a);
        let violet = Color::new(0.77 * base.a, 0.49 * base.a, base.a, base.a);
        let pale = Color::new(0.51 * base.a, 0.78 * base.a, base.a, base.a);
        let lit = lerp(
            lerp(base, cyan, clamp(light * luminous_rim(distance, width))),
            violet,
            clamp(0.8 * light * luminous_rim(middle, width)),
        );
        lerp(lit, pale, clamp(0.62 * light * luminous_rim(outer, width)))
    }

    // Use screen-height units for both the optical geometry and the source projection.
    fn motion_optical(&self, uv: Point, a: Color, b: Color) -> Color {
        let o = self.options;
        let headings = [0.0, PI, -0.5 * PI, 0.5 * PI];
        let p = o.progress;
        let pixel = 0.5 / self.from.height() as f32;
        let unit = self.aspect.min(1.0);
        let edge = pixel + 0.018 * unit * o.edge_smoothness * o.edge_smoothness;
        let slash = o.style == Style::SlashSplit;
        let angle = (o.angle - (if slash { 31.0 } else { 0.0 })) * PI / 180.0
            + headings[o.direction as usize];
        let delta = pt(uv.x * self.aspect - self.center.x, uv.y - self.center.y);
        let local = rotate(delta, -angle);
        let capture_uv = |mut q: Point| {
            q = self.center + rotate(q, angle);
            pt(q.x / self.aspect, q.y)
        };
        let extent = pt(
            self.center.x.max(self.aspect - self.center.x),
            self.center.y.max(1.0 - self.center.y),
        );
        let c = angle.cos().abs();
        let s = angle.sin().abs();
        let wide = c * extent.x + s * extent.y;
        let high = s * extent.x + c * extent.y;
        if !slash {
            let half_width = (0.155 + 0.065 * o.intensity) * unit;
            let wave = 2.0 * PI * (0.72 * local.y / unit - 0.62 * (p - 0.5));
            let amplitude = (0.085 + 0.07 * o.intensity) * unit;
            let detail = 0.045 * o.intensity * unit;
            let bend = amplitude * wave.sin() + detail * (1.8 * wave + 0.9).sin();
            let travel = wide + 1.28 * half_width + amplitude + detail + 2.0 * edge;
            let distance = local.x - mix(-travel, travel, p) - bend;
            let cover = coverage(half_width - distance.abs(), edge);
            let base = lerp(a, b, coverage(-distance, edge + 0.5 * half_width));
            let across = clamp(0.5 + 0.5 * distance / half_width);
            let silk =
                0.5 + 0.5 * (2.0 * PI * (2.7 * across + 0.14 * (wave + 3.0 * across).sin())).cos();
            let ribbon = base.tint(
                mix(0.32, 0.77, silk),
                mix(0.008, 0.045, silk),
                mix(0.23, 0.64, silk),
            );
            if o.border_width <= 0.0 || o.glow <= 0.0 {
                return lerp(base, ribbon, cover);
            }
            let width = 0.014 + 0.19 * o.border_width + 0.25 * pixel / half_width;
            let first = across - (0.21 + 0.047 * (wave + 0.4).sin());
            let middle = across - (0.49 + 0.065 * (0.83 * wave + 1.4).sin());
            let last = across - (0.78 + 0.058 * (1.12 * wave - 0.9).sin());
            let strands = luminous_rim(first, width)
                .max(luminous_rim(middle, width))
                .max(luminous_rim(last, width));
            let lit = lerp(
                ribbon,
                base.tint(1.0, 0.40, 0.81),
                clamp(1.09 * o.glow * strands),
            );
            let filament = distance - (1.13 + 0.05 * wave.sin()) * half_width;
            return lerp(
                lerp(base, lit, cover),
                base.tint(0.98, 0.29, 0.70),
                clamp(0.78 * o.glow * luminous_rim(filament, pixel + 0.042 * o.border_width)),
            );
        }
        let open = smooth(0.5, 0.98, p);
        let separation = open * (high + 3.0 * edge);
        let seam = local.y.abs() - separation;
        let mut base = a;
        if open > 0.0 {
            let tangent = open * (wide + 0.20 * unit) * (0.39 + 0.20 * o.intensity);
            let side = if local.y < 0.0 { -1.0 } else { 1.0 };
            let source = capture_uv(local - pt(tangent, separation) * side);
            let plate = coverage(seam + edge, edge) * self.capture_coverage(source, pixel);
            base = lerp(b, sample(self.from, source), plate);
        }
        if o.border_width <= 0.0 || o.glow <= 0.0 {
            return base;
        }
        // The blade runs along the seam first, then its two lit edges ride the plates.
        let tip = mix(
            -wide - 0.10 * unit,
            wide + 0.10 * unit,
            smooth(0.03, 0.5, p),
        );
        let strike =
            smooth(0.05, 0.43, p) * (1.0 - smooth(0.5, 0.74, p)) * coverage(tip - local.x, edge);
        let width = pixel + 0.13 * o.border_width;
        let rim = luminous_rim(seam, 2.0 * width);
        let core = 1.0 - smooth(0.28 * width, 1.15 * width, seam.abs());
        let lit = lerp(
            base,
            base.tint(0.97, 0.18, 0.61),
            clamp(0.56 * o.glow * strike * rim),
        );
        lerp(
            lit,
            base.tint(1.0, 0.90, 0.98),
            clamp(0.95 * o.glow * strike * core),
        )
    }

    // These two kernels match their counterparts in optical_transition.glsl.
    fn paper_bloom(&self, uv: Point, a: Color, b: Color) -> Color {
        let o = self.options;
        let unit = self.aspect.min(1.0);
        let pixel = 0.5 / self.from.height() as f32;
        let edge = pixel + 0.013 * unit * o.edge_smoothness * o.edge_smoothness;
        let fringe = o.border_width * 0.23 * unit;
        let amplitude = unit * o.roughness * (0.23 + 0.10 * o.intensity);
        let pos = pt(uv.x * self.aspect, uv.y);
        let grain_pos = pos * (o.frequency * 1.8);
        let tear = amplitude * (fbm(grain_pos, o.seed) - 0.5);
        let pad = 0.5 * amplitude + 4.5 * fringe + 2.0 * edge;
        let front = mix(-pad, self.farthest + pad, smooth(0.035, 0.965, o.progress));
        let distance = front - length(pos - self.center) + tear;
        let opening = coverage(distance, edge);
        let base = lerp(a, b, opening);
        if fringe <= 0.0 || (o.material_color.a * 255.0).round() as i32 == 0 {
            return base;
        }
        let fibers = noise(grain_pos * 6.0, o.seed + 27);
        let width = fringe * (0.55 + 1.05 * fibers);
        let paper = coverage(distance + width, edge) - opening;
        let shadow = coverage(distance + 2.8 * width, edge) - coverage(distance + width, edge);
        let alpha = o.material_color.a;
        let fiber = base.tint(o.material_color.r, o.material_color.g, o.material_color.b);
        lerp(
            base.shade(1.0 - 0.30 * shadow * alpha),
            fiber.shade(0.73 + 0.27 * fibers),
            paper * alpha,
        )
    }

    fn fluted_wipe(&self, uv: Point, a: Color, b: Color) -> Color {
        let o = self.options;
        let q = orient(uv, o.direction);
        let pixel = 0.5
            / (if o.direction >= 2 {
                self.from.height()
            } else {
                self.from.width()
            }) as f32;
        let half_width = 0.19 + 0.055 * o.intensity;
        let position = mix(-half_width - 0.16, 1.0 + half_width + 0.16, o.progress);
        let skew = 0.26 * (o.angle * PI / 180.0).sin() * (q.y - 0.5);
        let distance = q.x - position - skew;
        let glass = 1.0 - smooth(0.20 * half_width, half_width, distance.abs());
        let edge = pixel + 0.14 * half_width * o.edge_smoothness;
        let incoming = coverage(-distance, edge);
        if glass <= 0.0 {
            return lerp(a, b, incoming);
        }
        let wave = 2.0 * PI * fract(distance * o.columns as f32 + 0.13 * (2.0 * PI * q.y).sin());
        let bend = pt(0.042 * wave.sin(), 0.044 * wave.cos() * (PI * q.y).sin());
        let source = unorient(q + bend * (glass * o.intensity), o.direction);
        let image = lerp(sample(self.from, source), sample(self.to, source), incoming);
        let shade = 1.0 - 0.32 * glass * (0.5 - 0.5 * wave.cos());
        let gleam = 0.5 + 0.5 * (wave - 1.3).cos();
        let light = clamp(0.60 * glass * o.glow * gleam.powf(12.0));
        lerp(image.shade(shade), image.tint(0.72, 0.87, 1.0), light)
    }

    fn panel_cascade(&self, uv: Point, outgoing: Color) -> Color {
        let o = self.options;
        let mut q = orient(uv, o.direction);
        let coordinate = q.y * o.columns as f32;
        let pair = (coordinate * 0.5).floor();
        // Each pair has a narrow panel and a wide one. Keep the last panel
        // flush with the canvas when the requested count is odd.
        let panel = (o.columns - 1).min(
            (2.0 * pair) as i32
                + (if coordinate - 2.0 * pair >= 0.68 {
                    1
                } else {
                    0
                }),
        );
        let stagger = if o.columns > 1 { o.stagger } else { 0.0 };
        let delay = stagger * panel as f32 / 1_i32.max(o.columns - 1) as f32;
        let travel = smooth(delay, delay + 1.0 - stagger, o.progress);
        if travel <= 0.0 {
            return outgoing;
        }
        if travel >= 1.0 {
            return sample(self.to, uv);
        }
        if panel % 2 != 0 {
            q.x = 1.0 - q.x;
        }
        let pixel = 0.5
            / (if o.direction >= 2 {
                self.from.height()
            } else {
                self.from.width()
            }) as f32;
        let edge = pixel + 0.018 * o.edge_smoothness * o.edge_smoothness;
        let front = mix(-edge, 1.0 + edge, travel);
        let distance = front - q.x;
        let mask = coverage(distance, edge);
        if mask <= 0.0 {
            return outgoing;
        }
        let mut source = pt(q.x + (1.0 - front).max(0.0), q.y);
        if panel % 2 != 0 {
            source.x = 1.0 - source.x;
        }
        let incoming = sample(self.to, unorient(source, o.direction));
        let rim = 0.16 * o.glow * luminous_rim(distance, edge) * (PI * travel).sin();
        lerp(
            outgoing,
            lerp(incoming, incoming.tint(0.84, 0.93, 1.0), rim),
            mask,
        )
    }

    fn cross_push_band(&self, q: Point, direction_sign: f32, edge: f32) -> Color {
        let o = self.options;
        let p = o.progress;
        let along = if direction_sign > 0.0 { q.x } else { 1.0 - q.x };
        let outgoing = unorient(pt(q.x - direction_sign * p, q.y), o.direction);
        let incoming = unorient(pt(q.x + direction_sign * (1.0 - p), q.y), o.direction);
        lerp(
            sample(self.from, outgoing),
            sample(self.to, incoming),
            coverage(p - along, edge),
        )
    }

    fn cross_push(&self, uv: Point) -> Color {
        let o = self.options;
        let q = orient(uv, o.direction);
        let vertical = o.direction >= 2;
        let along = (if vertical {
            self.from.height()
        } else {
            self.from.width()
        }) as f32;
        let across = (if vertical {
            self.from.width()
        } else {
            self.from.height()
        }) as f32;
        let edge = 0.5 / along + 0.018 * o.edge_smoothness * o.edge_smoothness;
        // Only the pixel intersecting the split needs both moving bands.
        let lower = coverage(q.y - o.center_y, 0.5 / across);
        if lower <= 0.0 {
            return self.cross_push_band(q, 1.0, edge);
        }
        if lower >= 1.0 {
            return self.cross_push_band(q, -1.0, edge);
        }
        lerp(
            self.cross_push_band(q, 1.0, edge),
            self.cross_push_band(q, -1.0, edge),
            lower,
        )
    }

    fn step_wipe(&self, uv: Point, outgoing: Color, incoming: Color) -> Color {
        let o = self.options;
        let q = orient(uv, o.direction);
        let vertical = o.direction >= 2;
        let along = (if vertical {
            self.from.height()
        } else {
            self.from.width()
        }) as f32;
        let across = (if vertical {
            self.from.width()
        } else {
            self.from.height()
        }) as f32;
        let pixel = 0.5 / along;
        let edge = pixel + 0.018 * o.edge_smoothness * o.edge_smoothness;
        let rise = if o.rows > 1 { 0.30 * o.intensity } else { 0.0 };
        let last_row = (o.rows - 1) as f32;
        let rise_per_row = rise / last_row.max(1.0);
        let front = mix(-edge, 1.0 + rise + edge, o.progress) - q.x;
        // Blend only across the nearest riser so the treads stay flat.
        let boundary = (q.y * o.rows as f32 + 0.5).floor();
        let before = front - rise_per_row * (boundary - 1.0).clamp(0.0, last_row);
        let after = front - rise_per_row * boundary.clamp(0.0, last_row);
        let seam = q.y - boundary / o.rows as f32;
        let row_edge = (0.5 / across).min(0.5 / o.rows as f32);
        let lower = coverage(seam, row_edge);
        let first = coverage(before, edge);
        let second = coverage(after, edge);
        let base = lerp(outgoing, incoming, mix(first, second, lower));
        if o.glow <= 0.0 {
            return base;
        }
        let width = pixel + 0.004;
        let tread = mix(
            luminous_rim(before, width),
            luminous_rim(after, width),
            lower,
        );
        let riser = (first - second)
            * (1.0 - smooth(0.0, (3.0 * row_edge).min(0.5 / o.rows as f32), seam.abs()));
        let light = 0.16 * o.glow * (PI * o.progress).sin() * tread.max(riser);
        lerp(base, base.tint(0.93, 0.97, 1.0), light)
    }

    fn tail_light_wipe(&self, uv: Point, outgoing: Color, incoming: Color) -> Color {
        let o = self.options;
        let p = o.progress;
        let unit = self.aspect.min(1.0);
        let delta = rotate(
            pt(uv.x * self.aspect, uv.y) - self.center,
            -o.angle * PI / 180.0,
        );
        let spread = (0.105 + 0.07 * o.intensity) * unit;
        let lens = pt(
            (0.62 + 0.10 * o.intensity) * (delta.x.abs() - spread),
            1.64 * delta.y,
        );
        let metric = length(lens);
        let pixel = 0.5 / self.from.height() as f32;
        let edge = pixel + 0.029 * unit * o.edge_smoothness;
        let front = mix(-edge, 1.64 * (self.farthest + spread) + edge, p);
        let distance = front - metric;
        let base = lerp(outgoing, incoming, coverage(distance, edge));
        let wave = (PI * p).sin();
        let width = pixel + unit * 0.022;
        let rim = luminous_rim(distance, width);
        let filament = (1.0 - smooth(0.0, width * 2.4, delta.y.abs()))
            * (1.0 - smooth(0.12 * unit, 0.86 * unit, delta.x.abs()));
        let hot = 1.0 - smooth(0.0, width * 1.8, metric);
        let strength = o.glow * o.material_color.a * wave;
        let tint = base.tint(o.material_color.r, o.material_color.g, o.material_color.b);
        let lit = lerp(base, tint, clamp(strength * (0.72 * rim + 0.48 * filament)));
        lerp(
            lit,
            base.tint(1.0, 0.90, 0.96),
            clamp(strength * (0.24 * rim + 0.83 * hot)),
        )
    }

    fn tunnel_rush(&self, uv: Point) -> Color {
        let o = self.options;
        let p = o.progress;
        let pulse = (PI * p).sin();
        let origin = pt(o.center_x, o.center_y);
        let delta = uv - origin;
        let depth = delta.y.abs();
        let speed = o.intensity * pulse * pulse * smooth(0.025, 0.48, delta.x.abs().max(depth));
        let stretch = pt(0.42 * delta.x, 0.16 * delta.y);
        let outgoing = lerp(
            sample(self.from, uv - stretch * speed),
            sample(self.from, uv - stretch * (0.55 * speed)),
            0.32,
        );
        let incoming = lerp(
            sample(self.to, uv + stretch * (1.08 * speed)),
            sample(self.to, uv + stretch * (0.45 * speed)),
            0.28,
        );
        let feather = 0.065 + 0.115 * o.edge_smoothness;
        let base = lerp(outgoing, incoming, smooth(0.5 - feather, 0.5 + feather, p));
        let road = delta.x.abs() / (depth + 0.075);
        let rail = (2.0 * fract(0.92 * road) - 1.0).abs();
        let passing =
            0.5 + 0.5 * (2.0 * PI * (0.21 * o.frequency * depth - 2.5 * p + 0.18 * road)).cos();
        let lines = smooth(0.72, 0.98, rail) * smooth(0.065, 0.46, delta.x.abs());
        let light =
            clamp(o.glow * o.material_color.a * pulse * pulse * lines * (0.10 + 0.54 * passing));
        lerp(
            base,
            base.tint(o.material_color.r, o.material_color.g, o.material_color.b),
            light,
        )
    }

    fn magenta_flame(&self, uv: Point, outgoing: Color, incoming: Color) -> Color {
        let o = self.options;
        let p = o.progress;
        let q = orient(uv, o.direction);
        let phase = (o.seed % 1001) as f32 * 0.013;
        let frequency = 0.72 * o.frequency.sqrt() + 1.9;
        let curl = (frequency * q.y + phase + 0.55 * p).sin();
        let thread = frequency * (q.x - 0.32 * q.y)
            + phase
            + (0.40 + 0.38 * o.roughness) * curl
            + 0.35 * o.intensity * (2.0 * PI * q.y - 0.45 * p).sin();
        let lobe = 0.5 + 0.5 * thread.cos();
        let threshold = 0.32 * q.x + 0.68 * lobe;
        let edge = 0.005 + 0.04 * o.edge_smoothness;
        let distance = mix(-edge, 1.0 + edge, p) - threshold;
        let base = lerp(outgoing, incoming, coverage(distance, edge));
        let width = 0.012 + 0.23 * o.border_width;
        let halo = 1.0 - smooth(width, width * 4.8, distance.abs());
        let light = o.glow * o.material_color.a * (PI * p).sin();
        let tint = base.tint(o.material_color.r, o.material_color.g, o.material_color.b);
        let lit = lerp(base, tint, clamp(0.8 * light * halo));
        lerp(
            lit,
            base.tint(1.0, 0.68, 0.84),
            clamp(0.58 * light * luminous_rim(distance, width)),
        )
    }

    // Keep optical sampling and premultiplied lighting aligned with optical_transition.glsl.
    pub(super) fn optical(&self, uv: Point, a: Color, b: Color) -> Color {
        let o = self.options;
        if o.style == Style::CrossPush {
            return self.cross_push(uv);
        }
        if o.style == Style::TunnelRush {
            return self.tunnel_rush(uv);
        }
        let p = o.progress;
        let ease = smooth(0.0, 1.0, p);
        let envelope = (PI * p).sin();
        if o.style == Style::PaperBloom {
            return self.paper_bloom(uv, a, b);
        }
        if o.style == Style::FlutedWipe {
            return self.fluted_wipe(uv, a, b);
        }
        if o.style == Style::PanelCascade {
            return self.panel_cascade(uv, a);
        }
        if o.style == Style::StepWipe {
            return self.step_wipe(uv, a, b);
        }
        if o.style == Style::TailLightWipe {
            return self.tail_light_wipe(uv, a, b);
        }
        if o.style == Style::MagentaFlame {
            return self.magenta_flame(uv, a, b);
        }
        if o.style >= Style::RibbonThread {
            return self.motion_optical(uv, a, b);
        }
        if o.style >= Style::TriangleTunnel {
            return self.framed_optical(uv, a, b);
        }
        if o.style == Style::MirrorShards {
            let delta = pt(uv.x * self.aspect - self.center.x, uv.y - self.center.y);
            let radius = length(delta);
            let angle = o.angle * PI / 180.0;
            let theta = if radius > 0.0 {
                delta.y.atan2(delta.x)
            } else {
                0.0
            };
            let angle_step = 2.0 * PI / o.columns as f32;
            let coordinate = fract((theta - angle) / (2.0 * PI)) * o.columns as f32;
            let shard_key = |cell: f32, salt: f32| {
                hash(((cell as i32 + o.columns) % o.columns) as f32, salt, o.seed)
            };
            let edge_at = |cell: f32| cell + 0.25 + 0.5 * shard_key(cell, 11.0);
            let mut cell = coordinate.floor();
            if coordinate < edge_at(cell) {
                cell -= 1.0;
            }
            let lo = edge_at(cell);
            let hi = edge_at(cell + 1.0);
            let heading = angle + 0.5 * (lo + hi) * angle_step;
            let axis = pt(heading.cos(), heading.sin());
            let normal = pt(-axis.y, axis.x);
            let key = shard_key(cell, 19.0);
            let tilt = shard_key(cell, 23.0);
            let local = clamp((ease - o.stagger * key) / (1.0 - o.stagger));
            let wave = (PI * local).sin().max(0.0);
            let bend = o.intensity * wave;
            let reflected = axis * (2.0 * dot(delta, axis)) - delta;
            let reflection = clamp(0.92 * bend);
            let warped = rotate(
                delta * (1.0 - reflection) + reflected * reflection,
                (tilt - 0.5) * 0.66 * bend,
            ) + axis * (0.12 * bend * (0.55 + key))
                + normal * (0.08 * bend * (2.0 * tilt - 1.0));
            let source = pt(
                (self.center.x + warped.x) / self.aspect,
                self.center.y + warped.y,
            );
            let image = lerp(
                sample(self.from, source),
                sample(self.to, source),
                smooth(0.34, 0.66, local),
            );
            let edge = radius * (angle_step * (coordinate - lo).min(hi - coordinate)).sin();
            let width = 0.5 / self.from.height() as f32 + 0.065 * o.border_width;
            let rim = if o.border_width > 0.0 {
                1.0 - smooth(0.2 * width, 2.4 * width, edge)
            } else {
                0.0
            };
            let shade = clamp(1.0 - bend * (0.18 + 0.22 * key + 0.18 * rim));
            let glint = clamp(o.glow * bend * (0.05 + 0.58 * rim) * (0.55 + 0.45 * tilt));
            return lerp(
                image.shade(shade),
                Color::new(image.a, image.a, image.a, image.a),
                glint,
            );
        }
        if o.style == Style::SatinCurtain {
            let q = orient(uv, o.direction);
            let half_width = 0.30 + 0.13 * o.intensity;
            let angle = o.angle * PI / 180.0;
            let position = mix(-half_width - 0.46, 1.0 + half_width + 0.46, ease);
            let bend = o.intensity
                * (0.105 * (2.0 * PI * (0.58 * q.y - 0.6 * p) + angle).sin()
                    + 0.045 * (2.0 * PI * (1.4 * q.y + 0.25 * p)).sin()
                    + 0.05 * angle.sin() * (2.0 * q.y - 1.0));
            let distance = q.x - position - bend;
            let edge = 0.5
                / (if o.direction >= 2 {
                    self.from.height()
                } else {
                    self.from.width()
                }) as f32
                + 0.016 * o.edge_smoothness;
            let cover = coverage(half_width - distance.abs(), edge);
            let base = lerp(
                a,
                b,
                smooth(-half_width * 0.65, half_width * 0.65, -distance),
            );
            let across = clamp(0.5 + 0.5 * distance / half_width);
            let fold = 2.0
                * PI
                * (across * (1.0 + 0.65 * o.frequency.sqrt())
                    + 0.48 * (q.y * 5.6 - p * 7.0 + 0.55 * across).sin()
                    + 0.22 * (q.y * 10.5 + p * 5.0 - across * 4.0).sin())
                + angle;
            let crease = 0.5 + 0.5 * fold.cos();
            let light = 0.18 + 0.63 * crease * (0.65 + 0.35 * crease);
            let glint = clamp(
                0.56 * o.glow * crease.powf(8.0) * (0.65 + 0.35 * (q.y * 7.0 - p * 8.0).cos()),
            );
            let satin = base.tint(o.material_color.r, o.material_color.g, o.material_color.b);
            let cloth = lerp(
                satin.shade(light),
                Color::new(base.a, base.a, base.a, base.a),
                glint,
            );
            return lerp(base, cloth, cover * o.material_color.a);
        }
        if o.style == Style::PrismPanels {
            let q = orient(uv, o.direction);
            let band = ((o.columns - 1) as f32).min((q.x * o.columns as f32).floor());
            let f = q.x * o.columns as f32 - band;
            let local = clamp(
                (ease - o.stagger * band / 1_i32.max(o.columns - 1) as f32) / (1.0 - o.stagger),
            );
            let wave = (PI * local).sin().max(0.0);
            let sign = if band % 2.0 < 1.0 { 1.0 } else { -1.0 };
            let mirror = (band + 1.0 - f) / o.columns as f32;
            let warped = unorient(
                pt(
                    mix(q.x, mirror, clamp(0.8 * o.intensity * wave))
                        + 0.12 * sign * o.intensity * wave,
                    q.y + 0.08 * o.intensity * wave * (2.0 * f - 1.0),
                ),
                o.direction,
            );
            let image = lerp(
                sample(self.from, warped),
                sample(self.to, warped),
                smooth(0.2, 0.8, local),
            );
            let shade = clamp(1.0 - 0.4 * o.intensity * wave * (2.0 * f - 1.0).abs());
            let light = clamp(0.4 * o.glow * o.intensity * wave * (-(f - 0.16).abs() * 22.0).exp());
            return lerp(
                image.shade(shade),
                Color::new(image.a, image.a, image.a, image.a),
                light,
            );
        }
        if o.style == Style::LensFocus {
            let origin = pt(o.center_x, o.center_y);
            let delta = pt((uv.x - origin.x) * self.aspect, uv.y - origin.y);
            let distance = length(delta);
            let radius = mix(0.001, self.farthest + 0.03, ease);
            let inside = coverage(
                radius - distance,
                0.5 / self.from.height() as f32 + 0.012 * o.edge_smoothness,
            );
            let ratio = clamp(distance / radius.max(0.001));
            let dome = (1.0 - ratio * ratio).max(0.0).sqrt();
            let magnification = 1.0 + 0.85 * o.intensity * envelope * dome;
            let mut lens = sample(self.to, origin + (uv - origin) * (1.0 / magnification));
            let edge = if o.border_width > 0.0 {
                (-(radius - distance).abs() / (o.border_width * 0.5).max(0.001)).exp()
            } else {
                0.0
            };
            let light = clamp(0.4 * o.glow * envelope * edge * (0.65 + 0.35 * dome));
            lens = lerp(lens, Color::new(lens.a, lens.a, lens.a, lens.a), light);
            return lerp(a.shade(1.0 - 0.2 * envelope * edge), lens, inside);
        }
        let q = orient(uv, o.direction);
        let half = 0.18 + 0.1 * o.intensity;
        let position = mix(-half - 0.2, 1.0 + half + 0.2, ease);
        let phase = o.angle * PI / 180.0;
        let curve = o.intensity
            * envelope
            * ((0.025 + 0.1 * o.roughness) * (q.y * PI * (1.0 + o.frequency * 0.25) + phase).sin()
                + 0.2 * phase.sin() * (q.y - 0.5));
        let distance = q.x - position - curve;
        let pixel = 0.5
            / (if o.direction >= 2 {
                self.from.height()
            } else {
                self.from.width()
            }) as f32;
        let cover = coverage(half - distance.abs(), pixel);
        let base = lerp(a, b, coverage(-distance, pixel));
        let across = clamp((distance / half + 1.0) * 0.5);
        let t = 2.0 * across - 1.0;
        let normal = (1.0 - t * t).max(0.0).sqrt();
        let reflected = unorient(
            pt(
                fract(0.5 + across * 1.7 + 0.12 * (q.y * PI * 2.0).sin()),
                q.y,
            ),
            o.direction,
        );
        let mut reflection = lerp(
            sample(self.from, reflected),
            sample(self.to, reflected),
            ease,
        );
        reflection = reflection * (base.a / reflection.a.max(0.000001));
        reflection.a = base.a;
        let silver = Color::new(0.38 * base.a, 0.4 * base.a, 0.44 * base.a, base.a);
        let mut metal = lerp(silver, reflection, 0.55).shade(0.3 + 0.7 * normal);
        let shine_a = (across - 0.28) / 0.055;
        let shine_b = (across - 0.8) / 0.12;
        let glint =
            clamp(o.glow * (0.8 * (-shine_a * shine_a).exp() + 0.3 * (-shine_b * shine_b).exp()));
        metal = lerp(metal, Color::new(base.a, base.a, base.a, base.a), glint);
        lerp(base, metal, cover)
    }

    // Keep this inverse camera geometry aligned with camera_transition.glsl.
    pub(super) fn camera(&self, uv: Point) -> Color {
        let o = self.options;
        let p = o.progress;
        let ease = smooth(0.0, 1.0, p);
        let envelope = (PI * p).sin();
        if o.style == Style::WhipPan {
            let direction = match o.direction {
                1 => pt(-1., 0.),
                2 => pt(0., -1.),
                3 => pt(0., 1.),
                _ => pt(1., 0.),
            };
            let mut result = Color::default();
            let mut total = 0.0;
            for i in -6_i32..=6 {
                let weight = (7 - i.abs()) as f32;
                let trail = i as f32 / 6.0 * 0.18 * o.intensity * envelope * envelope;
                let front = uv + direction * (trail - ease * ease * o.intensity);
                let back = uv + direction * (trail + (1.0 - ease) * (1.0 - ease) * o.intensity);
                result = result
                    + lerp(
                        sample(self.from, front),
                        sample(self.to, back),
                        smooth(0.38, 0.62, ease),
                    ) * weight;
                total += weight;
            }
            return result * (1.0 / total);
        }
        let origin = pt(o.center_x, o.center_y);
        let delta = pt(uv.x * self.aspect - self.center.x, uv.y - self.center.y);
        let pixel = 0.5 / self.from.height() as f32;
        if o.style == Style::ShutterDive {
            let rotation = o.angle * PI / 180.0 + 0.48 * (1.0 - ease);
            let mut metric: f32 = -1000.0;
            for i in 0..o.blade_count {
                let theta = rotation + 2.0 * PI * i as f32 / o.blade_count as f32;
                metric = metric.max(dot(delta, pt(theta.cos(), theta.sin())));
            }
            let radius = ease * (self.farthest + 0.03);
            let mask = coverage(radius - metric, pixel + 0.01 * o.edge_smoothness);
            let front = rotate(delta, -0.08 * o.intensity * ease)
                * (1.0 / (1.0 + 0.65 * o.intensity * ease));
            let back = delta * (1.0 / (1.0 + 0.7 * o.intensity * (1.0 - ease)));
            let theta = if dot(delta, delta) > 0.0 {
                delta.y.atan2(delta.x)
            } else {
                0.0
            };
            let phase = fract((theta - rotation) * o.blade_count as f32 / (2.0 * PI));
            let seam = (-phase.min(1.0 - phase) * 55.0).exp();
            let light = clamp(1.0 - envelope * (0.15 + 0.45 * phase + 0.2 * seam));
            return lerp(
                sample(self.from, origin + pt(front.x / self.aspect, front.y)).shade(light),
                sample(self.to, origin + pt(back.x / self.aspect, back.y)),
                mask,
            );
        }
        let recede = smooth(0.0, 0.6, p);
        let depart = smooth(0.55, 1.0, p);
        let scale = (1.0 - 0.48 * recede) * (1.0 - 0.9 * depart);
        let rotation = (o.angle * PI / 180.0 + 0.22) * envelope;
        let offset = pt(
            0.18 * o.intensity * depart * self.farthest,
            1.8 * depart * self.farthest,
        );
        let mut local = rotate(delta - offset, -rotation) * (1.0 / scale);
        let projection =
            (1.0 - 0.45 * o.perspective * envelope * local.x / self.farthest.max(0.001)).max(0.15);
        local = local * (1.0 / projection);
        let source = origin + pt(local.x / self.aspect, local.y);
        let distance = (source.x * self.aspect)
            .min((1.0 - source.x) * self.aspect)
            .min(source.y)
            .min(1.0 - source.y);
        let mask = coverage(distance * scale, pixel) * (1.0 - smooth(0.88, 1.0, p));
        let rim = if o.border_width > 0.0 {
            1.0 - smooth(0.0, o.border_width, distance)
        } else {
            0.0
        };
        let mut frame = sample(self.from, source);
        frame = lerp(
            frame,
            Color::new(0.86 * frame.a, 0.86 * frame.a, 0.86 * frame.a, frame.a),
            rim * 0.8 * envelope,
        );
        let back = delta * (1.0 / (1.0 + 0.12 * o.intensity * (1.0 - ease)));
        let background = sample(self.to, origin + pt(back.x / self.aspect, back.y))
            .shade(1.0 - 0.2 * envelope * (-distance.abs() * 40.0).exp());
        lerp(background, frame, mask)
    }
}
