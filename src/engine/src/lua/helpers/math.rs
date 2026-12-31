use super::*;
use std::f64::consts::TAU;

fn progress(time: f64, start: f64, end: f64) -> Result<f64> {
    if !matches!(
        end.partial_cmp(&start),
        Some(std::cmp::Ordering::Greater | std::cmp::Ordering::Equal)
    ) {
        return Err("progress requires finish >= start".into());
    }
    Ok(if start == end {
        if time < start { 0. } else { 1. }
    } else {
        ((time - start) / (end - start)).clamp(0., 1.)
    })
}
fn lerp(a: f64, b: f64, t: f64) -> f64 {
    a + (b - a) * t
}
pub(super) fn stable_lerp(a: f64, b: f64, t: f64) -> f64 {
    if (a <= 0. && b >= 0.) || (a >= 0. && b <= 0.) {
        return t * b + (1. - t) * a;
    }
    if t == 1. {
        return b;
    }
    let x = lerp(a, b, t);
    if (t > 1.) == (b > a) {
        b.max(x)
    } else {
        b.min(x)
    }
}
/// Preserve the subtraction residual when converting absolute timestamps
/// to normalized progress. Without it two roundings can perturb easing at
/// fractional frame positions, especially after a nonzero start.
pub(super) fn normalized(time: f64, start: f64, duration: f64) -> f64 {
    if time < start {
        return 0.;
    }
    let elapsed = time - start;
    if elapsed >= duration {
        return 1.;
    }
    let q = elapsed / duration;
    let d = elapsed - time;
    let residual = (time - (elapsed - d)) - (start + d);
    (q + ((-q).mul_add(duration, elapsed) + residual) / duration).clamp(0., 1.)
}
fn spring(time: f64, mass: f64, stiffness: f64, damping: f64, scalar: bool) -> f64 {
    if time <= 0. {
        return 0.;
    }
    let omega = (stiffness / mass).sqrt();
    let zeta = damping / (2. * (stiffness * mass).sqrt());
    // The scalar intro helpers approximate overdamping by critical damping.
    // animation.spring retains the actual overdamped solution.
    let critical = if scalar {
        zeta >= 1.
    } else {
        (zeta - 1.).abs() < 1e-7
    };
    let displacement = if critical {
        (-omega * time).exp() * (1. + omega * time)
    } else if zeta < 1. {
        let damped = omega * (1. - zeta * zeta).sqrt();
        (-zeta * omega * time).exp()
            * ((damped * time).cos() + zeta * omega / damped * (damped * time).sin())
    } else {
        let root = (zeta * zeta - 1.).sqrt();
        let slow = -omega / (zeta + root);
        let fast = -omega * (zeta + root);
        (fast * (slow * time).exp() - slow * (fast * time).exp()) / (fast - slow)
    };
    1. - displacement
}

