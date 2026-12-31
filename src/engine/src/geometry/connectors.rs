use super::{Path, Point, Rect, pt};
use std::f64::consts::PI;

pub(crate) struct Connector<'a> {
    pub from: Point,
    pub to: Point,
    pub kind: &'a str,
    pub animation: &'a str,
    pub direction: &'a str,
    pub progress: f64,
    pub bend: f64,
    pub head_length: f64,
    pub head_width: f64,
    pub time: f64,
    pub period: f64,
    pub size: f64,
    pub spacing: f64,
    pub dash: f64,
    pub horizontal: bool,
    pub start_head: bool,
    pub end_head: bool,
}

impl Connector<'_> {
    fn shaft(&self) -> Path {
        let (from, to) = (self.from, self.to);
        let mut shaft = Path::default();
        shaft.move_to(from);
        match self.kind {
            "elbow" => {
                if self.horizontal {
                    let x = from.x + (to.x - from.x) * self.bend;
                    shaft.line_to(pt(x, from.y));
                    shaft.line_to(pt(x, to.y));
                } else {
                    let y = from.y + (to.y - from.y) * self.bend;
                    shaft.line_to(pt(from.x, y));
                    shaft.line_to(pt(to.x, y));
                }
                shaft.line_to(to);
            }
            "curve" => {
                let d = (to - from) * self.bend;
                let control = if self.horizontal {
                    pt(d.x, 0.)
                } else {
                    pt(0., d.y)
                };
                shaft.cubic_to(from + control, to - control, to);
            }
            _ => shaft.line_to(to),
        }
        shaft.trim(0., self.progress)
    }

    pub fn build(&self, shaft: &mut Path, arrow: &mut Path, flow: &mut Path) -> bool {
        if self.progress == 0. || self.from.near(self.to) {
            return true;
        }
        *shaft = self.shaft();
        let length = shaft.length();
        if length <= 0. {
            return true;
        }
        let size = self.head_length.min(length);
        if size > 0. && self.head_width > 0. {
            let half = self.head_width * 0.5 * (size / self.head_length);
            let mut head = |at: f64, reverse: bool| {
                let sample = shaft.sample(at, true);
                let angle = sample.heading() * PI / 180. + if reverse { PI } else { 0. };
                let direction = pt(angle.cos(), angle.sin());
                let base = sample.point - direction * size;
                let normal = pt(-direction.y, direction.x) * half;
                arrow.polyline(&[base + normal, sample.point, base - normal], false);
            };
            if self.start_head {
                head(0., true);
            }
            if self.end_head {
                head(1., false);
            }
        }
        let animation = self.animation;
        if animation == "none" {
            return true;
        }
        let direction = self.direction;
        let cycles = self.time / self.period;
        let phase = cycles - cycles.floor();
        let travel = if matches!(direction, "center-out" | "center-in") {
            length / 2.
        } else {
            length
        };
        if animation == "dashes" && travel / self.spacing > 4096. {
            return false;
        }
        let mut branch = |origin: f64, sign: f64| {
            if animation == "dashes" {
                // Clip partial dashes at each branch endpoint. Never wrap
                // through the other end or connect the two center branches.
                let mut start = phase * self.spacing - self.spacing;
                while start < travel {
                    let lo = 0_f64.max(start);
                    let hi = travel.min(start + self.dash);
                    if hi > lo {
                        let a = (origin + sign * lo) / length;
                        let b = (origin + sign * hi) / length;
                        flow.append(&shaft.trim(a.min(b), a.max(b)));
                    }
                    start += self.spacing;
                }
                return;
            }
            let sample = shaft.sample_distance(origin + sign * phase * travel, true);
            let p = sample.point;
            let angle = sample.heading() * PI / 180.;
            let half = self.size / 2.;
            let a = pt(angle.cos(), angle.sin()) * half;
            let n = pt(-a.y, a.x);
            match animation {
                "circle" => flow.ellipse(Rect {
                    x: p.x - half,
                    y: p.y - half,
                    width: self.size,
                    height: self.size,
                }),
                "rectangle" => flow.polyline(&[p + a + n, p - a + n, p - a - n, p + a - n], true),
                _ => flow.polyline(&[p + a, p + n, p - a, p - n], true),
            }
        };
        match direction {
            "forward" => branch(0., 1.),
            "reverse" => branch(length, -1.),
            "center-out" => {
                branch(length / 2., -1.);
                branch(length / 2., 1.);
            }
            _ => {
                branch(0., 1.);
                branch(length, -1.);
            }
        }
        true
    }
}
