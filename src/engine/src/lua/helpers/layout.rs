//! Grid, linear and overlay layout share the same intrinsic measurements.
//! Snapshot each item's dimensions before writing any result tables.
use super::*;

const MAX: usize = 100_000;
fn dimension(l: &Stack<'_>, index: i32, key: &CStr, default: f64) -> Result<f64> {
    l.get(index, key)?;
    let value = match l.kind(-1) {
        NIL => default,
        NUMBER => {
            let n = l.number(-1);
            if !n.is_finite() {
                return Err("layout dimensions must be finite".into());
            }
            n
        }
        _ => return Err("layout dimensions must be numbers".into()),
    };
    l.pop(1);
    Ok(value)
}
fn align(available: f64, size: f64, kind: usize) -> f64 {
    match kind {
        1 => (available - size) / 2.,
        2 => available - size,
        _ => 0.,
    }
}
fn box_value(l: &Stack<'_>, x: f64, y: f64, w: f64, h: f64) -> Result<()> {
    l.table();
    for (key, v) in [(c"x", x), (c"y", y), (c"width", w), (c"height", h)] {
        if !v.is_finite() {
            return Err("layout exceeds finite coordinate range".into());
        }
        l.put(key, v)?;
    }
    Ok(())
}
pub(super) fn call(l: &Stack<'_>, op: Op) -> Result<i32> {
    use Op::*;
    l.required_table(1)?;
    l.options(2)?;
    let count = l.length(1);
    if count > MAX {
        return Err("layout supports at most 100000 items".into());
    }
    let field = |k, d| dimension(l, 2, k, d);
    let x = field(c"x", 0.)?;
    let y = field(c"y", 0.)?;
    let pad = field(c"padding", 0.)?;
    let gap = field(c"gap", 0.)?;
    let gx = field(c"gap_x", gap)?;
    let gy = field(c"gap_y", gap)?;
    let columns = field(c"columns", 1.)?;
    if pad < 0.
        || gap < 0.
        || gx < 0.
        || gy < 0.
        || !(1.0..=MAX as f64).contains(&columns)
        || columns.fract() != 0.
    {
        return Err(
            "layout padding/gaps must be non-negative; columns must be an integer 1-100000".into(),
        );
    }
    let choice = |key: &CStr, default: &str, values: &[&str]| -> Result<usize> {
        let selected = l.text_option(key, default)?;
        values
            .iter()
            .position(|&s| s == selected)
            .ok_or_else(|| format!("invalid layout {}", key.to_string_lossy()))
    };
    let alignment = &["start", "center", "end", "stretch"];
    let row = choice(c"direction", "column", &["row", "column"])? == 0;
    let ax = choice(c"align_x", "start", alignment)?;
    let ay = choice(c"align_y", "start", alignment)?;
    let cross = choice(c"align", "start", alignment)?;
    let justify = choice(
        c"justify",
        if op == Distribute {
            "space_between"
        } else {
            "start"
        },
        &[
            "start",
            "center",
            "end",
            "space_between",
            "space_around",
            "space_evenly",
        ],
    )?;
    let mut items = Vec::with_capacity(count);
    let (mut max_w, mut max_h, mut sum_w, mut sum_h) = (0f64, 0f64, 0., 0.);
    for i in 1..=count {
        l.at(1, i as i64);
        l.required_table(-1)?;
        let w = dimension(l, -1, c"width", 0.)?;
        let h = dimension(l, -1, c"height", 0.)?;
        if w < 0. || h < 0. {
            return Err("item dimensions must be non-negative".into());
        }
        items.push((w, h));
        max_w = max_w.max(w);
        max_h = max_h.max(h);
        sum_w += w;
        sum_h += h;
        l.pop(1);
    }
    let rows = count.div_ceil(columns as usize) as f64;
    let cols = if count == 0 { 0. } else { columns };
    let spaces = count.saturating_sub(1) as f64;
    let (natural_w, natural_h) = match op {
        Grid => (
            cols * max_w + (cols - 1.).max(0.) * gx,
            rows * max_h + (rows - 1.).max(0.) * gy,
        ),
        Align => (max_w, max_h),
        _ if row => (sum_w + spaces * gap, max_h),
        _ => (max_w, sum_h + spaces * gap),
    };
    let width = field(c"width", natural_w + 2. * pad)?;
    let height = field(c"height", natural_h + 2. * pad)?;
    if !width.is_finite() || !height.is_finite() || width < 2. * pad || height < 2. * pad {
        return Err("layout bounds must be finite and contain their padding".into());
    }
    if op == Distribute {
        l.get(2, if row { c"width" } else { c"height" })?;
        if l.absent(-1) {
            return Err("distribution requires an explicit main-axis extent".into());
        }
        l.pop(1);
    }
    let (cw, ch) = (width - 2. * pad, height - 2. * pad);
    let cell_w = if cols > 0. {
        (cw - (cols - 1.) * gx) / cols
    } else {
        0.
    };
    let cell_h = if rows > 0. {
        (ch - (rows - 1.) * gy) / rows
    } else {
        0.
    };
    if op == Grid && (cell_w < 0. || cell_h < 0.) {
        return Err("grid gaps exceed available space".into());
    }
    let (available, occupied) = if row { (cw, sum_w) } else { (ch, sum_h) };
    let remaining = (available - occupied - spaces * gap).max(0.);
    let n = count as f64;
    let (mut cursor, spacing) = match justify {
        1 => (remaining / 2., gap),
        2 => (remaining, gap),
        3 if count > 1 => (0., gap + remaining / spaces),
        4 if count > 0 => (remaining / n / 2., gap + remaining / n),
        5 if count > 0 => (remaining / (n + 1.), gap + remaining / (n + 1.)),
        _ => (0., gap),
    };
    l.table();
    for (i, (mut w, mut h)) in items.into_iter().enumerate() {
        let (mut px, mut py) = (x + pad, y + pad);
        if matches!(op, Grid | Align) {
            let (aw, ah) = if op == Grid {
                (cell_w, cell_h)
            } else {
                (cw, ch)
            };
            if ax == 3 {
                w = aw
            }
            if ay == 3 {
                h = ah
            }
            let (dx, dy) = if op == Grid {
                (
                    (i % columns as usize) as f64 * (cell_w + gx),
                    (i / columns as usize) as f64 * (cell_h + gy),
                )
            } else {
                (0., 0.)
            };
            px += dx + align(aw, w, ax);
            py += dy + align(ah, h, ay);
        } else if row {
            if cross == 3 {
                h = ch
            }
            px += cursor;
            py += align(ch, h, cross);
            cursor += w + spacing;
        } else {
            if cross == 3 {
                w = cw
            }
            py += cursor;
            px += align(cw, w, cross);
            cursor += h + spacing;
        }
        box_value(l, px, py, w, h)?;
        l.store(-2, (i + 1) as i64);
    }
    box_value(l, x, y, width, height)?;
    Ok(2)
}