fn hash_key(l: &Stack<'_>, i: i32) -> Result<u32> {
    let prefix: &[u8] = match l.kind(i) {
        STRING => b"string:",
        NUMBER => b"number:",
        _ => return Err("random keys must be strings or numbers".into()),
    };
    // Let Lua format numbers, keeping integer and float keys distinct.
    l.duplicate(i);
    let h = prefix
        .iter()
        .chain(l.string(-1).slice())
        .fold(0x811c9dc5u32, |v, &b| {
            (v ^ u32::from(b)).wrapping_mul(0x01000193)
        });
    l.pop(1);
    Ok(avalanche(h))
}
pub(super) fn avalanche(mut x: u32) -> u32 {
    x = (x ^ (x >> 16)).wrapping_mul(0x7feb352d);
    x = (x ^ (x >> 15)).wrapping_mul(0x846ca68b);
    x ^ (x >> 16)
}
fn interpolate(l: &Stack<'_>) -> Result<f64> {
    let time = l.numeric(1)?;
    l.required_table(2)?;
    l.required_table(3)?;
    let count = l.length(2);
    if count < 2 || count != l.length(3) {
        return Err("interpolate requires matching ranges".into());
    }
    let entry = |table, i| -> Result<f64> {
        l.at(table, i as i64);
        let n = l.numeric(-1)?;
        l.pop(1);
        Ok(n)
    };
    let first = entry(2, 1)?;
    let mut prev = first;
    let mut segment = None;
    for i in 2..=count {
        let end = entry(2, i)?;
        if end.partial_cmp(&prev) != Some(std::cmp::Ordering::Greater) {
            return Err("interpolate times must be strictly increasing".into());
        }
        if segment.is_none() && time < end {
            segment = Some((i, prev, end))
        }
        prev = end;
    }
    curves::resolve(l, 4, c"linear")?;
    if time <= first {
        return entry(3, 1);
    }
    if let Some((i, from, to)) = segment {
        let a = entry(3, i - 1)?;
        let b = entry(3, i)?;
        Ok(lerp(a, b, curves::evaluate(l, progress(time, from, to)?)?))
    } else {
        entry(3, count)
    }
}
fn loop_value(l: &Stack<'_>, op: Op) -> Result<f64> {
    let number = |i, default| {
        let value = if l.absent(i) { default } else { l.numeric(i)? };
        if !value.is_finite() {
            return Err(String::from("loop arguments must be finite"));
        }
        Ok(value)
    };
    let time = l.numeric(1)?;
    let period = number(2, 1.)?;
    let phase_index = match op {
        Op::Oscillate => 5,
        Op::Pulse => 4,
        _ => 3,
    };
    let offset = number(phase_index, 0.)?;
    if !time.is_finite() || period <= 0. {
        return Err("loop time must be finite and period positive".into());
    }
    let mut phase = ((time % period) / period + offset % 1.) % 1.;
    if phase < 0. {
        phase = (phase + 1.).min(f64::from_bits(1.0f64.to_bits() - 1));
    }
    match op {
        Op::PingPong => Ok(1. - (2. * phase - 1.).abs()),
        Op::Oscillate => Ok(stable_lerp(
            number(3, 0.)?,
            number(4, 1.)?,
            (1. + (TAU * phase).sin()) / 2.,
        )),
        Op::Pulse => {
            let duty = number(3, 0.5)?;
            if !(0.0..=1.).contains(&duty) {
                return Err("pulse duty must be between 0 and 1".into());
            }
            Ok(if phase < duty { 1. } else { 0. })
        }
        _ => Ok(phase),
    }
}
fn scalar(l: &Stack<'_>, op: Op) -> Result<f64> {
    let value = |i, fallback| {
        let n = if l.absent(i) { fallback } else { l.numeric(i)? };
        if !n.is_finite() {
            return Err(String::from("math arguments must be finite"));
        }
        Ok(n)
    };
    let beat = || {
        let n = value(2, 1.)?;
        if n <= 0. {
            return Err(String::from("beat duration must be positive"));
        }
        Ok(n)
    };
    let f32_result = |n: f32| {
        if n.is_finite() {
            Ok(n as f64)
        } else {
            Err(String::from("float32 result must be finite"))
        }
    };
    match op {
        Op::F32 => f32_result(l.numeric(1)? as f32),
        Op::Multiply => f32_result(l.numeric(1)? as f32 * l.numeric(2)? as f32),
        Op::Add => f32_result(l.numeric(1)? as f32 + l.numeric(2)? as f32),
        Op::Expo | Op::ExpIn | Op::Cubic | Op::Quart => {
            let t = l.numeric(1)?.clamp(0., 1.);
            Ok(match op {
                Op::Expo => {
                    if t >= 1. {
                        1.
                    } else {
                        1. - 2f64.powf(-10. * t)
                    }
                }
                Op::ExpIn => {
                    if t <= 0. {
                        0.
                    } else {
                        2f64.powf(10. * t - 10.)
                    }
                }
                Op::Cubic => curves::curve(6, t),
                _ => 1. - (1. - t).powf(4.),
            })
        }
        Op::ScalarSpring => {
            let stiff = value(2, 100.)?;
            let damping = value(3, 10.)?;
            if stiff <= 0. || damping < 0. {
                return Err("spring needs positive stiffness and non-negative damping".into());
            }
            Ok(spring(value(1, 0.)?, 1., stiff, damping, true))
        }
        Op::Snap => Ok(spring(value(1, 0.)? * beat()?, 1., 320., 22., true)),
        Op::Soft => Ok(spring(value(1, 0.)? * beat()?, 1., 170., 15., true)),
        Op::Decay => {
            let t = value(1, 0.)?;
            let decay = value(2, 1.)?;
            if decay < 0. {
                return Err("pulse decay must be non-negative".into());
            }
            Ok((-(t - t.floor()) * decay).exp())
        }
        Op::Fract => {
            let v = value(1, 0.)?;
            Ok(v - v.floor())
        }
        Op::Hash => {
            let angle = value(1, 0.)? as f32 * 127.1f32 + 311.7f32;
            if !angle.is_finite() {
                return Err("hash input exceeds the float32 range".into());
            }
            let noise = ((angle as f64).sin() as f32 * 43758.547f32) as f64;
            Ok(noise - noise.floor())
        }
        Op::Beat => {
            let duration = beat()? as f32;
            if !duration.is_finite() || duration <= 0. {
                return Err("beat duration exceeds the float32 range".into());
            }
            f32_result((value(1, 0.)? as f32 - value(3, 0.)? as f32) / duration)
        }
        Op::Frame => {
            let fps = value(4, 60.)?;
            if fps <= 0. {
                return Err("fps must be positive".into());
            }
            let frame = ((value(3, 0.)? + value(1, 0.)? * beat()?) * fps + 0.5).floor();
            if !frame.is_finite() {
                return Err("frame result must be finite".into());
            }
            Ok(frame)
        }
        _ => Err("Unknown scalar function".into()),
    }
}
fn kde(l: &Stack<'_>) -> Result<i32> {
    l.required_table(1)?;
    let count = l.length(1);
    let (low, high, width, steps) = (l.numeric(2)?, l.numeric(3)?, l.numeric(4)?, l.whole(5)?);
    if count > 2048
        || high <= low
        || !(high - low).is_finite()
        || !width.is_finite()
        || width <= 0.
        || !(2..=256).contains(&steps)
    {
        return Err(
            "invalid Gaussian density domain, bandwidth, resolution or sample count".into(),
        );
    }
    let mut values = Vec::with_capacity(count);
    for i in 1..=count {
        l.at(1, i as i64);
        values.push(
            l.finite(-1)
                .map_err(|_| "Gaussian density samples must be finite numbers")?,
        );
        l.pop(1);
    }
    l.table();
    let mut peak = 0f64;
    for j in 0..steps {
        let x = stable_lerp(low, high, j as f64 / (steps - 1) as f64);
        let sum = values
            .iter()
            .map(|&v| {
                let z = (x - v) / width;
                (-0.5 * z * z).exp()
            })
            .sum::<f64>();
        let density = if count == 0 {
            0.
        } else {
            sum / count as f64 / width / 2.5066282746310005
        };
        peak = peak.max(density);
        l.push_number(density);
        l.store(-2, j + 1);
    }
    l.result(peak)?;
    Ok(2)
}
pub(super) fn call(l: &Stack<'_>, op: Op) -> Result<i32> {
    use Op::*;
    let num = |i| l.numeric(i);
    let optional = |i, default| {
        if l.false_or_nil(i) {
            Ok(default)
        } else {
            num(i)
        }
    };
    let result = match op {
        Clamp => {
            let (v, a, b) = (num(1)?, optional(2, 0.)?, optional(3, 1.)?);
            if a > b || a.is_nan() || b.is_nan() {
                return Err("clamp requires minimum <= maximum".into());
            }
            v.min(b).max(a)
        }
        Lerp => lerp(num(1)?, num(2)?, num(3)?),
        Progress => progress(num(1)?, num(2)?, num(3)?)?,
        Between => {
            let (t, start, end) = (num(1)?, num(2)?, num(3)?);
            l.push_bool(t >= start && t < end);
            return Ok(1);
        }
        Stagger => {
            let (index, interval, start) = (num(1)?, num(2)?, optional(3, 0.)?);
            if index < 1.
                || index.fract() != 0.
                || !interval.is_finite()
                || interval < 0.
                || !start.is_finite()
            {
                return Err("stagger requires a positive integer index, non-negative interval and finite start".into());
            }
            start + (index - 1.) * interval
        }
        Ease => {
            let t = progress(num(1)?, num(2)?, num(3)?)?;
            curves::resolve(l, 4, c"out_cubic")?;
            curves::evaluate(l, t)?
        }
        Tween => {
            let (time, start, duration, from, to) = (num(1)?, num(2)?, num(3)?, num(4)?, num(5)?);
            if duration < 0. || duration.is_nan() {
                return Err("tween duration must be non-negative".into());
            }
            let t = progress(time, start, start + duration)?;
            curves::resolve(l, 6, c"out_cubic")?;
            lerp(from, to, curves::evaluate(l, t)?)
        }
        MapRange => {
            let (value, low, high, from, to) = (num(1)?, num(2)?, num(3)?, num(4)?, num(5)?);
            if low == high {
                return Err("map_range requires a nonzero input range".into());
            }
            let mut t = (value - low) / (high - low);
            if l.kind(6) != BOOLEAN || l.boolean(6) {
                t = t.clamp(0., 1.)
            }
            lerp(from, to, t)
        }
        Interpolate => interpolate(l)?,
        Spring => {
            let option = |key: &CStr, default| -> Result<f64> {
                if l.false_or_nil(2) {
                    return Ok(default);
                }
                l.required_table(2)?;
                l.get(2, key)?;
                let v = optional(-1, default)?;
                l.pop(1);
                Ok(v)
            };
            let t = num(1)?;
            let mass = option(c"mass", 1.)?;
            let stiffness = option(c"stiffness", 100.)?;
            let damping = option(c"damping", 10.)?;
            if !(mass > 0. && stiffness > 0. && damping >= 0.) {
                return Err("Invalid spring parameters".into());
            }
            spring(t, mass, stiffness, damping, false)
        }
        Seconds | Frames => {
            let (x, fps) = (num(1)?, num(2)?);
            if fps <= 0. || fps.is_nan() {
                return Err("fps must be positive".into());
            }
            if op == Seconds { x / fps } else { x * fps }
        }
        Random => avalanche(hash_key(l, 1)? ^ hash_key(l, 2)? ^ 0x9e3779b9) as f64 / 4294967296.,
        Repeat | PingPong | Oscillate | Pulse => loop_value(l, op)?,
        Kde => return kde(l),
        _ => scalar(l, op)?,
    };
    l.result(result)
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn step_progress_and_spring_branches() {
        assert_eq!(progress(0.9, 1., 1.), Ok(0.));
        assert_eq!(progress(1., 1., 1.), Ok(1.));
        assert_eq!(spring(0., 1., 100., 10., false), 0.);
        assert!(spring(0.35, 1., 100., 10., false) > 1.);
        assert!(spring(0.35, 1., 100., 30., false) < spring(0.35, 1., 100., 30., true));
    }
}
