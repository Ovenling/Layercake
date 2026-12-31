//! SVG path data, not an XML document. Consume one argument group at a time
//! so implicit repetitions, adjacent signed numbers and compact arc flags do
//! not require a token list.
use super::{Path, Point, Storage, pt};
use std::f64::consts::{FRAC_PI_2, TAU};

struct Reader<'a> {
    input: &'a [u8],
    first: bool,
}

impl Reader<'_> {
    fn skip_space(&mut self) {
        while self.input.first().is_some_and(u8::is_ascii_whitespace) {
            self.input = &self.input[1..];
        }
    }

    fn separator(&mut self) {
        self.skip_space();
        if !self.first
            && let Some(rest) = self.input.strip_prefix(b",")
        {
            self.input = rest;
            self.skip_space();
        }
        self.first = false;
    }

    fn take(&mut self, bytes: &[u8]) -> bool {
        if self.input.first().is_some_and(|b| bytes.contains(b)) {
            self.input = &self.input[1..];
            true
        } else {
            false
        }
    }

    fn digits(&mut self, value: &mut u64) -> usize {
        let before = self.input.len();
        while let Some(&digit @ b'0'..=b'9') = self.input.first() {
            // Only short decimal runs consume this accumulator. Longer
            // inputs use the standard library conversion below.
            *value = value.wrapping_mul(10).wrapping_add(u64::from(digit - b'0'));
            self.input = &self.input[1..];
        }
        before - self.input.len()
    }

    fn number(&mut self) -> Option<f64> {
        self.separator();
        let start = self.input;
        let negative = start.first() == Some(&b'-');
        self.take(b"+-");
        let mut value = 0;
        let whole = self.digits(&mut value);
        let decimals = if self.take(b".") {
            self.digits(&mut value)
        } else {
            0
        };
        if whole + decimals == 0 {
            return None;
        }
        if self.take(b"eE") {
            self.take(b"+-");
            if self.digits(&mut 0) == 0 {
                return None;
            }
        } else if whole + decimals <= 15 {
            // Both integers fit exactly in the f64 significand. One
            // division yields the correctly rounded value with no re-scan.
            let mut n = value as f64;
            if decimals != 0 {
                n /= 10_u64.pow(decimals as u32) as f64;
            }
            return Some(if negative { -n } else { n });
        }
        let number = std::str::from_utf8(&start[..start.len() - self.input.len()]).ok()?;
        number.parse().ok().filter(|v: &f64| v.is_finite())
    }

    fn flag(&mut self) -> Option<bool> {
        self.separator();
        let value = *self.input.first()?;
        self.take(b"01").then_some(value == b'1')
    }

    fn pair(&mut self, offset: Point) -> Option<Point> {
        let point = pt(self.number()?, self.number()?) + offset;
        point.finite().then_some(point)
    }

    fn parse(&mut self, path: &mut Storage) -> Option<()> {
        let mut repeat = 0;
        let mut previous = 0;
        let mut control = Point::default();
        loop {
            self.skip_space();
            let Some(&next) = self.input.first() else {
                return Some(());
            };
            let command = if next.is_ascii_alphabetic() {
                self.input = &self.input[1..];
                self.first = true;
                next
            } else {
                repeat
            };
            let relative = command.is_ascii_lowercase();
            let kind = command.to_ascii_uppercase();
            if previous == 0 && kind != b'M' {
                return None;
            }
            let current = path.current();
            let base = if relative { current } else { Point::default() };
            repeat = command;
            match kind {
                b'M' => {
                    path.move_to(self.pair(base)?);
                    repeat = if relative { b'l' } else { b'L' };
                }
                b'L' => path.line_to(self.pair(base)?),
                b'H' => path.line_to(pt(base.x + self.number()?, current.y)),
                b'V' => path.line_to(pt(current.x, base.y + self.number()?)),
                b'C' | b'S' => {
                    let first = if kind == b'C' {
                        self.pair(base)?
                    } else if matches!(previous, b'C' | b'S') {
                        current * 2. - control
                    } else {
                        current
                    };
                    control = self.pair(base)?;
                    path.cubic_to(first, control, self.pair(base)?);
                }
                b'Q' | b'T' => {
                    control = if kind == b'Q' {
                        self.pair(base)?
                    } else if matches!(previous, b'Q' | b'T') {
                        current * 2. - control
                    } else {
                        current
                    };
                    path.quad_to(control, self.pair(base)?);
                }
                b'A' => {
                    let radii = pt(self.number()?.abs(), self.number()?.abs());
                    let angle = self.number()?;
                    let large = self.flag()?;
                    let sweep = self.flag()?;
                    arc(path, radii, angle, large, sweep, self.pair(base)?)?;
                }
                b'Z' => {
                    path.close();
                    repeat = 0;
                }
                _ => return None,
            }
            previous = kind;
        }
    }
}

