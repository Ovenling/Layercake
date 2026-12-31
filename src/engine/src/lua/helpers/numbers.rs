use super::*;

fn format_value(l: &Stack<'_>, mut n: f64) -> Result<i32> {
    let places = l.option(c"decimals", 0.)?;
    if !(0.0..=12.).contains(&places) || places.fract() != 0. {
        return Err("decimals must be an integer from 0 to 12".into());
    }
    let percent = l.flag(c"percent", false)?;
    let grouping = l.flag(c"grouping", true)?;
    if percent {
        n *= 100.
    }
    let scale = 10f64.powf(places);
    if !(n * scale).is_finite() {
        return Err("formatted value exceeds numeric range".into());
    }
    n = (n * scale).round() / scale;
    if n == 0. {
        n = 0.
    }
    let decimal = l.text_option(c"decimal_separator", ".")?;
    let group = l.text_option(c"group_separator", ",")?;
    let mut result = l.text_option(c"prefix", "")?;
    let suffix = l.text_option(c"suffix", if percent { "%" } else { "" })?;
    let text = format!("{:.*}", places as usize, n.abs());
    if n < 0. {
        result.push('-');
    }
    let (integer, fraction) = text.split_once('.').unwrap_or((&text, ""));
    for (i, c) in integer.chars().enumerate() {
        if grouping && i > 0 && (integer.len() - i).is_multiple_of(3) {
            result.push_str(&group)
        }
        result.push(c);
    }
    if !fraction.is_empty() {
        result.push_str(&decimal);
        result.push_str(fraction)
    }
    result.push_str(&suffix);
    l.push_string(&result);
    Ok(1)
}
fn counter(l: &Stack<'_>, time: f64) -> Result<f64> {
    let start = l.option(c"start", 0.)?;
    let duration = l.option(c"duration", 1.)?;
    let from = l.option(c"from", 0.)?;
    let to = l.option(c"to", 100.)?;
    if duration < 0. {
        return Err("counter duration must be non-negative".into());
    }
    let t = math::normalized(time, start, duration);
    l.get(2, c"easing")?;
    curves::resolve(l, -1, c"out_cubic").map_err(|_| "unknown counter easing")?;
    l.push_number(t);
    l.call(1, 1)?;
    let eased = l.finite(-1)?;
    l.pop(2);
    Ok(math::stable_lerp(from, to, eased))
}
pub(super) fn call(l: &Stack<'_>, op: Op) -> Result<i32> {
    match op {
        Op::Truthy => {
            let is_true = match l.kind(1) {
                BOOLEAN => l.boolean(1),
                NUMBER => l.number(1) != 0.,
                STRING => l.length(1) > 0,
                other => other > NIL,
            };
            l.push_bool(is_true);
        }
        Op::Slice => {
            l.required_table(1)?;
            let start = l.whole(2)?;
            let end = if l.false_or_nil(3) {
                l.count(1)?
            } else {
                l.whole(3)?
            };
            if end.saturating_sub(start) > 100000 {
                return Err("slice supports at most 100000 entries".into());
            }
            l.table();
            let mut n = 0;
            for index in start..end {
                l.indexed(1, index + 1)?;
                if l.kind(-1) == NIL {
                    l.pop(1)
                } else {
                    n += 1;
                    l.store(-2, n)
                }
            }
        }
        _ => {
            let mut value = l.finite(1)?;
            l.options(2)?;
            if op == Op::Counter {
                value = counter(l, value)?
            }
            return format_value(l, value);
        }
    }
    Ok(1)
}
