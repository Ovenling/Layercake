use super::{Cubic, Edge, MOVE, Path, Point, Rect, curve::Bounds};

// Preserve Layercake's existing distance parameterization. The sum of a
// cubic's control polygon is an upper bound and its chord a lower bound.
// Stop per piece, in authoring units, independently of the rendering scale.
const TOLERANCE: f64 = 0.01;

impl Cubic {
    fn measure(self, depth: u8, sum: &mut f64) {
        let [a, b, c, d] = self.0;
        let polygon = (b - a).length() + (c - b).length() + (d - c).length();
        if depth == 0 || !polygon.is_finite() || polygon - (d - a).length() <= TOLERANCE {
            *sum += polygon;
            return;
        }
        let (left, right) = self.split(0.5);
        // Accumulate in traversal order. Grouping the two halves changes
        // the rounding at exact joins, including opposite ellipse poles.
        left.measure(depth - 1, sum);
        right.measure(depth - 1, sum);
    }

    fn length(self) -> f64 {
        // Bound work even for user-supplied coordinates many orders of
        // magnitude larger than a canvas.
        let mut length = 0.;
        self.measure(14, &mut length);
        length
    }

    fn parameter(self, distance: f64, length: f64) -> f64 {
        if distance <= 0. {
            return 0.;
        }
        if distance >= length {
            return 1.;
        }
        // An overshoot restarts the search in the smaller prefix. Using
        // the same sequence of trial parameters keeps motion and trims in
        // sync with old scenes even on very short curves.
        let (mut lo, mut hi, mut t) = (0., 1., 0.5);
        for i in 0..256 {
            let prefix = self.split(t).0.length();
            if (prefix - distance).abs() < TOLERANCE {
                return t;
            }
            if prefix > distance {
                hi = t;
                if i < 192 {
                    t *= 0.5;
                    continue;
                }
            } else {
                lo = t;
            }
            t = (lo + hi) * 0.5;
        }
        t
    }
}

impl Edge {
    fn length(self) -> f64 {
        match self {
            Self::Line(a, b) => (b - a).length(),
            Self::Curve(c) => c.length(),
        }
    }

    fn parameter(self, distance: f64, length: f64) -> f64 {
        match self {
            Self::Line(..) => (distance / length).clamp(0., 1.),
            Self::Curve(c) => c.parameter(distance, length),
        }
    }
}

#[derive(Debug)]
struct Measure {
    index: usize,
    end: f64,
}

#[derive(Debug, Default)]
pub(super) struct Metrics {
    edges: Vec<Measure>,
    length: f64,
}

impl Metrics {
    fn new(path: &Path) -> Self {
        let mut result = Self::default();
        for (index, edge) in Edge::indexed(path.elements()) {
            let next = result.length + edge.length();
            if next > result.length {
                result.edges.push(Measure { index, end: next });
            }
            result.length = next;
        }
        result
    }

    fn start(&self, i: usize) -> f64 {
        if i == 0 { 0. } else { self.edges[i - 1].end }
    }
}

#[derive(Default, Clone, Copy, Debug)]
pub(crate) struct Sample {
    pub point: Point,
    pub rotation: f64,
}

impl Sample {
    // Text and connector transforms historically used a clockwise angle
    // in (-360, 0]. Lua exposes its principal value instead.
    pub fn heading(self) -> f64 {
        if self.rotation > 0. {
            self.rotation - 360.
        } else {
            self.rotation
        }
    }
}

impl Path {
    fn metrics(&self) -> &Metrics {
        self.0.metrics.get_or_init(|| Metrics::new(self))
    }

    pub fn length(&self) -> f64 {
        self.metrics().length
    }

    pub fn bounds(&self) -> Rect {
        *self.0.bounds.get_or_init(|| self.compute_bounds())
    }

