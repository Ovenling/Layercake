//! QR payloads use byte mode, mask 0 and the requested error correction.
//! Protect functional modules (including version and alignment patterns)
//! when making space for a logo.
use super::*;
use crate::geometry::shapes::Cells;
use qrcodegen::{Mask, QrCode, QrCodeEcc, QrSegment, Version};

fn function_cells(v: i32) -> Vec<bool> {
    let side = v * 4 + 17;
    let mut bits = vec![false; (side * side) as usize];
    let mut mark = |x: i32, y: i32| {
        if (0..side).contains(&x) && (0..side).contains(&y) {
            bits[(x + y * side) as usize] = true;
        }
    };
    for i in 0..side {
        mark(6, i);
        mark(i, 6)
    }
    for (cx, cy) in [(3, 3), (side - 4, 3), (3, side - 4)] {
        for y in cy - 4..=cy + 4 {
            for x in cx - 4..=cx + 4 {
                mark(x, y)
            }
        }
    }
    if v > 1 {
        let n = v / 7 + 2;
        let step = if v == 32 {
            26
        } else {
            (v * 4 + n * 2 + 1) / (n * 2 - 2) * 2
        };
        let positions: Vec<_> = std::iter::once(6)
            .chain((0..n - 1).rev().map(|i| side - 7 - i * step))
            .collect();
        for &cx in &positions {
            for &cy in &positions {
                if cx == 6 && (cy == 6 || cy == side - 7) || cx == side - 7 && cy == 6 {
                    continue;
                }
                for y in cy - 2..=cy + 2 {
                    for x in cx - 2..=cx + 2 {
                        mark(x, y)
                    }
                }
            }
        }
    }
    for i in 0..=8 {
        mark(i, 8);
        mark(8, i)
    }
    for i in 0..8 {
        mark(side - 1 - i, 8);
        mark(8, side - 1 - i)
    }
    if v >= 7 {
        for i in 0..18 {
            mark(side - 11 + i % 3, i / 3);
            mark(i / 3, side - 11 + i % 3)
        }
    }
    bits
}