impl Path {
    // Authoring helpers reject an invalid string. The compositor can display
    // the complete prefix when the user is still editing the next command.
    pub fn svg(data: &str) -> Result<Self, Self> {
        let mut path = Path::default();
        let storage = path.edit();
        storage.elements.reserve((data.len() / 3).min(1024));
        let valid = Reader {
            input: data.as_bytes(),
            first: true,
        }
        .parse(storage)
        .is_some();
        if !path.elements().iter().all(|e| e.point.finite()) {
            return Err(Self::default());
        }
        if valid { Ok(path) } else { Err(path) }
    }
}

// Convert endpoint form to the center of the ellipse in its own coordinate
// system, then approximate each quarter turn by one cubic.
fn arc(
    path: &mut Storage,
    radii: Point,
    degrees: f64,
    large: bool,
    sweep: bool,
    end: Point,
) -> Option<()> {
    let start = path.current();
    if start == end {
        return Some(());
    }
    let (mut rx, mut ry) = (radii.x, radii.y);
    if rx == 0. || ry == 0. {
        path.line_to(end);
        return Some(());
    }
    let (sin, cos) = (degrees % 360.).to_radians().sin_cos();
    let half = (start - end) * 0.5;
    let x = cos * half.x + sin * half.y;
    let y = -sin * half.x + cos * half.y;
    let norm2 = pt(x / rx, y / ry).squared();
    let scale = norm2.sqrt();
    if !scale.is_finite() || scale == 0. {
        return None;
    }
    let factor = if scale >= 1. {
        rx *= scale;
        ry *= scale;
        0.
    } else {
        let sign = if large == sweep { -1. } else { 1. };
        sign * ((1. - norm2) / norm2).sqrt()
    };
    let cx = factor * rx * y / ry;
    let cy = -factor * ry * x / rx;
    let center = (start + end) * 0.5 + pt(cos * cx - sin * cy, sin * cx + cos * cy);
    let a = pt((x - cx) / rx, (y - cy) / ry);
    let b = pt((-x - cx) / rx, (-y - cy) / ry);
    let initial = a.y.atan2(a.x);
    let mut span = (a.x * b.y - a.y * b.x).atan2(a.x * b.x + a.y * b.y);
    if !sweep && span > 0. {
        span -= TAU;
    } else if sweep && span < 0. {
        span += TAU;
    }
    if !center.finite() || !span.is_finite() {
        return None;
    }
    // Existing artwork rounds radii and endpoints to a few decimal places.
    // Allow one milliradian of drift per quarter turn to keep the same
    // number of handles during morphs and at stroke joins.
    let count = (span.abs() / (FRAC_PI_2 + 0.001)).ceil().clamp(1., 4.) as usize;
    let step = span / count as f64;
    let handle = (4. / 3.) * (step * 0.25).tan();
    let matrix = |x, y| pt(rx * cos * x - ry * sin * y, rx * sin * x + ry * cos * y);
    let mut control = start + matrix(-initial.sin(), initial.cos()) * handle;
    for i in 1..=count {
        let (s, c) = (initial + i as f64 * step).sin_cos();
        let to = if i == count {
            end
        } else {
            center + matrix(c, s)
        };
        let offset = matrix(-s, c) * handle;
        path.cubic_to(control, to - offset, to);
        control = to + offset;
    }
    Some(())
}
