use super::*;
use math::stable_lerp as lerp;
use std::f64::consts::LN_2;

type Value = [f64; 2];
fn finite(l: &Stack<'_>, i: i32) -> Result<f64> {
    if l.kind(i) != NUMBER {
        return Err("animation values must be numbers".into());
    }
    let value = l.number(i);
    if !value.is_finite() {
        return Err("animation values must be finite".into());
    }
    Ok(value)
}
fn option(l: &Stack<'_>, key: &CStr, default: f64) -> Result<f64> {
    l.get(2, key)?;
    let v = if l.absent(-1) {
        default
    } else {
        finite(l, -1)?
    };
    l.pop(1);
    Ok(v)
}
fn read_value(l: &Stack<'_>, point: bool) -> Result<Value> {
    if !point {
        return Ok([finite(l, -1)?, 0.]);
    }
    l.required_table(-1)?;
    l.get(-1, c"x")?;
    let x = finite(l, -1)?;
    l.pop(1);
    l.get(-1, c"y")?;
    let y = finite(l, -1)?;
    l.pop(1);
    Ok([x, y])
}
fn point(l: &Stack<'_>, [x, y]: Value) -> Result<()> {
    l.table();
    l.put(c"x", x)?;
    l.put(c"y", y)
}

// Exact continuous response to a linearly moving target. Small x needs the
// Taylor expansion to avoid cancellation in 1 - (1 - exp(-x)) / x.
fn response(previous: Knot, target: Value, fraction: f64, dt: f64, half_life: f64) -> Value {
    let x = LN_2 * dt / half_life;
    let weight = -(-x).exp_m1();
    let ramp = if x < 1e-5 {
        x / 2. - x * x / 6. + x * x * x / 24.
    } else {
        1. - weight / x
    };
    std::array::from_fn(|i| {
        let delta = target[i] - previous.target[i];
        if delta.is_finite() {
            previous.followed[i] * (1. - weight)
                + previous.target[i] * weight
                + delta * fraction * ramp
        } else {
            previous.followed[i] * (1. - weight)
                + previous.target[i] * (weight - fraction * ramp)
                + target[i] * (fraction * ramp)
        }
    })
}
fn create(l: &Stack<'_>) -> Result<i32> {
    l.required_table(1)?;
    let count = l.length(1);
    if !(1..=100000).contains(&count) {
        return Err("follow requires 1-100000 time/value keyframes".into());
    }
    l.options(2)?;
    let half_life = option(l, c"half_life", 0.15)?;
    if half_life <= 0. {
        return Err("follow half_life must be positive".into());
    }
    let mut keys = Vec::<Knot>::with_capacity(count);
    let mut is_point = false;
    for i in 1..=count {
        l.at(1, i as i64);
        l.required_table(-1)?;
        l.get(-1, c"time")?;
        let time = finite(l, -1)?;
        l.pop(1);
        if keys.last().is_some_and(|prev| time <= prev.time) {
            return Err("follow times must be strictly increasing".into());
        }
        l.get(-1, c"value")?;
        if i == 1 {
            is_point = l.kind(-1) == TABLE
        }
        let target = read_value(l, is_point)?;
        l.pop(2);
        let followed = if let Some(&prev) = keys.last() {
            response(prev, target, 1., time - prev.time, half_life)
        } else {
            l.get(2, c"initial")?;
            let v = if l.absent(-1) {
                target
            } else {
                read_value(l, is_point)?
            };
            l.pop(1);
            v
        };
        keys.push(Knot {
            time,
            target,
            followed,
        });
    }
    l.push_follow(&keys, half_life, is_point, Op::Sample as i32);
    Ok(1)
}
fn sample(keys: &[Knot], time: f64, half_life: f64) -> Value {
    let i = keys.partition_point(|key| key.time <= time);
    if i == 0 {
        return keys[0].followed;
    }
    let prev = keys[i - 1];
    let dt = time - prev.time;
    let (target, t) = if let Some(next) = keys.get(i) {
        let duration = next.time - prev.time;
        let fraction = if duration.is_finite() {
            dt / duration
        } else {
            (time / 2. - prev.time / 2.) / (next.time / 2. - prev.time / 2.)
        };
        (next.target, fraction)
    } else {
        (prev.target, 0.)
    };
    response(prev, target, t, dt, half_life)
}
fn progress(l: &Stack<'_>, op: Op) -> Result<f64> {
    let t = finite(l, 1)?;
    l.options(2)?;
    let preset = matches!(op, Op::Entrance | Op::Exit);
    let mut start = option(l, c"start", 0.)?;
    let duration = option(l, c"duration", if preset { 0.6 } else { 1. })?;
    if preset {
        let index = option(l, c"index", 1.)?;
        let stagger = option(l, c"stagger", 0.)?;
        if index < 1. || index.fract() != 0. || stagger < 0. {
            return Err("preset index must be a positive integer and stagger non-negative".into());
        }
        start += (index - 1.) * stagger;
        if !start.is_finite() {
            return Err("preset start exceeds finite range".into());
        }
    }
    if duration < 0. {
        return Err("transition duration must be non-negative".into());
    }
    let progress = math::normalized(t, start, duration);
    let fallback = match op {
        Op::Entrance => c"out_cubic",
        Op::Exit => c"in_cubic",
        _ => c"in_out_cubic",
    };
    l.get(2, c"easing")?;
    curves::resolve(l, -1, fallback).map_err(|e| {
        if e.starts_with("Unknown easing curve") {
            "unknown transition easing".into()
        } else {
            e
        }
    })?;
    l.push_number(progress);
    l.call(1, 1)?;
    let amount = finite(l, -1)?;
    l.pop(2);
    Ok(amount)
}
fn preset(l: &Stack<'_>, hidden: f64) -> Result<i32> {
    let name = l.text_option(c"preset", "soft")?;
    let (offset, scale, blur) = match name.as_str() {
        "soft" => (40., 0.92, 8.),
        "slide" => (40., 1., 0.),
        "zoom" => (0., 0.92, 0.),
        "fade" => (0., 1., 0.),
        _ => return Err("preset must be fade, slide, zoom or soft".into()),
    };
    let x = option(l, c"x", 0.)? + option(l, c"offset_x", 0.)? * hidden;
    let y = option(l, c"y", 0.)? + option(l, c"offset_y", offset)? * hidden;
    let hidden_scale = option(l, c"hidden_scale", scale)?;
    let hidden_blur = option(l, c"hidden_blur", blur)?;
    let scale = option(l, c"scale", 1.)?;
    let blur = option(l, c"blur", 0.)?;
    let opacity = option(l, c"opacity", 1.)?;
    if scale < 0.
        || hidden_scale < 0.
        || blur < 0.
        || hidden_blur < 0.
        || !(0.0..=1.).contains(&opacity)
    {
        return Err("preset scales and blurs must be non-negative; opacity must be 0-1".into());
    }
    l.table();
    for (key, n) in [
        (c"x", x),
        (c"y", y),
        (c"scale", scale * lerp(1., hidden_scale, hidden)),
        (c"opacity", opacity * (1. - hidden)),
        (c"blur", blur + hidden_blur * hidden),
    ] {
        if !n.is_finite() {
            return Err("preset result exceeds finite range".into());
        }
        l.put(key, n)?;
    }
    Ok(1)
}
fn wipe(l: &Stack<'_>, t: f64) -> Result<i32> {
    let (w, h) = (option(l, c"width", -1.)?, option(l, c"height", -1.)?);
    if w < 0. || h < 0. {
        return Err("wipe requires non-negative width and height".into());
    }
    let t = if l.flag(c"reverse", false)? {
        1. - t
    } else {
        t
    };
    let [x, y, width, height] = match l.text_option(c"direction", "right")?.as_str() {
        "right" => [0., 0., w * t, h],
        "left" => [w * (1. - t), 0., w * t, h],
        "down" => [0., 0., w, h * t],
        "up" => [0., h * (1. - t), w, h * t],
        _ => return Err("wipe direction must be right, left, up or down".into()),
    };
    point(l, [x, y])?;
    l.put(c"width", width)?;
    l.put(c"height", height)?;
    point(l, [-x, -y])?;
    Ok(2)
}
// Asset trims are expressed in composition frames. The decoder receives
// seconds. A manual source_time overrides sampling but still uses visibility.
fn asset_clock(l: &Stack<'_>) -> Result<i32> {
    l.required_table(1)?;
    let (frame, fps, length) = (l.numeric(2)?, l.numeric(3)?, l.numeric(4)?);
    let number = |key: &CStr| -> Result<Option<f64>> {
        l.get(1, key)?;
        let value = if l.absent(-1) {
            None
        } else {
            let n = l.numeric(-1)?;
            if !n.is_finite() {
                return Err(format!(
                    "animation {} must be finite",
                    key.to_string_lossy()
                ));
            }
            Some(n)
        };
        l.pop(1);
        Ok(value)
    };
    let from = number(c"from")?.unwrap_or(0.);
    let rate = number(c"playback_rate")?.unwrap_or(1.);
    let first = number(c"trim_before")?.unwrap_or(0.);
    let source = number(c"source_time")?;
    if source.is_some_and(|t| t < 0.) {
        return Err("animation source_time must be non-negative".into());
    }
    let end = if length > 0. {
        length * fps
    } else {
        f64::INFINITY
    };
    let last = number(c"trim_after")?.unwrap_or(end);
    l.get(1, c"loop")?;
    let repeat = match l.kind(-1) {
        NIL => length > 0.,
        BOOLEAN => l.boolean(-1),
        _ => return Err("animation loop must be boolean".into()),
    };
    l.pop(1);
    let span = last - first;
    let duration = number(c"duration")?.unwrap_or(if repeat || source.is_some() {
        f64::INFINITY
    } else {
        span / rate
    });
    if !frame.is_finite()
        || !fps.is_finite()
        || fps <= 0.
        || from < 0.
        || rate <= 0.
        || first < 0.
        || span <= 0.
        || last > end + 1e-5
        || duration < 0.
        || (repeat && !last.is_finite())
    {
        return Err("invalid animation timing/trim range".into());
    }
    let mut active = frame >= from && frame - from < duration;
    let mut local = (frame - from).max(0.) * rate;
    if repeat {
        local %= span;
    } else if source.is_none() && local >= span {
        active = false;
    }
    l.push_number((first + local) / fps);
    l.push_bool(active);
    Ok(2)
}

