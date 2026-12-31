//! Seeded freehand annotations. The Lua API exposes SVG text, including
//! quadratic corner commands, at nine significant digits.
use super::*;
use crate::geometry::{Point, pt};
use particles::{append, random, seed, unit_random};
use std::{f64::consts::PI, fmt::Write};

const OVERFLOW: &str = "hand-drawn geometry exceeds the finite numeric range";

fn span(delta: Point) -> Result<f64> {
    let value = (delta.x * delta.x + delta.y * delta.y).sqrt();
    if value.is_finite() {
        Ok(value)
    } else {
        Err(OVERFLOW.into())
    }
}

// Match the historical %g representation, including its switch to
// scientific notation after rounding, independent of the process locale.
fn decimal(out: &mut String, scratch: &mut String, value: f64) -> Result<()> {
    if !value.is_finite() {
        return Err(OVERFLOW.into());
    }
    if value.is_sign_negative() {
        out.push('-');
    }
    if value == 0. {
        out.push('0');
        return Ok(());
    }
    scratch.clear();
    write!(scratch, "{:.8e}", value.abs()).unwrap();
    let (mantissa, exponent) = scratch.split_once('e').unwrap();
    let exponent = exponent.parse::<i32>().unwrap();
    if !(-4..9).contains(&exponent) {
        out.push_str(mantissa.trim_end_matches('0').trim_end_matches('.'));
        write!(out, "e{exponent:+03}").unwrap();
    } else {
        scratch.remove(1);
        let digits = scratch[..9].trim_end_matches('0');
        if exponent < 0 {
            out.push_str("0.");
            out.extend(std::iter::repeat_n('0', (-1 - exponent) as usize));
            out.push_str(digits);
        } else {
            let place = exponent as usize + 1;
            if digits.len() <= place {
                out.push_str(&scratch[..place]);
            } else {
                out.push_str(&digits[..place]);
                out.push('.');
                out.push_str(&digits[place..]);
            }
        }
    }
    Ok(())
}

struct Pen {
    hash: u32,
    rough: f64,
    svg: String,
    number: String,
}

impl Pen {
    fn signed(&self, key: &str) -> f64 {
        random(self.hash, key, [-1., 1.])
    }

    fn noise(&self, key: u32, position: f64, period: i64) -> f64 {
        let index = position.floor();
        let t = position - index;
        let value = |offset: i64| {
            // Lua uses signed wrapping integer arithmetic when the knot
            // fits, including the two neighbors of a periodic seam.
            let digits = if (i64::MIN as f64..-(i64::MIN as f64)).contains(&index) {
                let k = (index as i64).wrapping_add(offset);
                (if period > 0 { k.rem_euclid(period) } else { k }).to_string()
            } else {
                let scientific = format!("{:.13e}", index + offset as f64);
                let (m, e) = scientific.split_once('e').unwrap();
                format!("{}e+{e}", m.trim_end_matches('0').trim_end_matches('.'))
            };
            2. * unit_random(self.hash, append(key, digits.as_bytes())) - 1.
        };
        let [a, b, c, d] = [-1, 0, 1, 2].map(value);
        0.5 * (2. * b
            + (-a + c) * t
            + (2. * a - 5. * b + 4. * c - d) * t * t
            + (-a + 3. * b - 3. * c + d) * t * t * t)
    }

    fn command(&mut self, op: char, points: &[Point]) -> Result<()> {
        if !self.svg.is_empty() {
            self.svg.push(' ');
        }
        self.svg.push(op);
        for p in points {
            for value in [p.x, p.y] {
                self.svg.push(' ');
                decimal(&mut self.svg, &mut self.number, value)?;
            }
        }
        Ok(())
    }

