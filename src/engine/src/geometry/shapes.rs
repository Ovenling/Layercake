use super::{Element, LINE, Path, Point, Rect, pt};

// Cubic control distance for a quarter ellipse, at the precision used by
// existing serialized Layercake shapes.
const KAPPA: f64 = 0.552_284_749_8;

#[derive(Clone, Copy, Debug, Default)]
pub(crate) struct Shape {
    pub bounds: Rect,
    pub radius: f64,
    pub inner_radius: f64,
    pub outer_radius: f64,
    pub inner_roundness: f64,
    pub outer_roundness: f64,
    pub roundness: f64,
    pub rotation: f64,
    pub points: i32,
}

impl Shape {
    pub fn path(self, kind: &str, data: &str) -> Path {
        let mut path = Path::default();
        match kind {
            "Rectangle" => path.rectangle(self.bounds, pt(self.radius, self.radius)),
            "Ellipse" => path.ellipse(self.bounds),
            "Polygon" | "Star" => self.radial(&mut path, kind == "Star"),
            _ => return Path::svg(data).unwrap_or_else(|prefix| prefix),
        }
        path
    }

    fn radial(self, path: &mut Path, star: bool) {
        let points = self.points.max(if star { 2 } else { 3 }) as usize;
        // Reject nonsensical worker input before multiplying the star count
        // or allocating. Lua bounds polygons and particle shapes at 256.
        if points > 1_000_000 {
            return;
        }
        let count = if star { 2 * points } else { points };
        let outer = if self.outer_radius > 0. {
            self.outer_radius
        } else {
            self.bounds.width.min(self.bounds.height) * 0.5
        };
        let inner = if self.inner_radius > 0. {
            self.inner_radius
        } else {
            outer * 0.45
        };
        let center = self.bounds.center();
        let vertices: Vec<_> = (0..count)
            .map(|i| {
                let angle = (self.rotation - 90. + 360. * i as f64 / count as f64).to_radians();
                let radius = if star && i % 2 == 1 { inner } else { outer };
                center + pt(angle.cos(), angle.sin()) * radius
            })
            .collect();
        path.rounded(&vertices, |i, _, _| {
            let amount = if !star {
                self.roundness
            } else if i % 2 == 0 {
                self.outer_roundness
            } else {
                self.inner_roundness
            };
            let fraction = (amount / 100.).clamp(0., 1.) * 0.5;
            (fraction, fraction)
        });
    }
}

impl Path {
    pub fn ellipse(&mut self, rect: Rect) {
        let (a, b) = (rect.width * 0.5, rect.height * 0.5);
        if a == 0. && b == 0. {
            return;
        }
        let Point { x, y } = rect.center();
        let (dx, dy) = (a * KAPPA, b * KAPPA);
        let (l, r, t, bottom) = (rect.x, rect.x + rect.width, rect.y, rect.y + rect.height);
        self.move_to(pt(r, y));
        self.cubic_to(pt(r, y + dy), pt(x + dx, bottom), pt(x, bottom));
        self.cubic_to(pt(x - dx, bottom), pt(l, y + dy), pt(l, y));
        self.cubic_to(pt(l, y - dy), pt(x - dx, t), pt(x, t));
        self.cubic_to(pt(x + dx, t), pt(r, y - dy), pt(r, y));
        self.close();
    }

    pub fn rectangle(&mut self, rect: Rect, radii: Point) {
        if rect.width == 0. && rect.height == 0. {
            return;
        }
        let (x2, y2) = (rect.x + rect.width, rect.y + rect.height);
        let (l, r) = (rect.x.min(x2), rect.x.max(x2));
        let (t, b) = (rect.y.min(y2), rect.y.max(y2));
        // Convert each radius to a percentage of the corresponding
        // half-extent. Keep the rounding of existing corner control points.
        let radius = |value: f64, side: f64| {
            if side == 0. {
                return 0.;
            }
            let percent = (100. * value / (side * 0.5)).min(100.);
            side * percent / 200.
        };
        let rx = radius(radii.x, rect.width.abs());
        let ry = radius(radii.y, rect.height.abs());
        if rx <= 0. || ry <= 0. {
            self.move_to(pt(l, t));
            // Keep the four explicit sides even on a collapsed rectangle.
            let data = self.edit();
            data.elements.extend(
                [pt(r, t), pt(r, b), pt(l, b), pt(l, t)].map(|point| Element { point, kind: LINE }),
            );
            data.closed = true;
            return;
        }
        let (dx, dy) = (rx * KAPPA, ry * KAPPA);
        let (x0, x1, y0, y1) = (l + rx, r - rx, t + ry, b - ry);
        self.move_to(pt(l, y0));
        self.cubic_to(pt(l, y0 - dy), pt(x0 - dx, t), pt(x0, t));
        self.line_to(pt(x1, t));
        self.cubic_to(pt(x1 + dx, t), pt(r, y0 - dy), pt(r, y0));
        self.line_to(pt(r, y1));
        self.cubic_to(pt(r, y1 + dy), pt(x1 + dx, b), pt(x1, b));
        self.line_to(pt(x0, b));
        self.cubic_to(pt(x0 - dx, b), pt(l, y1 + dy), pt(l, y1));
        self.close();
    }

