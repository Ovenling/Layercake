use super::*;
use std::f64::consts::PI;
use std::ffi::CString;

const NAMES: &[&CStr] = &[
    c"linear",
    c"in_quad",
    c"out_quad",
    c"in_out_quad",
    c"in_cubic",
    c"out_cubic",
    c"in_out_cubic",
    c"in_sine",
    c"out_sine",
    c"in_out_sine",
    c"smoothstep",
    c"in_quart",
    c"out_quart",
    c"in_out_quart",
    c"in_quint",
    c"out_quint",
    c"in_out_quint",
    c"in_circ",
    c"out_circ",
    c"in_out_circ",
    c"in_expo",
    c"out_expo",
    c"in_out_expo",
    c"in_back",
    c"out_back",
    c"in_out_back",
    c"in_elastic",
    c"out_elastic",
    c"in_out_elastic",
    c"in_bounce",
    c"out_bounce",
    c"in_out_bounce",
];

pub(super) fn install(l: &Stack<'_>) -> Result<()> {
    l.table();
    for (index, &name) in NAMES.iter().enumerate() {
        l.push_integer(index as i64);
        l.closure(Op::Curve as i32, 1);
        l.set(-2, name)?;
    }
    l.table();
    l.bind(c"__index", Op::Css, false)?;
    l.metatable(-2);
    l.set(-2, c"easing")?;
    l.bind(c"cubic_bezier", Op::CubicBezier, false)
}
fn bounce_out(t: f64) -> f64 {
    const D: f64 = 2.75;
    let (t, offset) = if t < 1. / D {
        (t, 0.)
    } else if t < 2. / D {
        (t - 1.5 / D, 0.75)
    } else if t < 2.5 / D {
        (t - 2.25 / D, 0.9375)
    } else {
        (t - 2.625 / D, 0.984375)
    };
    7.5625 * t * t + offset
}
fn extended(t: f64, family: usize, combined: bool) -> f64 {
    match family {
        0 => t.powf(4.),
        1 => t.powf(5.),
        2 => 1. - (1. - t * t).sqrt(),
        3 if t == 0. => 0.,
        3 => 2f64.powf(10. * t - 10.),
        4 => {
            let c = 1.70158 * if combined { 1.525 } else { 1. };
            (c + 1.) * t * t * t - c * t * t
        }
        5 if t == 0. || t == 1. => t,
        5 => {
            let period = if combined { 4.5 } else { 3. };
            -2f64.powf(10. * t - 10.) * ((10. * t - 10. - period / 4.) * (2. * PI / period)).sin()
        }
        _ => 1. - bounce_out(1. - t),
    }
}
pub(super) fn curve(index: usize, t: f64) -> f64 {
    match index {
        0 => t,
        1 => t * t,
        2 => 1. - (1. - t).powf(2.),
        3 => {
            if t < 0.5 {
                2. * t * t
            } else {
                1. - (-2. * t + 2.).powf(2.) / 2.
            }
        }
        4 => t.powf(3.),
        5 => 1. - (1. - t).powf(3.),
        6 => {
            if t < 0.5 {
                4. * t.powf(3.)
            } else {
                1. - (-2. * t + 2.).powf(3.) / 2.
            }
        }
        7 => 1. - (t * PI / 2.).cos(),
        8 => (t * PI / 2.).sin(),
        9 => (1. - (PI * t).cos()) / 2.,
        10 => t * t * (3. - 2. * t),
        _ if t == 0. || t == 1. => t,
        _ => {
            let family = (index - 11) / 3;
            match (index - 11) % 3 {
                0 => extended(t, family, false),
                1 => 1. - extended(1. - t, family, false),
                _ if t < 0.5 => extended(2. * t, family, true) / 2.,
                _ => 1. - extended(2. - 2. * t, family, true) / 2.,
            }
        }
    }
}
fn coordinate(t: f64, a: f64, b: f64) -> f64 {
    let inv = 1. - t;
    3. * inv * inv * t * a + 3. * inv * t * t * b + t * t * t
}
fn bezier(x: f64, [x1, y1, x2, y2]: [f64; 4]) -> f64 {
    if x == 0. || x == 1. {
        return x;
    }
    // CSS extrapolates along the endpoint tangent outside [0,1].
    if x < 0. {
        return if x1 > 0. {
            x * y1 / x1
        } else if x2 > 0. {
            x * y2 / x2
        } else {
            0.
        };
    }
    if x > 1. {
        return if x2 < 1. {
            1. + (x - 1.) * (1. - y2) / (1. - x2)
        } else if x1 < 1. {
            1. + (x - 1.) * (1. - y1) / (1. - x1)
        } else {
            1.
        };
    }
    let (mut low, mut high) = (0., 1.);
    for _ in 0..60 {
        let t = (low + high) / 2.;
        let v = coordinate(t, x1, x2);
        if v == x {
            return coordinate(t, y1, y2);
        }
        if v < x { low = t } else { high = t }
    }
    coordinate((low + high) / 2., y1, y2)
}
fn valid(points: [f64; 4]) -> bool {
    points.iter().all(|p| p.is_finite())
        && (0.0..=1.).contains(&points[0])
        && (0.0..=1.).contains(&points[2])
}
fn css(text: &str) -> Result<Option<[f64; 4]>> {
    let normalized = text.trim().to_ascii_lowercase();
    let invalid = "invalid cubic-bezier: expected four finite numbers with x1/x2 in [0,1]";
    let points = match normalized.as_str() {
        "ease" => [0.25, 0.1, 0.25, 1.],
        "ease-in" => [0.42, 0., 1., 1.],
        "ease-out" => [0., 0., 0.58, 1.],
        "ease-in-out" => [0.42, 0., 0.58, 1.],
        s if s.starts_with("cubic-bezier") => {
            let mut input = s
                .strip_prefix("cubic-bezier(")
                .and_then(|v| v.strip_suffix(')'))
                .ok_or(invalid)?
                .split(',');
            let mut points = [0.; 4];
            for p in &mut points {
                let number = input.next().ok_or(invalid)?.trim();
                if number.split('e').next().is_some_and(|n| n.ends_with('.')) {
                    return Err(invalid.into());
                }
                *p = number.parse().map_err(|_| invalid)?;
            }
            if input.next().is_some() || !valid(points) {
                return Err(invalid.into());
            }
            points
        }
        _ => return Ok(None),
    };
    Ok(Some(points))
}
fn closure(l: &Stack<'_>, p: [f64; 4]) {
    for x in p {
        l.push_number(x)
    }
    l.closure(Op::Bezier as i32, 4);
}
pub(super) fn call(l: &Stack<'_>, op: Op) -> Result<i32> {
    match op {
        Op::Curve => l.result(curve(l.integer(l.up(1)) as usize, l.numeric(1)?)),
        Op::Bezier => {
            let x = l.numeric(1)?;
            if !x.is_finite() {
                return Err("cubic-bezier progress must be finite".into());
            }
            l.result(bezier(x, [1, 2, 3, 4].map(|i| l.number(l.up(i)))))
        }
        Op::CubicBezier => {
            if l.top() != 4 {
                return Err("cubic_bezier requires four control-point numbers".into());
            }
            let p = [l.numeric(1)?, l.numeric(2)?, l.numeric(3)?, l.numeric(4)?];
            if !valid(p) {
                return Err("cubic-bezier needs finite control points and x1/x2 in [0,1]".into());
            }
            closure(l, p);
            Ok(1)
        }
        Op::Css => {
            if l.kind(2) == STRING
                && let Some(points) = css(l.string(2).text())?
            {
                l.required_table(1)?;
                closure(l, points);
                l.duplicate(2);
                l.duplicate(-2);
                l.cache(1);
            } else {
                l.nil()
            }
            Ok(1)
        }
        _ => Err("Unknown easing".into()),
    }
}