    fn curve(&mut self, points: &[Point], closed: bool) -> Result<()> {
        let n = points.len();
        let count = if closed { n } else { n - 1 };
        for i in 0..count {
            let a = points[if closed {
                (i + n - 1) % n
            } else {
                i.saturating_sub(1)
            }];
            let b = points[i];
            let c = points[(i + 1) % n];
            let d = points[if closed {
                (i + 2) % n
            } else {
                (i + 2).min(n - 1)
            }];
            let sixth = |p: Point| pt(p.x / 6., p.y / 6.);
            self.command('C', &[b + sixth(c - a), c - sixth(d - b), c])?;
        }
        Ok(())
    }

    fn segment(&mut self, a: Point, b: Point, key: &str) -> Result<()> {
        let delta = b - a;
        let length = span(delta)?;
        if length < 0.001 {
            return Ok(());
        }
        let steps = (length / 5.).ceil().clamp(4., 256.) as usize;
        let amount = self.rough.min(length / 12.);
        let bend = self.signed(&format!("{key}:bend")) * 0.35;
        let wrist = seed(format!("{key}:wrist:").as_bytes());
        let drift = seed(format!("{key}:drift:").as_bytes());
        let mut points = Vec::with_capacity(steps + 1);
        points.push(a);
        for i in 1..steps {
            let t = i as f64 / steps as f64;
            let d = t * length;
            let offset = amount
                * (PI * t).sin()
                * (bend
                    + 0.65 * self.noise(wrist, d / 18., 0)
                    + 0.12 * self.noise(drift, d / 54., 0));
            points.push(a + delta * t + pt(-delta.y / length, delta.x / length) * offset);
        }
        points.push(b);
        self.curve(&points, false)
    }

    fn line(&mut self, points: &[Point], key: &str) -> Result<()> {
        self.command('M', &points[..1])?;
        for (i, edge) in points.windows(2).enumerate() {
            self.segment(edge[0], edge[1], &format!("{key}:{}", i + 2))?;
        }
        Ok(())
    }

    fn ellipse(&mut self, w: f64, h: f64) -> Result<()> {
        let circumference = PI
            * (3. * (w / 2. + h / 2.) - ((3. * w / 2. + h / 2.) * (w / 2. + 3. * h / 2.)).sqrt());
        if !circumference.is_finite() {
            return Err(OVERFLOW.into());
        }
        let count = (circumference / 5.).ceil().clamp(32., 512.) as usize;
        let knots = (circumference / 24.).ceil().clamp(8., 128.) as i64;
        let amount = self.rough.min(w.min(h) / 6.);
        let cx = w / 2. + amount * 0.12 * self.signed("ellipse:center-x");
        let cy = h / 2. + amount * 0.12 * self.signed("ellipse:center-y");
        let rx = w / 2. + amount * 0.22 * self.signed("ellipse:width");
        let ry = h / 2. + amount * 0.22 * self.signed("ellipse:height");
        let skew = amount * 0.28 * self.signed("ellipse:slant");
        let key = seed(b"ellipse:hand:");
        let points: Vec<_> = (0..count)
            .map(|i| {
                let t = i as f64 / count as f64;
                let angle = t * 2. * PI;
                let offset = amount * 0.55 * self.noise(key, t * knots as f64, knots);
                pt(
                    cx + (rx + offset) * angle.cos() + skew * angle.sin(),
                    cy + (ry + offset) * angle.sin(),
                )
            })
            .collect();
        self.command('M', &points[..1])?;
        self.curve(&points, true)?;
        self.command('Z', &[])
    }