    // Each incoming and outgoing cut is limited to half its edge. A radius
    // in scene units and a percentage of adjacent sides share this builder.
    fn rounded(&mut self, points: &[Point], fractions: impl Fn(usize, Point, Point) -> (f64, f64)) {
        let n = points.len();
        if n < 2 {
            return;
        }
        for (i, &point) in points.iter().enumerate() {
            let before = points[(i + n - 1) % n] - point;
            let after = points[(i + 1) % n] - point;
            let (incoming, outgoing) = fractions(i, before, after);
            let entry = point + before * incoming;
            if i == 0 {
                self.move_to(entry);
            } else {
                self.line_to(entry);
            }
            if incoming != 0. || outgoing != 0. {
                self.quad_to(point, point + after * outgoing);
            }
        }
        self.close();
    }

    pub fn round_corners(&self, radius: f64) -> Self {
        if radius <= 0. {
            return self.clone();
        }
        let mut result = Self::with_rule(self.0.winding);
        for contour in self.contours() {
            let mut points: Vec<_> = contour.iter().map(|e| e.point).collect();
            if points.first() == points.last() {
                points.pop();
            }
            if points.len() < 3 {
                continue;
            }
            result.rounded(&points, |_, incoming, outgoing| {
                let (a, b) = (incoming.length(), outgoing.length());
                let r = radius.min(a * 0.5).min(b * 0.5);
                if r > 0. { (r / a, r / b) } else { (0., 0.) }
            });
        }
        result
    }
}

#[derive(Clone, Copy)]
pub(crate) struct Diagram {
    pub width: f64,
    pub height: f64,
    pub inset: f64,
    pub depth: f64,
    pub radius: f64,
    pub shaft: f64,
    pub tail: f64,
}

impl Diagram {
    pub fn build(self, kind: &str, p: &mut Path, detail: &mut Path) -> bool {
        let Self {
            width: w,
            height: h,
            inset: i,
            depth: d,
            radius,
            shaft,
            tail,
        } = self;
        let (x, y) = (w / 2., h / 2.);
        match kind {
            "rounded_rectangle" | "capsule" => {
                let r = if kind == "capsule" { x.min(y) } else { radius };
                p.rectangle(
                    Rect {
                        width: w,
                        height: h,
                        ..Rect::default()
                    },
                    pt(r, r),
                );
            }
            "diamond" => p.polyline(&[pt(x, 0.), pt(w, y), pt(x, h), pt(0., y)], true),
            "parallelogram" => p.polyline(&[pt(i, 0.), pt(w, 0.), pt(w - i, h), pt(0., h)], true),
            "trapezoid" => p.polyline(&[pt(i, 0.), pt(w - i, 0.), pt(w, h), pt(0., h)], true),
            "hexagon" => p.polyline(
                &[
                    pt(i, 0.),
                    pt(w - i, 0.),
                    pt(w, y),
                    pt(w - i, h),
                    pt(i, h),
                    pt(0., y),
                ],
                true,
            ),
            "cylinder" => {
                p.move_to(pt(0., d));
                p.cubic_to(pt(0., 0.), pt(w, 0.), pt(w, d));
                p.line_to(pt(w, h - d));
                p.cubic_to(pt(w, h), pt(0., h), pt(0., h - d));
                p.close();
                // Keep the unfilled lid separate from the body.
                detail.move_to(pt(0., d));
                detail.cubic_to(pt(0., 2. * d), pt(w, 2. * d), pt(w, d));
            }
            "document" => {
                p.move_to(pt(0., 0.));
                p.line_to(pt(w, 0.));
                p.line_to(pt(w, h - d));
                p.cubic_to(pt(w * 0.65, h - 2. * d), pt(w * 0.35, h), pt(0., h - d));
                p.close();
            }
            "cloud" => {
                p.move_to(pt(w * 0.22, h * 0.9));
                p.cubic_to(pt(0., h * 0.9), pt(0., h * 0.4), pt(w * 0.18, h * 0.4));
                p.cubic_to(pt(w * 0.1, 0.), pt(w * 0.5, 0.), pt(w * 0.55, h * 0.2));
                p.cubic_to(
                    pt(w * 0.72, 0.),
                    pt(w * 0.95, h * 0.18),
                    pt(w * 0.88, h * 0.4),
                );
                p.cubic_to(pt(w, h * 0.4), pt(w, h * 0.9), pt(w * 0.78, h * 0.9));
                p.close();
            }
            "callout" => {
                let (b, tip) = (h - d, w * tail);
                p.polyline(
                    &[
                        pt(0., 0.),
                        pt(w, 0.),
                        pt(w, b),
                        pt(w.min(tip + i / 2.), b),
                        pt(tip, h),
                        pt(0_f64.max(tip - i / 2.), b),
                        pt(0., b),
                    ],
                    true,
                );
            }
            "arrow" => {
                let t = h * (1. - shaft) / 2.;
                p.polyline(
                    &[
                        pt(0., t),
                        pt(w - i, t),
                        pt(w - i, 0.),
                        pt(w, y),
                        pt(w - i, h),
                        pt(w - i, h - t),
                        pt(0., h - t),
                    ],
                    true,
                );
            }
            "chevron" => p.polyline(
                &[
                    pt(0., 0.),
                    pt(w - i, 0.),
                    pt(w, y),
                    pt(w - i, h),
                    pt(0., h),
                    pt(i, y),
                ],
                true,
            ),
            _ => return false,
        }
        true
    }
}

