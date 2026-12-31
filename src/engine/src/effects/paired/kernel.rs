use super::*;

impl Kernel<'_> {
    pub(super) fn paper_curl(&self, uv: Point, front: Color, incoming: Color) -> Color {
        let o = self.options;
        let p = o.progress;
        let envelope = (PI * p).sin();
        let left = o.direction == 0 || o.direction == 2;
        let top = o.direction == 0 || o.direction == 1;
        let mut q = pt(
            if left { 1.0 - uv.x } else { uv.x },
            if top { 1.0 - uv.y } else { uv.y },
        );
        q.x *= self.aspect;
        let mut normal = pt(1.0 / self.aspect, 1.0);
        normal = normal * (1.0 / length(normal));
        let r = (o.curl_radius * (0.45 + 0.55 * envelope.powf(0.75))).max(0.0001);
        let span = dot(pt(self.aspect, 1.0), normal);
        let d = dot(q, normal) - mix(span + r, -r, p);
        let pixel = (1.0 / self.from.height() as f32).max(0.0001);
        if d <= 0.0 {
            return front
                .shade(1.0 - 0.12 * o.paper_shadow * envelope * (d / pixel.max(r * 0.12)).exp());
        }
        let distance = (d - r).max(0.0);
        let contact = 0.58 * (-distance / (pixel * 1.5).max(r * 0.14)).exp()
            + 0.42 * (-distance / (pixel * 4.0).max(r * 0.65)).exp();
        let background = incoming.shade(1.0 - o.paper_shadow * envelope * contact);
        if d >= r + pixel {
            return background;
        }
        let along = clamp(d / r);
        let normal_z = (1.0 - along * along).max(0.0).sqrt();
        // Arc length, rather than planar reflection, compresses the back printing
        // toward the silhouette of the cylindrical bend.
        let mut folded = q - normal * (d + along.asin() * r);
        folded.x /= self.aspect;
        folded = pt(
            if left { 1.0 - folded.x } else { folded.x },
            if top { 1.0 - folded.y } else { folded.y },
        );
        let printing = sample(self.from, folded);
        // The captured page already contains its authored paper opacity. Cap it
        // once, preserving lower capture-edge coverage and premultiplied ink.
        let alpha = printing.a.min(o.paper_color.a);
        let back_printing = printing * (alpha / printing.a.max(0.000001));
        let material = Color::new(
            o.paper_color.r * alpha,
            o.paper_color.g * alpha,
            o.paper_color.b * alpha,
            alpha,
        );
        let highlight = (-((along - 0.32) / 0.16).powf(2.0)).exp();
        let lighting = clamp(0.52 + 0.42 * (0.82 * normal_z + 0.57 * along) + 0.06 * highlight);
        let mut back = lerp(material, back_printing, o.paper_translucency).shade(lighting);
        let thickness = o.paper_thickness.max(pixel * 0.2);
        let rim = smooth(r - thickness - pixel, r + pixel * 0.5, d);
        back = lerp(back, material.shade(0.44), rim * 0.65);
        back = lerp(front, back, smooth(0.0, pixel * 2.0, d));
        lerp(background, back, 1.0 - smooth(r - pixel, r + pixel, d))
    }

    pub(super) fn reveal(&self, threshold: f32, progress: f32) -> f32 {
        let edge = progress * (1.0 + 2.0 * self.feather) - self.feather;
        1.0 - smooth(edge - self.feather, edge + self.feather, threshold)
    }

    pub(super) fn capture_coverage(&self, uv: Point, pixel: f32) -> f32 {
        coverage(
            (uv.x * self.aspect)
                .min((1.0 - uv.x) * self.aspect)
                .min(uv.y)
                .min(1.0 - uv.y),
            pixel,
        )
    }

    pub(super) fn pixel(&self, uv: Point) -> Color {
        let o = self.options;
        let p = o.progress;
        let pos = pt(uv.x * self.aspect, uv.y);
        let delta = pos - self.center;
        let a = sample(self.from, uv);
        let b = sample(self.to, uv);
        // Share the two unwarped samples with the family kernel and
        // ease the first and last percent back to the exact input scenes.
        let endpoints = |result| lerp(lerp(a, result, smooth(0., 0.01, p)), b, smooth(0.99, 1., p));
        let threshold;
        match o.style {
            Style::LensFocus
            | Style::ChromeSweep
            | Style::PrismPanels
            | Style::SatinCurtain
            | Style::MirrorShards
            | Style::TriangleTunnel
            | Style::BlinkCut
            | Style::RibbonThread
            | Style::SlashSplit
            | Style::PaperBloom
            | Style::FlutedWipe
            | Style::PanelCascade
            | Style::CrossPush
            | Style::StepWipe
            | Style::TailLightWipe
            | Style::TunnelRush
            | Style::MagentaFlame => return endpoints(self.optical(uv, a, b)),
            Style::ShutterDive | Style::FramePullback | Style::WhipPan => {
                return endpoints(self.camera(uv));
            }
            Style::Ink => {
                let mut d = length(delta);
                for i in 1..5 {
                    let site = pt(
                        hash(i as f32, 7.0, o.seed) * self.aspect,
                        hash(i as f32, 19.0, o.seed),
                    );
                    d = d.min(length(pos - site));
                }
                // Normalize the complete distance field before adding texture. Clipping
                // an undersized radius pinned whole edge regions to the final instant.
                let t = d / self.ink_radius;
                threshold = t + 0.7 * t * (1.0 - t) * (2.0 * fbm(pos * o.frequency, o.seed) - 1.0);
            }
            Style::Ripple => {
                let d = length(delta);
                let front = p * (self.farthest + 0.2);
                let mut wave = (2.0 * PI * (o.frequency * d - 3.0 * p)).sin()
                    * 0.035
                    * o.intensity
                    * (PI * p).sin();
                wave *= 1.0 - smooth(front - 0.15, front + 0.05, d);
                let mut offset = delta * (wave / d.max(0.001));
                offset.x /= self.aspect;
                return lerp(
                    sample(self.from, uv + offset),
                    sample(self.to, uv - offset * 0.35),
                    p,
                );
            }
            Style::Aperture => {
                let mut metric: f32 = -1000.0;
                let rotation = o.angle * PI / 180.0 + p * 1.5 * PI / o.blade_count as f32;
                for i in 0..o.blade_count {
                    let angle = rotation + 2.0 * PI * i as f32 / o.blade_count as f32;
                    metric = metric.max(dot(delta, pt(angle.cos(), angle.sin())));
                }
                threshold = clamp(metric / self.farthest);
            }
            Style::Voronoi => {
                let grid = pos * (1.0 / o.cell_size);
                let base = pt(grid.x.floor(), grid.y.floor());
                let mut site = pt(0.0, 0.0);
                let mut nearest = 100.0;
                for y in -1..=1 {
                    for x in -1..=1 {
                        let cell = base + pt(x as f32, y as f32);
                        let point = cell
                            + pt(
                                0.1 + 0.8 * hash(cell.x, cell.y, o.seed),
                                0.1 + 0.8 * hash(cell.x, cell.y, o.seed + 1),
                            );
                        let d = dot(grid - point, grid - point);
                        if d < nearest {
                            nearest = d;
                            site = cell;
                        }
                    }
                }
                let cell_center = (site + pt(0.5, 0.5)) * o.cell_size;
                threshold = clamp(
                    0.65 * length(cell_center - self.center) / (self.farthest + o.cell_size)
                        + 0.35 * hash(site.x, site.y, o.seed + 2),
                );
            }
            Style::Contour => {
                let field = 0.5
                    + 0.18 * (pos.x * 3.0 + (pos.y * 2.0).sin()).sin()
                    + 0.18 * (pos.y * 3.0 - pos.x).cos()
                    + 0.14 * (fbm(pos * 2.0, o.seed) - 0.5);
                threshold = (fract(field * o.frequency) - 0.5).abs() * 2.0;
            }
            Style::Dots => {
                let mut cell = pt(
                    (pos.x / o.cell_size).floor() + 0.5,
                    (pos.y / o.cell_size).floor() + 0.5,
                );
                cell = cell * o.cell_size;
                let delay = 0.3 * length(cell - self.center) / (self.farthest + o.cell_size);
                let local = clamp((p - delay) / (1.0 - delay));
                return lerp(
                    a,
                    b,
                    self.reveal(length(pos - cell) / (o.cell_size * HALF_DIAGONAL), local),
                );
            }
            Style::Noise => {
                threshold = fbm(pos * o.frequency, o.seed);
            }
            Style::Luma => {
                let luma = if a.a > 0.0 {
                    (0.2126 * a.r + 0.7152 * a.g + 0.0722 * a.b) / a.a
                } else {
                    0.0
                };
                threshold = if o.reverse { luma } else { 1.0 - luma };
            }
            Style::Wind => {
                let along = if o.direction == 1 {
                    1.0 - uv.x
                } else {
                    if o.direction == 2 {
                        1.0 - uv.y
                    } else {
                        if o.direction == 3 { uv.y } else { uv.x }
                    }
                };
                let across = if o.direction >= 2 { uv.x } else { uv.y };
                threshold =
                    0.65 * along + 0.35 * hash((across * o.frequency * 8.0).floor(), 0.0, o.seed);
            }
            Style::GridFlip => {
                let cell = pt(
                    (uv.x * o.columns as f32).floor(),
                    (uv.y * o.rows as f32).floor(),
                );
                let delay = 0.25 * (cell.x + cell.y) / 1_i32.max(o.columns + o.rows - 2) as f32
                    + 0.15 * hash(cell.x, cell.y, o.seed);
                let local = clamp((p - delay) / (1.0 - delay));
                let turn = (PI * local).cos();
                let width = turn.abs();
                let x = fract(uv.x * o.columns as f32) - 0.5;
                let edge = (o.columns as f32 / self.from.width() as f32 * 0.5).max(0.0001);
                let overlap = |half_width: f32| {
                    ((x + edge).min(half_width) - (x - edge).max(-half_width)).max(0.0)
                };
                let coverage = overlap(width * 0.5) / overlap(0.5).max(0.0001);
                let q = pt(
                    (cell.x + 0.5 + x / width.max(0.0001)) / o.columns as f32,
                    uv.y,
                );
                let tile = sample(if turn >= 0.0 { self.from } else { self.to }, q)
                    .shade(0.55 + 0.45 * width);
                return lerp(b.shade(1.0 - 0.18 * (PI * p).sin()), tile, coverage);
            }
            Style::PageCurl => {
                if o.paper {
                    return self.paper_curl(uv, a, b);
                }
                let left = o.direction == 0 || o.direction == 2;
                let top = o.direction == 0 || o.direction == 1;
                let mut q = pt(
                    if left { 1.0 - uv.x } else { uv.x },
                    if top { 1.0 - uv.y } else { uv.y },
                );
                q.x *= self.aspect;
                let mut normal = pt(1.0 / self.aspect, 1.0);
                normal = normal * (1.0 / length(normal));
                let span = dot(pt(self.aspect, 1.0), normal);
                let r = o.curl_radius;
                let d = dot(q, normal) - mix(span + r, -r, p);
                if d <= 0.0 {
                    return a;
                }
                let background =
                    b.shade(1.0 - 0.25 * (-(d - r).max(0.0) / r * 3.0).exp() * (PI * p).sin());
                if d >= r {
                    return background;
                }
                let mut folded = q - normal * (2.0 * d);
                folded.x /= self.aspect;
                folded = pt(
                    if left { 1.0 - folded.x } else { folded.x },
                    if top { 1.0 - folded.y } else { folded.y },
                );
                let mut back = sample(self.from, folded);
                back = Color::new(
                    mix(back.r, back.a, 0.65),
                    mix(back.g, back.a, 0.65),
                    mix(back.b, back.a, 0.65),
                    back.a,
                );
                back = back.shade(0.65 + 0.35 * (1.0 - d * d / (r * r)).max(0.0).sqrt());
                let edge = (1.0 / self.from.height() as f32).max(0.0001);
                let coverage = 1.0 - smooth(r - edge, r, d);
                // The front joins the shaded underside smoothly along the fold.
                back = lerp(a, back, smooth(0.0, edge * 2.0, d));
                return lerp(background, back, coverage);
            }
            Style::Glitch => {
                let band = (uv.y * o.frequency * 4.0).floor();
                let tick = (p * 24.0).floor();
                let envelope = (PI * p).sin() * o.intensity;
                let shift = (hash(band, tick, o.seed) * 2.0 - 1.0) * 0.12 * envelope;
                let split = 0.012 * envelope;
                let channels = |image: Image, direction: f32| {
                    let r = sample(image, pt(uv.x + direction * shift + split, uv.y));
                    let g = sample(image, pt(uv.x + direction * shift, uv.y));
                    let bl = sample(image, pt(uv.x + direction * shift - split, uv.y));
                    Color::new(r.r, g.g, bl.b, r.a.max(g.a).max(bl.a))
                };
                return lerp(
                    channels(self.from, 1.0),
                    channels(self.to, -1.0),
                    smooth(0.25, 0.75, p),
                );
            }
            Style::Shatter
            | Style::Sand
            | Style::Ribbons
            | Style::Weave
            | Style::Zipper
            | Style::Brush
            | Style::Cube => return endpoints(self.spatial(uv, a, b)),
            Style::BurnAway
            | Style::Lightning
            | Style::Radar
            | Style::Shred
            | Style::Chevron
            | Style::Liquid
            | Style::Halftone
            | Style::Petals => return endpoints(self.graphic(uv, a, b)),
            Style::Pinwheel
            | Style::Accordion
            | Style::Raindrop
            | Style::Smoke
            | Style::CrossZoom
            | Style::Scanline
            | Style::HexFlip
            | Style::Roller => return endpoints(self.kinetic(uv, a, b)),
            Style::Tear
            | Style::Curtain
            | Style::Frost
            | Style::Waterline
            | Style::Crt
            | Style::Shuffle
            | Style::FilmStrip
            | Style::Jigsaw => return endpoints(self.material(uv, a, b)),
        }
        lerp(a, b, self.reveal(threshold, p))
    }
}