    fn highlight(&mut self, w: f64, h: f64, radius: f64, key: &str) -> Result<()> {
        let mut corners = [pt(0., 0.), pt(w, 0.), pt(w, h), pt(0., h)];
        let amount = (self.rough * 2.6).min(w.min(h) * 0.12);
        for (i, p) in corners.iter_mut().enumerate() {
            let key = format!("{key}:corner:{}", i + 1);
            p.x += amount * self.signed(&format!("{key}:x"));
            p.y += amount * self.signed(&format!("{key}:y"));
        }
        let radius = radius.min(w / 2.).min(h / 2.);
        let inset = |p: Point, q: Point| -> Result<Point> {
            let d = q - p;
            let length = span(d)?;
            let unit = length.max(0.001);
            Ok(p + pt(d.x / unit, d.y / unit) * radius.min(length / 2.))
        };
        let mut after = inset(corners[0], corners[1])?;
        self.command('M', &[after])?;
        for i in 0..4 {
            let next = corners[(i + 1) % 4];
            self.segment(after, inset(next, corners[i])?, &format!("edge:{}", i + 1))?;
            after = inset(next, corners[(i + 2) % 4])?;
            if radius > 0. {
                self.command('Q', &[next, after])?;
            }
        }
        self.command('Z', &[])
    }
}

pub(super) fn call(l: &Stack<'_>, _: Op) -> Result<i32> {
    if l.kind(1) != STRING || l.kind(5) != STRING {
        return Err("hand-drawn kind and seed must be strings".into());
    }
    let kind = l.string(1).text();
    let (w, h, rough) = (l.finite(2)?, l.finite(3)?, l.finite(4)?);
    let (head, radius, label_h) = (l.finite(6)?, l.finite(7)?, l.finite(8)?);
    let invalid = match kind {
        "circle" => w != h || w == 0.,
        "ellipse" | "highlight" => w == 0. || h == 0.,
        "arrow" | "callout" => w == 0. && h == 0.,
        _ => return Err("unknown annotation kind".into()),
    };
    if invalid || w < 0. || h < 0. {
        return Err("invalid annotation dimensions".into());
    }
    if !(0.0..=12.).contains(&rough) {
        return Err("annotation roughness is out of range".into());
    }
    if !(0.001..=128.).contains(&head) {
        return Err("annotation head size is out of range".into());
    }
    if radius < 0. {
        return Err("annotation radius must be non-negative".into());
    }
    if label_h < 0.001 {
        return Err("annotation label height must be positive".into());
    }
    let mut pen = Pen {
        hash: math::avalanche(seed(l.string(5).slice())),
        rough,
        svg: String::new(),
        number: String::new(),
    };
    match kind {
        "circle" | "ellipse" => pen.ellipse(w, h)?,
        "highlight" => {
            // Lua's original dimension strings distinguish 80 from 80.0.
            l.duplicate(2);
            l.duplicate(3);
            let key = format!("rectangle:{}:{}", l.string(-2).text(), l.string(-1).text());
            l.pop(2);
            pen.highlight(w, h, radius, &key)?;
        }
        "arrow" => {
            let tip = pt(w, h);
            let angle = h.atan2(w);
            let side = |a: f64| tip - pt(a.cos(), a.sin()) * head;
            pen.line(&[Point::default(), tip], "shaft")?;
            pen.line(&[side(angle - 0.55), tip, side(angle + 0.55)], "head")?;
        }
        _ => {
            let elbow = pt(w * 0.5, label_h / 2.)
                + pt(pen.signed("leader:elbow-x"), pen.signed("leader:elbow-y")) * (rough * 0.35);
            pen.line(
                &[pt(0., h + label_h / 2.), elbow, pt(w, label_h / 2.)],
                "leader",
            )?;
        }
    }
    l.push_string(&pen.svg);
    Ok(1)
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn annotation_svg_uses_nine_significant_digits() {
        let mut scratch = String::new();
        for (number, expected) in [
            (0., "0"),
            (-0., "-0"),
            (0.0001, "0.0001"),
            (-0.00001, "-1e-05"),
            (1.234567899, "1.2345679"),
            (1_000_000_000., "1e+09"),
            (999_999_999.6, "1e+09"),
            (100.000000001, "100"),
            (1e130, "1e+130"),
        ] {
            let mut out = String::new();
            decimal(&mut out, &mut scratch, number).unwrap();
            assert_eq!(out, expected);
        }
    }
}
