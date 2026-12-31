use super::*;

fn number(l: &Stack<'_>, i: i32, key: &CStr, default: f64) -> Result<f64> {
    l.get(i, key)?;
    let n = match l.kind(-1) {
        NIL => default,
        NUMBER => l.number(-1),
        _ => return Err(format!("{} must be a number", key.to_string_lossy())),
    };
    l.pop(1);
    if !n.is_finite() {
        return Err(format!("{} must be finite", key.to_string_lossy()));
    }
    Ok(n)
}
fn put(l: &Stack<'_>, fields: &[(&CStr, f64)]) -> Result<()> {
    l.table();
    for &(key, v) in fields {
        if !v.is_finite() {
            return Err("authoring helper result exceeds finite range".into());
        }
        l.put(key, v)?;
    }
    Ok(())
}
fn placement(l: &Stack<'_>, fit: bool) -> Result<i32> {
    l.required_table(1)?;
    l.required_table(2)?;
    l.options(3)?;
    let dim = |i, key| number(l, i, key, 0.);
    let (w, h) = (dim(1, c"width")?, dim(1, c"height")?);
    let (tw, th) = (dim(2, c"width")?, dim(2, c"height")?);
    let (x, y) = (dim(2, c"x")?, dim(2, c"y")?);
    let minimum = w.min(h).min(tw).min(th);
    if fit && minimum <= 0. {
        return Err("fit dimensions must be positive".into());
    }
    if minimum < 0. {
        return Err("anchor dimensions must be non-negative".into());
    }
    let ax = number(l, 3, c"align_x", 0.5)?;
    let ay = number(l, 3, c"align_y", 0.5)?;
    if !(0.0..=1.).contains(&ax) || !(0.0..=1.).contains(&ay) {
        return Err("alignment must be between zero and one".into());
    }
    if !fit {
        let x = x + (tw - w) * ax + dim(3, c"offset_x")?;
        let y = y + (th - h) * ay + dim(3, c"offset_y")?;
        put(l, &[(c"x", x), (c"y", y), (c"width", w), (c"height", h)])?;
        return Ok(1);
    }
    l.get(3, c"mode")?;
    let cover = match (l.kind(-1), l.string(-1).text()) {
        (NIL, _) | (_, "contain") => false,
        (_, "cover") => true,
        _ => return Err("fit mode must be contain or cover".into()),
    };
    l.pop(1);
    let scale = if cover {
        (tw / w).max(th / h)
    } else {
        (tw / w).min(th / h)
    };
    if !scale.is_finite() || scale <= 0. {
        return Err("fit scale exceeds finite range".into());
    }
    let (dw, dh) = (w * scale, h * scale);
    put(
        l,
        &[
            (c"x", x + (tw - dw) * ax),
            (c"y", y + (th - dh) * ay),
            (c"scale", scale),
            (c"width", w),
            (c"height", h),
            (c"anchor_x", 0.),
            (c"anchor_y", 0.),
        ],
    )?;
    let [cx, cy, cw, ch] = if cover {
        [
            (dw - tw) * ax / scale,
            (dh - th) * ay / scale,
            tw / scale,
            th / scale,
        ]
    } else {
        [0., 0., w, h]
    };
    put(
        l,
        &[(c"x", cx), (c"y", cy), (c"width", cw), (c"height", ch)],
    )?;
    Ok(2)
}

fn timeline(l: &Stack<'_>) -> Result<i32> {
    l.required_table(1)?;
    l.options(2)?;
    let mut cursor = number(l, 2, c"start", 0.)?;
    let mut finish = cursor;
    let count = l.length(1);
    if count > 100000 {
        return Err("too many timeline cues".into());
    }
    l.table();
    let data = l.top();
    for i in 1..=count {
        l.at(1, i as i64);
        l.required_table(-1)?;
        let item = l.top();
        l.get(item, c"name")?;
        if l.kind(-1) != STRING {
            return Err("string expected".into());
        }
        if l.length(-1) == 0 {
            return Err("cue name must not be empty".into());
        }
        l.duplicate(-1);
        l.lookup(data);
        if !l.absent(-1) {
            return Err("duplicate timeline cue".into());
        }
        l.pop(1);
        let start = number(l, item, c"start", cursor)?;
        let duration = number(l, item, c"duration", -1.)?;
        if duration < 0. {
            return Err("cue duration must be non-negative".into());
        }
        cursor = start + duration;
        if !cursor.is_finite() {
            return Err("cue end exceeds finite range".into());
        }
        finish = finish.max(cursor);
        put(l, &[(c"start", start), (c"duration", duration)])?;
        l.cache(data);
        l.pop(1);
    }
    put(l, &[(c"finish", finish)])?;
    l.duplicate(data);
    l.closure(Op::Cue as i32, 1);
    l.set(-2, c"cue")?;
    Ok(1)
}
fn cue(l: &Stack<'_>) -> Result<i32> {
    let sampled = !l.absent(3);
    if sampled && l.kind(3) != NUMBER {
        return Err("timeline time must be a number".into());
    }
    let time = if sampled { l.number(3) } else { 0. };
    if !time.is_finite() {
        return Err("timeline time must be finite".into());
    }
    if l.kind(2) != STRING {
        return Err("string expected".into());
    }
    l.required_table(l.up(1))?;
    l.duplicate(2);
    l.lookup(l.up(1));
    if l.absent(-1) {
        return Err("unknown timeline cue".into());
    }
    let start = number(l, -1, c"start", 0.)?;
    let duration = number(l, -1, c"duration", 0.)?;
    put(
        l,
        &[
            (c"start", start),
            (c"duration", duration),
            (c"finish", start + duration),
        ],
    )?;
    if sampled {
        let local = time - start;
        if !local.is_finite() {
            return Err("authoring helper result exceeds finite range".into());
        }
        let progress = if duration > 0. {
            (local / duration).clamp(0., 1.)
        } else if local >= 0. {
            1.
        } else {
            0.
        };
        l.put(c"time", local)?;
        l.put(c"progress", progress)?;
        l.push_bool((0.0..duration).contains(&local));
        l.set(-2, c"active")?;
    }
    Ok(1)
}
pub(super) fn call(l: &Stack<'_>, op: Op) -> Result<i32> {
    match op {
        Op::Cue => cue(l),
        Op::Timeline => timeline(l),
        _ => placement(l, op == Op::Fit),
    }
}