// Resolve through the public easing map on every call so authors can replace
// a named curve or supply a Lua closure.
pub(super) fn resolve(l: &Stack<'_>, i: i32, fallback: &CStr) -> Result<()> {
    if l.kind(i) == FUNCTION {
        l.duplicate(i);
        return Ok(());
    }
    let custom;
    let name = if l.false_or_nil(i) {
        fallback
    } else {
        if !matches!(l.kind(i), STRING | NUMBER) {
            return Err("string expected".into());
        }
        custom = CString::new(l.string(i).slice()).map_err(|_| "Invalid easing curve name")?;
        &custom
    };
    l.get(l.up(1), c"animation")?;
    l.get(-1, c"easing")?;
    l.remove(-2);
    l.get(-1, name)?;
    l.remove(-2);
    if l.kind(-1) != FUNCTION {
        return Err(format!("Unknown easing curve: {}", name.to_string_lossy()));
    }
    Ok(())
}
pub(super) fn evaluate(l: &Stack<'_>, t: f64) -> Result<f64> {
    l.push_number(t);
    l.call(1, 1)?;
    let v = l.numeric(-1)?;
    l.pop(1);
    Ok(v)
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn css_curve_is_inverted_and_extrapolated() {
        assert_eq!(
            css(" CUBIC-BEZIER(.25,1e-1, .25, +1) ").unwrap(),
            css("ease").unwrap()
        );
        let p = css("ease").unwrap().unwrap();
        assert!((bezier(0.5, p) - 0.802403387584857).abs() < 1e-12);
        assert_eq!(bezier(-1., p), -0.4);
        for bad in [
            "cubic-bezier(2,0,1,1)",
            "cubic-bezier(.5,0.,0,1)",
            "cubic-bezier(0,1,0,NaN)",
        ] {
            assert!(css(bad).is_err())
        }
        for i in 0..NAMES.len() {
            assert_eq!(curve(i, 0.), 0.);
            assert!((curve(i, 1.) - 1.).abs() < 1e-14);
        }
    }
}
