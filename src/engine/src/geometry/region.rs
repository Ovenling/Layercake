//! Resolve filled regions in f64. Flatten only when a contour is required
//! by clipping or projection. Pure affine maps preserve the cubic commands.
use super::*;
use clipper2_rust as clip;

fn flatten(c: Cubic, out: &mut Vec<Point>, tolerance: f64, depth: u8) {
    let [a, b, c2, d] = c.0;
    // Distance to the equivalent straight cubic also bounds cusps and
    // collinear curves that double back over a previous segment.
    if depth >= 15
        || out.len() >= 1_048_576
        || ((b - a.mix(d, 1. / 3.))
            .squared()
            .max((c2 - a.mix(d, 2. / 3.)).squared())
            <= tolerance)
    {
        out.push(d);
        return;
    }
    let (left, right) = c.split(0.5);
    flatten(left, out, tolerance, depth + 1);
    flatten(right, out, tolerance, depth + 1);
}

impl Path {
    pub(crate) fn winding(&self) -> bool {
        self.0.winding
    }
    pub(crate) fn mapped(&self, mut map: impl FnMut(Point) -> Point) -> Self {
        let mut p = self.clone();
        for e in &mut p.edit().elements {
            e.point = map(e.point)
        }
        p
    }
    pub(crate) fn flattened(&self, tolerance: f64) -> Vec<Vec<Point>> {
        self.contours()
            .filter(|es| es.len() > 1)
            .map(|es| {
                let mut pts = vec![es[0].point];
                for (_, edge) in Edge::indexed(es) {
                    match edge {
                        Edge::Line(_, to) => pts.push(to),
                        Edge::Curve(c) => flatten(c, &mut pts, tolerance * tolerance, 0),
                    }
                }
                pts
            })
            .collect()
    }
    fn region(&self) -> clip::PathsD {
        let contours: clip::PathsD = self
            .flattened(0.025)
            .into_iter()
            .filter(|p| {
                p.len() >= 3
                    && p.iter()
                        .all(|v| v.finite() && v.x.abs() < 1e12 && v.y.abs() < 1e12)
            })
            .map(|pts| {
                pts.into_iter()
                    .map(|p| clip::PointD::new(p.x, p.y))
                    .collect()
            })
            .collect();
        let rule = if self.winding() {
            clip::FillRule::NonZero
        } else {
            clip::FillRule::EvenOdd
        };
        clip::union_subjects_d(&contours, rule, 5)
    }
    fn from_polygons(polys: clip::PathsD) -> Self {
        let mut out = Self::with_rule(true);
        for poly in polys {
            out.extend_polyline(poly.into_iter().map(|p| pt(p.x, p.y)), true)
        }
        out
    }
    pub(crate) fn simplified(&self) -> Self {
        Self::from_polygons(self.region())
    }
    pub(crate) fn expanded(&self, by: f64) -> Self {
        if by == 0. {
            return self.clone();
        }
        Self::from_polygons(clip::inflate_paths_d(
            &self.region(),
            by,
            clip::JoinType::Miter,
            clip::EndType::Polygon,
            2.,
            5,
            0.05,
        ))
    }
    pub(crate) fn combine(&self, other: &Self, operation: &str) -> Self {
        let a = self.region();
        let b = other.region();
        let rule = clip::FillRule::NonZero;
        Self::from_polygons(match operation {
            "subtract" | "subtracted" => clip::difference_d(&a, &b, rule, 5),
            "intersect" | "clip_rect" => clip::intersect_d(&a, &b, rule, 5),
            "xor" | "exclude" => clip::xor_d(&a, &b, rule, 5),
            _ => clip::union_d(&a, &b, rule, 5),
        })
    }
    pub(crate) fn projected_x(
        &self,
        angle: f64,
        center: Point,
        perspective: f64,
        plane: f64,
        hinge: f64,
    ) -> Result<Self, String> {
        if perspective <= 0. {
            return Err("path perspective must be positive".into());
        }
        let (sin, cos) = (angle % 360.).to_radians().sin_cos();
        let z = plane * cos + hinge;
        if self
            .elements()
            .iter()
            .any(|e| (e.point.y - center.y) * sin + z >= perspective * (1. - 1e-9))
        {
            return Err("path projection crosses the camera plane".into());
        }
        let project = |p: Point| {
            let v = p - center;
            let scale = 1. / (1. - (v.y * sin + z) / perspective);
            center + pt(v.x, v.y * cos - plane * sin) * scale
        };
        if sin.abs() < 1e-12 {
            return Ok(self.mapped(project));
        }
        let mut out = Self::with_rule(self.winding());
        for line in self.flattened(0.05) {
            out.extend_polyline(line.into_iter().map(project), false)
        }
        Ok(out)
    }
}

impl Path {
    /// Convert a fill or an already expanded stroke. SVG closes each
    /// subpath for fill even when the last command is not Z. Leave the
    /// original centerline open so its stroke still has the authored caps.
    pub(crate) fn from_skia_fill(
        source: &tiny_skia::Path,
        transform: tiny_skia::Transform,
        winding: bool,
    ) -> Self {
        use tiny_skia::PathSegment as S;
        let map = |mut p: tiny_skia::Point| {
            transform.map_point(&mut p);
            pt(p.x as f64, p.y as f64)
        };
        let mut result = Self::with_rule(winding);
        for segment in source.segments() {
            match segment {
                S::MoveTo(p) => {
                    result.close();
                    result.move_to(map(p))
                }
                S::LineTo(p) => result.line_to(map(p)),
                S::QuadTo(a, b) => result.quad_to(map(a), map(b)),
                S::CubicTo(a, b, c) => result.cubic_to(map(a), map(b), map(c)),
                S::Close => result.close(),
            }
        }
        result.close();
        result
    }
    pub(crate) fn to_skia(&self) -> Option<tiny_skia::Path> {
        let mut out = tiny_skia::PathBuilder::new();
        for contour in self.contours() {
            if contour.len() < 2 {
                continue;
            }
            let p = contour[0].point;
            out.move_to(p.x as f32, p.y as f32);
            for (_, edge) in Edge::indexed(contour) {
                match edge {
                    Edge::Line(_, e) => out.line_to(e.x as f32, e.y as f32),
                    Edge::Curve(Cubic([_, a, b, c])) => out.cubic_to(
                        a.x as f32, a.y as f32, b.x as f32, b.y as f32, c.x as f32, c.y as f32,
                    ),
                }
            }
            if contour.last()?.point.near(p) {
                out.close()
            }
        }
        out.finish()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn holes_remain_empty_after_region_ops() {
        let mut a = Path::default();
        a.rectangle(
            Rect {
                x: 0.,
                y: 0.,
                width: 32.,
                height: 32.,
            },
            pt(0., 0.),
        );
        let mut b = Path::default();
        b.rectangle(
            Rect {
                x: 2.,
                y: 4.,
                width: 4.,
                height: 10.,
            },
            pt(0., 0.),
        );
        let cut = a.combine(&b, "subtract");
        assert!(cut.combine(&b, "intersect").is_empty());
        assert!(cut.combine(&b, "union").combine(&a, "xor").is_empty());
    }
}