// QR encoding and Boolean clipping belong to their respective native
// libraries. Build all visible modules in one pass after clearance is known.
pub(crate) struct Cells<'a> {
    pub kind: &'a str,
    pub size: f64,
    pub rounding: f64,
    pub view: Rect,
    pub custom: &'a Path,
}

impl Cells<'_> {
    pub fn build(&self, positions: &[Point]) -> Path {
        let mut path = Path::with_rule(true);
        let d = self.size;
        let kind = self.kind;
        if d <= 0. || kind == "image" {
            return path;
        }
        let r = self.rounding.min(d / 2.);
        for &Point { x, y } in positions {
            let bounds = Rect {
                x,
                y,
                width: d,
                height: d,
            };
            match kind {
                "path" => {
                    let sx = d / self.view.width;
                    let sy = d / self.view.height;
                    path.append(&self.custom.transformed(super::transform::Transform {
                        position: pt(x - sx * self.view.x, y - sy * self.view.y),
                        anchor: Point::default(),
                        scale: pt(sx, sy),
                        degrees: 0.,
                    }));
                }
                "circle" => path.ellipse(bounds),
                "diamond" | "triangle" | "hexagon" | "star" => {
                    let points = match kind {
                        "triangle" => 3,
                        "hexagon" => 6,
                        "star" => 5,
                        _ => 4,
                    };
                    Shape {
                        bounds,
                        points,
                        inner_radius: d / 2. * 0.46,
                        ..Shape::default()
                    }
                    .radial(&mut path, kind == "star");
                }
                _ if r == 0. => path.rectangle(bounds, Point::default()),
                _ => {
                    // Module corners use a quadratic fillet, unlike the
                    // circular arcs of a scene rectangle.
                    path.move_to(pt(x + r, y));
                    path.line_to(pt(x + d - r, y));
                    path.quad_to(pt(x + d, y), pt(x + d, y + r));
                    path.line_to(pt(x + d, y + d - r));
                    path.quad_to(pt(x + d, y + d), pt(x + d - r, y + d));
                    path.line_to(pt(x + r, y + d));
                    path.quad_to(pt(x, y + d), pt(x, y + d - r));
                    path.line_to(pt(x, y + r));
                    path.quad_to(pt(x, y), pt(x + r, y));
                    path.close();
                }
            }
        }
        path
    }
}

// Recognize four-sided boxes without relying on the starting corner or
// winding. An arbitrary Path can be a rectangle after SVG or Lua decoding.
impl Path {
    pub(crate) fn as_box(&self) -> Option<Rect> {
        let [a, b, c, d, e] = self.elements() else {
            return None;
        };
        if a.point != e.point || [b, c, d, e].iter().any(|p| p.kind != LINE) {
            return None;
        }
        let (a, b, c, d) = (a.point, b.point, c.point, d.point);
        if a.x == c.x || a.y == c.y {
            return None;
        }
        let corner = pt(a.x, c.y);
        let other = pt(c.x, a.y);
        if !((b == corner && d == other) || (b == other && d == corner)) {
            return None;
        }
        Some(Rect {
            x: a.x.min(c.x),
            y: a.y.min(c.y),
            width: (c.x - a.x).abs(),
            height: (c.y - a.y).abs(),
        })
    }
}