    fn compute_bounds(&self) -> Rect {
        let mut bounds = Bounds::default();
        for e in self.elements().iter().filter(|e| e.kind == MOVE) {
            bounds.include(e.point);
        }
        for (_, edge) in Edge::indexed(self.elements()) {
            bounds.include(edge.end());
            if let Edge::Curve(c) = edge {
                for x in [false, true] {
                    c.extrema(x, |t| bounds.include(c.at(t)));
                }
            }
        }
        bounds.rect()
    }

    pub fn sample(&self, progress: f64, constant_speed: bool) -> Sample {
        let m = self.metrics();
        self.sample_distance(progress.clamp(0., 1.) * m.length, constant_speed)
    }

    pub fn sample_distance(&self, distance: f64, constant_speed: bool) -> Sample {
        let m = self.metrics();
        if m.edges.is_empty() || !m.length.is_finite() || !distance.is_finite() {
            return Sample {
                point: self.current(),
                rotation: 0.,
            };
        }
        let distance = distance.clamp(0., m.length);
        // At an exact join, use the incoming tangent. A move has no length.
        let i = m.edges.partition_point(|e| e.end < distance);
        let measure = &m.edges[i];
        let edge = Edge::read(self.elements(), measure.index);
        let start = m.start(i);
        let span = measure.end - start;
        let t = if constant_speed && matches!(edge, Edge::Curve(_)) {
            let parameter = edge.parameter(distance - start, span);
            // Preserve the normalized percentage round trip used by
            // existing motion tracks before evaluating a local curve.
            let fraction = (start + span * parameter) / m.length;
            ((fraction * m.length - start) / span).clamp(0., 1.)
        } else {
            (distance - start) / span
        };
        let curve = edge.as_cubic();
        let tangent = curve.derivative(t);
        let mut angle = if tangent == Point::default() {
            0.
        } else {
            tangent.y.atan2(tangent.x).to_degrees()
        };
        if angle > 0. {
            angle -= 360.;
        }
        if angle < -180. {
            angle += 360.;
        }
        Sample {
            point: curve.sample(t),
            rotation: angle,
        }
    }

    // Cut by arc length, retaining cubic segments and explicit pen lifts.
    // Start on the outgoing edge if the cut falls exactly on a join.
    pub fn trim(&self, start: f64, end: f64) -> Self {
        if start <= 0. && end >= 1. {
            return self.clone();
        }
        let m = self.metrics();
        let low = start.clamp(0., 1.) * m.length;
        let high = end.clamp(0., 1.) * m.length;
        let mut out = Self::with_rule(self.0.winding);
        if !low.is_finite() || !high.is_finite() || high <= low {
            return out;
        }
        let first = m.edges.partition_point(|e| e.end <= low);
        let mut next = None;
        for i in first..m.edges.len() {
            let e = &m.edges[i];
            let begin = m.start(i);
            if begin >= high {
                break;
            }
            let edge = Edge::read(self.elements(), e.index);
            let length = e.end - begin;
            let a = edge.parameter(low - begin, length);
            let b = edge.parameter(high - begin, length);
            if b <= a {
                continue;
            }
            let piece = edge.portion(a, b);
            if next != Some(e.index) {
                out.move_to(piece.start());
            }
            piece.append(&mut out);
            next = Some(e.index + if matches!(edge, Edge::Curve(_)) { 3 } else { 1 });
        }
        out
    }
}

// Lua accepts normalized fractions and percentage values. A wrapped cut
// yields two intervals. Their fill union is a backend Boolean operation.
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) struct Trim {
    pub start: f64,
    pub end: f64,
}

impl Trim {
    pub fn new(start: f64, end: f64, offset: f64) -> Self {
        let fraction = |v: f64| (if v.abs() > 1. { v / 100. } else { v }).clamp(0., 1.);
        let (start, end) = (fraction(start), fraction(end));
        if (end - start).abs() >= 1. - 1e-6 {
            return Self { start: 0., end: 1. };
        }
        let start = (start + offset).rem_euclid(1.);
        let end = (end + offset).rem_euclid(1.);
        if (start - end).abs() * 1e12 <= 1. + start.min(end) {
            return Self { start: 0., end: 0. };
        }
        Self { start, end }
    }
}
