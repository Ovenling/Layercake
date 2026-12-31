//! Connector label gaps are cuts in the centerline, not fill subtraction.
//! Only split a Bézier where visibility changes, keeping its exact controls.
use super::{Cubic, Edge, Path, Point, Rect};
const PARAM_EPS: f64 = 1e-12;
const JOIN_EPS: f64 = 1e-7;

impl Cubic {
    fn roots(self, x: bool, boundary: f64, cuts: &mut Vec<f64>) {
        let [p, q, r, s] = self.coordinates(x);
        let a = s - 3. * r + 3. * q - p;
        let b = 3. * (r - 2. * q + p);
        let c = 3. * (q - p);
        let d = p - boundary;
        let value = |t: f64| ((a * t + b) * t + c) * t + d;
        let mut knots = [0., 1., 1., 1.];
        let mut n = 2;
        self.extrema(x, |t| {
            knots[n] = t;
            n += 1;
        });
        knots[..n].sort_unstable_by(f64::total_cmp);
        for pair in knots[..n].windows(2) {
            let (mut low, mut high) = (pair[0], pair[1]);
            let (f, g) = (value(low), value(high));
            if f.abs() < 1e-9 {
                cuts.push(low);
            }
            if g.abs() < 1e-9 {
                cuts.push(high);
            }
            if (f < 0.) == (g < 0.) || f == 0. || g == 0. {
                continue;
            }
            for _ in 0..48 {
                let mid = (low + high) * 0.5;
                if (value(mid) < 0.) == (f < 0.) {
                    low = mid;
                } else {
                    high = mid;
                }
            }
            cuts.push((low + high) * 0.5);
        }
    }
}

impl Edge {
    fn cuts(self, rect: Rect, cuts: &mut Vec<f64>) {
        for (x, bounds) in [
            (false, [rect.y, rect.y + rect.height]),
            (true, [rect.x, rect.x + rect.width]),
        ] {
            for bound in bounds {
                match self {
                    Self::Line(a, b) => {
                        let (start, end) = if x { (a.x, b.x) } else { (a.y, b.y) };
                        if end != start {
                            let t = (bound - start) / (end - start);
                            if t > 0. && t < 1. {
                                cuts.push(t);
                            }
                        }
                    }
                    Self::Curve(c) => c.roots(x, bound, cuts),
                }
            }
        }
    }
}

impl Path {
    // Center a single measured label at half the length. Search the two
    // halves separately, so the label stays centered even at a bend.
    pub fn label_gap(&self, width: f64, height: f64, padding: f64) -> (Self, Point) {
        let point = |t| self.sample(t, true).point;
        let center = point(0.5);
        let rect = Rect {
            x: center.x - width / 2. - padding,
            y: center.y - height / 2. - padding,
            width: width + 2. * padding,
            height: height + 2. * padding,
        };
        let boundary = |mut outside: f64| {
            let mut inside = 0.5;
            for _ in 0..40 {
                let mid = (inside + outside) / 2.;
                if rect.contains(point(mid)) {
                    inside = mid;
                } else {
                    outside = mid;
                }
            }
            inside
        };
        let mut result = self.trim(0., boundary(0.));
        result.append(&self.trim(boundary(1.), 1.));
        (result, center)
    }

    // Reveal against the uncut length. A moving reveal must not jump ahead
    // when it crosses a label, or create caps at a closed contour's origin.
    pub fn gaps(&self, boxes: &[Rect], progress: f64) -> Self {
        if progress <= 0. {
            return Self::default();
        }
        let source = self.trim(0., progress);
        if boxes.is_empty() {
            return source;
        }
        let mut out = Self::with_rule(self.0.winding);
        let mut removed = false;
        let mut cuts = Vec::new();
        let mut pieces = Vec::new();
        for contour in source.contours() {
            let origin = contour[0].point;
            let mut piece = Self::default();
            for (_, edge) in Edge::indexed(contour) {
                cuts.clear();
                cuts.extend([0., 1.]);
                for &rect in boxes {
                    edge.cuts(rect, &mut cuts);
                }
                cuts.sort_unstable_by(f64::total_cmp);
                cuts.dedup_by(|a, b| (*a - *b).abs() < PARAM_EPS);

                let mut visible = None;
                let emit = |a: f64, b: f64, piece: &mut Path| {
                    if b - a < PARAM_EPS {
                        return;
                    }
                    let from = edge.at(a);
                    if piece.is_empty() || (piece.current() - from).length() > JOIN_EPS {
                        piece.move_to(from);
                    }
                    edge.portion(a, b).append(piece);
                };
                for interval in cuts.windows(2) {
                    let middle = edge.at((interval[0] + interval[1]) * 0.5);
                    if boxes.iter().any(|rect| rect.contains(middle)) {
                        removed = true;
                        if let Some(a) = visible.take() {
                            emit(a, interval[0], &mut piece);
                        }
                        if !piece.is_empty() {
                            pieces.push(std::mem::take(&mut piece));
                        }
                    } else {
                        visible.get_or_insert(interval[0]);
                    }
                }
                if let Some(a) = visible {
                    emit(a, 1., &mut piece);
                }
            }
            if !piece.is_empty() {
                pieces.push(piece);
            }
            if pieces.len() > 1
                && (contour[contour.len() - 1].point - origin).length() < JOIN_EPS
                && (pieces[0].elements()[0].point - origin).length() < JOIN_EPS
                && (pieces[pieces.len() - 1].current() - origin).length() < JOIN_EPS
            {
                let mut last = pieces.pop().unwrap();
                let first = &pieces[0];
                last.line_to(first.elements()[0].point);
                for (_, edge) in Edge::indexed(first.elements()) {
                    edge.append(&mut last);
                }
                pieces[0] = last;
            }
            for part in pieces.drain(..) {
                out.append(&part);
            }
        }
        if removed { out } else { source }
    }
}
