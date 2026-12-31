//! Round the outside of a block of text after joining its rows. A narrow
//! horizontal step joins two partial arcs of the requested radius. Reducing
//! both radii to half the step width would leave a notch in the background.
use super::{Path, Point};

#[derive(Clone, Copy)]
struct Corner {
    start: Point,
    first: Point,
    second: Point,
    end: Point,
}
impl Path {
    pub(crate) fn rounded_background(&self, radius: f64) -> Self {
        let joined = self.simplified();
        if radius <= 0. || !radius.is_finite() {
            return joined;
        }
        let mut path = Self::with_rule(true);
        for mut points in joined.flattened(0.025) {
            if points.first() == points.last() {
                points.pop();
            }
            if points.len() < 3 {
                continue;
            }
            let n = points.len();
            let collinear = |i: usize| {
                let a = points[i] - points[(i + n - 1) % n];
                let b = points[(i + 1) % n] - points[i];
                (a.x * b.y - a.y * b.x).abs() < 1e-8
            };
            let vertices: Vec<_> = (0..n)
                .filter(|&i| !collinear(i))
                .map(|i| points[i])
                .collect();
            let n = vertices.len();
            if n < 3 {
                continue;
            }
            let v = |i: usize| vertices[i % n];
            let mut corners: Vec<_> = (0..n)
                .map(|i| {
                    let a = v(i + n - 1) - v(i);
                    let b = v(i + 1) - v(i);
                    let r = radius.min(0.5 * a.length()).min(0.5 * b.length());
                    let start = v(i) + a * (r / a.length());
                    let end = v(i) + b * (r / b.length());
                    let tangent = 0.552_284_749_830_793_6;
                    Corner {
                        start,
                        end,
                        first: start.mix(v(i), tangent),
                        second: end.mix(v(i), tangent),
                    }
                })
                .collect();
            for i in 0..n {
                let j = (i + 1) % n;
                let incoming = v(i) - v(i + n - 1);
                let outgoing = v(j + 1) - v(j);
                let step = v(j) - v(i);
                if step.y.abs() > 1e-8
                    || incoming.x.abs() > 1e-8
                    || outgoing.x.abs() > 1e-8
                    || incoming.y * outgoing.y <= 0.
                {
                    continue;
                }
                let width = step.x.abs();
                let r = radius.min(incoming.y.abs() / 2.).min(outgoing.y.abs() / 2.);
                if width <= 1e-8 || width >= 2. * r {
                    continue;
                }
                let vert = incoming * (1. / incoming.y.abs());
                let horizontal = step * (1. / width);
                let cos = (1. - width / (2. * r)).clamp(0., 1.);
                let angle = cos.acos();
                let height = (r * width - width * width * 0.25).sqrt();
                let distance = (4. / 3.) * r * (angle * 0.25).tan();
                let middle = v(i).mix(v(j), 0.5);
                let tangent = (vert * cos + horizontal * angle.sin()) * distance;
                let start = v(i) - vert * height;
                let end = v(j) + vert * height;
                corners[i] = Corner {
                    start,
                    first: start + vert * distance,
                    second: middle - tangent,
                    end: middle,
                };
                corners[j] = Corner {
                    start: middle,
                    first: middle + tangent,
                    second: end - vert * distance,
                    end,
                };
            }
            path.move_to(corners[0].start);
            for (i, c) in corners.iter().enumerate() {
                path.cubic_to(c.first, c.second, c.end);
                path.line_to(corners[(i + 1) % n].start);
            }
            path.close();
        }
        path
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::geometry::{CURVE, Rect};
    #[test]
    fn short_steps_keep_the_configured_radius() {
        let mut p = Path::with_rule(true);
        for (x, y) in [(0., 0.), (2., 60.)] {
            p.rectangle(
                Rect {
                    x,
                    y,
                    width: 120. - x * 2.,
                    height: 60.,
                },
                Point::default(),
            )
        }
        let rounded = p.rounded_background(16.);
        let elements = rounded.elements();
        assert_eq!(elements.iter().filter(|e| e.kind == CURVE).count(), 8);
        // A two-pixel step joins two arcs at a vertical distance sqrt(31).
        assert!(
            elements
                .iter()
                .any(|e| ((e.point.y - 60.).abs() - 31f64.sqrt()).abs() < 1e-6)
        );
    }
}