pub(super) fn call(l: &Stack<'_>, op: Op) -> Result<i32> {
    use Op::*;
    if op == AssetClock {
        return asset_clock(l);
    }
    if op == Follow {
        return create(l);
    }
    if op == Sample {
        let time = finite(l, 2)?;
        let (keys, half_life, is_point) = l.follow()?;
        let value = sample(&keys, time, half_life);
        if !is_point {
            return l.result(value[0]);
        }
        point(l, value)?;
        return Ok(1);
    }
    let amount = progress(l, op)?;
    let t = amount.clamp(0., 1.);
    match op {
        Entrance => preset(l, 1. - t),
        Exit => preset(l, t),
        Fade => {
            let (a, b) = (option(l, c"from", 0.)?, option(l, c"to", 1.)?);
            if !(0.0..=1.).contains(&a) || !(0.0..=1.).contains(&b) {
                return Err("fade opacity must be between 0 and 1".into());
            }
            l.result(lerp(a, b, t))
        }
        Slide => {
            let x = lerp(option(l, c"from_x", 0.)?, option(l, c"to_x", 0.)?, amount);
            let y = lerp(option(l, c"from_y", 40.)?, option(l, c"to_y", 0.)?, amount);
            if !x.is_finite() || !y.is_finite() {
                return Err("slide position exceeds finite range".into());
            }
            point(l, [x, y])?;
            Ok(1)
        }
        Crossfade => {
            l.push_number(1. - t);
            l.push_number(t);
            Ok(2)
        }
        _ => wipe(l, t),
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn continuous_follow_and_tail() {
        let mut keys = [
            Knot {
                time: 0.,
                target: [0., 10.],
                followed: [0., 0.],
            },
            Knot {
                time: 2.,
                target: [20., 10.],
                followed: [0., 0.],
            },
        ];
        keys[1].followed = response(keys[0], keys[1].target, 1., 2., 0.25);
        let k = LN_2 / 0.25;
        for t in [0., 1e-9, 1e-6, 0.1, 1., 1.999, 2.] {
            let expected = 10. * t - 10. / k * (1. - (-k * t).exp());
            assert!((sample(&keys, t, 0.25)[0] - expected).abs() < 1e-12)
        }
        assert_eq!(sample(&keys, 0.25, 0.25)[1], 5.);
        assert_eq!(sample(&keys, -1., 0.25), keys[0].followed);
    }
}