pub(super) fn call(l: &Stack<'_>, name: &str) -> Result<i32> {
    if l.kind(1) != STRING {
        return Err("QR value must be a string".into());
    }
    let raw = l.string(1).slice();
    if raw.len() > 78 {
        return Err("QR value must be at most 78 UTF-8 bytes".into());
    }
    let matrix = name == "_qr_matrix";
    let f = |k, v| l.field_number(4, k, v);
    let correction = if matrix {
        if l.absent(2) {
            "L".into()
        } else {
            l.utf8(2)?.to_string()
        }
    } else {
        l.field_string(4, c"error_correction", "L")?
    };
    let level = match correction.as_str() {
        "L" => QrCodeEcc::Low,
        "M" => QrCodeEcc::Medium,
        "Q" => QrCodeEcc::Quartile,
        "H" => QrCodeEcc::High,
        _ => return Err("QR error_correction must be L, M, Q, or H".into()),
    };
    let (lo, hi) = if matrix {
        let n = if l.absent(3) { 1 } else { l.whole(3)? };
        if !(1..=40).contains(&n) {
            return Err("QR minimum version must be 1-40".into());
        }
        (n as u8, 40)
    } else {
        let n = f(c"version", 0.)?;
        if !(0.0..=40.).contains(&n) || n.fract() != 0. {
            return Err("QR version must be 1-40 or zero for automatic".into());
        }
        if n == 0. { (1, 40) } else { (n as u8, n as u8) }
    };
    let qr = QrCode::encode_segments_advanced(
        &[QrSegment::make_bytes(raw)],
        level,
        Version::new(lo),
        Version::new(hi),
        Some(Mask::new(0)),
        false,
    )
    .map_err(|e| format!("QR encoding failed: {e}"))?;
    let v = i32::from(qr.version().value());
    let side = qr.size();
    let functions = function_cells(v);
    if matrix {
        let rows = |func: bool| {
            (0..side)
                .map(|y| {
                    (0..side)
                        .map(|x| {
                            let on = if func {
                                functions[(x + y * side) as usize]
                            } else {
                                qr.get_module(x, y)
                            };
                            if on { '1' } else { '0' }
                        })
                        .collect::<String>()
                })
                .collect::<Vec<_>>()
        };
        l.push_json(&json!({"size":side,"version":v,"error_correction":correction,"cells":rows(false),"functions":rows(true)}))?;
        return Ok(1);
    }
    let width = l.coordinate(2)?;
    let quiet = l.coordinate(3)?;
    if width < 0. || quiet < 0. {
        return Err("QR width and quiet zone must be finite and non-negative".into());
    }
    let pixel = width / (side as f64 + 2. * quiet);
    let shape = l.field_string(4, c"cell_shape", "square")?;
    let continuous = l.field_string(4, c"rounding_mode", "cell")? == "continuous";
    let gap = f(c"cell_gap", 0.)?;
    let rounding = f(
        c"cell_rounding",
        if shape == "rounded" { pixel * 0.18 } else { 0. },
    )?;
    if gap < 0. || (width > 0. && gap >= pixel) || rounding < 0. {
        return Err(
            "QR cell gap must be smaller than a module; rounding must be non-negative".into(),
        );
    }
    let view = Rect {
        x: f(c"view_x", 0.)?,
        y: f(c"view_y", 0.)?,
        width: f(c"view_width", 1.)?,
        height: f(c"view_height", 1.)?,
    };
    if view.width <= 0. || view.height <= 0. {
        return Err("QR cell viewbox must be positive".into());
    }
    let mut custom = Path::default();
    if shape == "path" {
        let data = l.field_string(4, c"cell_path", "")?;
        let mut box_path = Path::default();
        box_path.rectangle(view, Point::default());
        custom = Path::svg(&data)
            .map_err(|_| "Invalid QR SVG cell path")?
            .combine(&box_path, "intersect");
    }
    let (cx, cy, cw, ch) = (
        f(c"clear_x", 0.)?,
        f(c"clear_y", 0.)?,
        f(c"clear_width", 0.)?,
        f(c"clear_height", 0.)?,
    );
    if [cx, cy, cw, ch].iter().any(|&v| v < 0. || v.fract() != 0.) {
        return Err("QR clearance must use whole modules".into());
    }
    if cx + cw > side as f64 || cy + ch > side as f64 {
        return Err("QR clearance exceeds its symbol".into());
    }
    let mut positions = vec![];
    for y in 0..side {
        for x in 0..side {
            if (cx..cx + cw).contains(&(x as f64)) && (cy..cy + ch).contains(&(y as f64)) {
                if functions[(y * side + x) as usize] {
                    return Err("QR clearance overlaps a control pattern".into());
                }
            } else if qr.get_module(x, y) {
                positions.push(pt(
                    (x as f64 + quiet) * pixel + gap / 2.,
                    (y as f64 + quiet) * pixel + gap / 2.,
                ))
            }
        }
    }
    let join = continuous && gap == 0. && matches!(shape.as_str(), "square" | "rounded");
    let cells = Cells {
        kind: &shape,
        size: pixel - gap,
        rounding: if join { 0. } else { rounding },
        view,
        custom: &custom,
    };
    let mut path = cells.build(&positions);
    if continuous {
        path = path.simplified();
        if join {
            path = path.round_corners(rounding.min(pixel / 2.))
        }
    }
    let outline = f(c"outline_width", 0.)?;
    if outline < 0. {
        return Err("QR outline width must be non-negative".into());
    }
    if outline > 0. {
        path = path
            .expanded(outline / 2.)
            .combine(&path.expanded(-outline / 2.), "subtract")
    }
    let protect = Rect {
        x: f(c"protect_x", 0.)?,
        y: f(c"protect_y", 0.)?,
        width: f(c"protect_width", 0.)?,
        height: f(c"protect_height", 0.)?,
    };
    if protect
        .x
        .min(protect.y)
        .min(protect.width)
        .min(protect.height)
        < 0.
        || protect.x + protect.width > width
        || protect.y + protect.height > width
    {
        return Err("QR protected logo area must fit inside its width".into());
    }
    if protect.width > 0. && protect.height > 0. {
        let mut box_path = Path::default();
        box_path.rectangle(protect, Point::default());
        // Preserve cubic fillets when the logo already fits in a cleared area.
        if !path.combine(&box_path, "intersect").is_empty() {
            path = path.combine(&box_path, "subtract");
        }
    }
    l.push_path(path)?;
    Ok(1)
}
