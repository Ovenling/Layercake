use super::{CURVE, Element, LINE, Path, Point, pt};

#[derive(Clone, Copy, Debug)]
pub(super) struct Cubic(pub [Point; 4]);

#[derive(Clone, Copy, Debug)]
pub(super) enum Edge {
    Line(Point, Point),
    Curve(Cubic),
}

impl Cubic {
    pub fn at(self, t: f64) -> Point {
        let [a, b, c, d] = self.0;
        let u = 1. - t;
        a * (u * u * u) + b * (3. * u * u * t) + c * (3. * u * t * t) + d * (t * t * t)
    }

    pub fn derivative(self, t: f64) -> Point {
        let [a, b, c, d] = self.0;
        (d - c * 3. + b * 3. - a) * (3. * t * t) + (a - b * 2. + c) * (6. * t) + (b - a) * 3.
    }

    pub fn sample(self, t: f64) -> Point {
        // The de Casteljau point at the split is also the endpoint of
        // the trimmed prefix. Use this evaluation order for sampled poses.
        let (Self([_, _, _, point]), _) = self.split(t);
        point
    }

    pub fn split(self, t: f64) -> (Self, Self) {
        let [a, b, c, d] = self.0;
        let ab = a.mix(b, t);
        let bc = b.mix(c, t);
        let cd = c.mix(d, t);
        let left = ab.mix(bc, t);
        let right = bc.mix(cd, t);
        let middle = left.mix(right, t);
        (Self([a, ab, left, middle]), Self([middle, right, cd, d]))
    }

    pub fn portion(self, start: f64, end: f64) -> Self {
        let part = if end < 1. { self.split(end).0 } else { self };
        if start > 0. {
            part.split(start / end).1
        } else {
            part
        }
    }

    pub fn coordinates(self, x: bool) -> [f64; 4] {
        self.0.map(|p| if x { p.x } else { p.y })
    }

    // Derivative roots divide the cubic into monotone intervals. They are
    // also the only interior candidates for tight axis-aligned bounds.
    pub fn extrema(self, x: bool, mut emit: impl FnMut(f64)) {
        let [p, q, r, s] = self.coordinates(x);
        let a = s - 3. * r + 3. * q - p;
        let b = 2. * (r - 2. * q + p);
        let c = q - p;
        let mut accept = |t: f64| {
            if t > 0. && t < 1. {
                emit(t);
            }
        };
        if a.abs() <= f64::EPSILON * b.abs() {
            if b != 0. {
                accept(-c / b);
            }
        } else {
            let disc = b * b - 4. * a * c;
            if disc >= 0. {
                // Avoid subtracting two nearly equal numbers at a shallow turn.
                let numerator = -0.5 * (b + disc.sqrt().copysign(b));
                accept(numerator / a);
                if numerator != 0. {
                    accept(c / numerator);
                }
            }
        }
    }
}

impl Edge {
    // The element stream is validated once at import. An edge's preceding
    // endpoint is the last data point, a line endpoint, or a move.
    pub fn read(elements: &[Element], i: usize) -> Self {
        let a = elements[i - 1].point;
        let b = elements[i].point;
        if elements[i].kind == CURVE {
            Self::Curve(Cubic([a, b, elements[i + 1].point, elements[i + 2].point]))
        } else {
            Self::Line(a, b)
        }
    }

    pub fn indexed(elements: &[Element]) -> impl Iterator<Item = (usize, Self)> + '_ {
        elements
            .iter()
            .enumerate()
            .filter(|(_, e)| matches!(e.kind, LINE | CURVE))
            .map(move |(i, _)| (i, Self::read(elements, i)))
    }

    pub fn start(self) -> Point {
        match self {
            Self::Line(a, _) => a,
            Self::Curve(c) => c.0[0],
        }
    }

    pub fn end(self) -> Point {
        match self {
            Self::Line(_, b) => b,
            Self::Curve(c) => c.0[3],
        }
    }

    pub fn at(self, t: f64) -> Point {
        match self {
            Self::Line(a, b) => a.mix(b, t),
            Self::Curve(c) => c.at(t),
        }
    }

    pub fn as_cubic(self) -> Cubic {
        match self {
            Self::Curve(c) => c,
            Self::Line(a, b) => {
                let delta = b - a;
                let third = pt(delta.x / 3., delta.y / 3.);
                Cubic([a, a + third, a + third * 2., b])
            }
        }
    }

    pub fn portion(self, a: f64, b: f64) -> Self {
        match self {
            Self::Line(..) => Self::Line(self.at(a), self.at(b)),
            Self::Curve(c) => Self::Curve(c.portion(a, b)),
        }
    }

    pub fn append(self, out: &mut Path) {
        match self {
            Self::Line(_, end) => out.line_to(end),
            Self::Curve(Cubic([_, b, c, d])) => out.cubic_to(b, c, d),
        }
    }
}

#[derive(Default)]
pub(super) struct Bounds(Option<(Point, Point)>);
impl Bounds {
    pub fn include(&mut self, p: Point) {
        let (min, max) = self.0.get_or_insert((p, p));
        *min = pt(min.x.min(p.x), min.y.min(p.y));
        *max = pt(max.x.max(p.x), max.y.max(p.y));
    }

    pub fn rect(self) -> super::Rect {
        let (min, max) = self.0.unwrap_or_default();
        super::Rect {
            x: min.x,
            y: min.y,
            width: max.x - min.x,
            height: max.y - min.y,
        }
    }
}
