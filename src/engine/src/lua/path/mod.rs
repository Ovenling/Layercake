//! Lua path handles share immutable geometry until a builder method edits it.
use super::{RefCell, json, stack::*};
use crate::geometry::{
    Path, Point, Rect, connectors::Connector, pt, shapes::Diagram, transform::Transform,
};
use std::{ffi::CStr, rc::Rc};
mod cells;
mod morph;

impl Stack<'_> {
    pub(super) fn coordinate(&self, i: i32) -> Result<f64> {
        let v = self.numeric(i)?;
        if v.is_finite() {
            Ok(v)
        } else {
            Err("path coordinates must be finite".into())
        }
    }
    pub(super) fn field_number(&self, i: i32, key: &CStr, default: f64) -> Result<f64> {
        if self.absent(i) {
            return Ok(default);
        }
        self.get(i, key)?;
        let v = if self.absent(-1) {
            default
        } else {
            self.coordinate(-1)?
        };
        self.pop(1);
        Ok(v)
    }
    pub(super) fn field_string(&self, i: i32, key: &CStr, default: &str) -> Result<String> {
        if self.absent(i) {
            return Ok(default.into());
        }
        self.get(i, key)?;
        let v = if self.absent(-1) {
            default.to_owned()
        } else {
            self.utf8(-1)?.to_owned()
        };
        self.pop(1);
        Ok(v)
    }
    pub(super) fn field_bool(&self, i: i32, key: &CStr, default: bool) -> Result<bool> {
        if self.absent(i) {
            return Ok(default);
        }
        self.get(i, key)?;
        let v = if self.absent(-1) {
            default
        } else if self.kind(-1) == BOOLEAN {
            self.boolean(-1)
        } else {
            return Err(format!("{} must be boolean", key.to_string_lossy()));
        };
        self.pop(1);
        Ok(v)
    }
    fn builder(&self, i: i32) -> Result<Rc<RefCell<Path>>> {
        self.user(i)
            .ok_or_else(|| format!("bad argument #{i} (Layercake.Path expected)"))
    }
    pub(super) fn path(&self, i: i32) -> Result<Path> {
        Ok(self.builder(i)?.borrow().clone())
    }

    pub(super) fn push_path(&self, p: Path) -> Result<()> {
        let name = c"Layercake.Path";
        // Reuse one method table per VM even for particle-heavy scenes.
        if !self.methods(name) {
            for &key in &[
                "clear",
                "move_to",
                "line_to",
                "quad_to",
                "cubic_to",
                "close",
                "length",
                "clone",
                "sample",
                "rotate_x",
                "bounds",
                "contains_rect",
                "united",
                "subtracted",
                "transformed",
                "clip_rect",
            ] {
                self.native(key, &format!("path.{key}"))?;
            }
        }
        self.push_user(name, RefCell::new(p), &[]);
        Ok(())
    }
}
fn rectangle(l: &Stack<'_>) -> Result<Rect> {
    let rect = Rect {
        x: l.coordinate(2)?,
        y: l.coordinate(3)?,
        width: l.coordinate(4)?,
        height: l.coordinate(5)?,
    };
    if rect.width < 0. || rect.height < 0. {
        return Err("path rectangle dimensions must be non-negative".into());
    }
    Ok(rect)
}
fn rect_table(l: &Stack<'_>, i: i32) -> Result<Rect> {
    l.required_table(i)?;
    Ok(Rect {
        x: l.field_number(i, c"x", 0.)?,
        y: l.field_number(i, c"y", 0.)?,
        width: l.field_number(i, c"width", 0.)?,
        height: l.field_number(i, c"height", 0.)?,
    })
}
fn valid_rect(r: Rect) -> bool {
    r.x.abs() <= 1e9
        && r.y.abs() <= 1e9
        && (0.0..=1e9).contains(&r.width)
        && (0.0..=1e9).contains(&r.height)
}

fn method(l: &Stack<'_>, name: &str) -> Result<i32> {
    let pair = |i| Ok::<_, String>(pt(l.coordinate(i)?, l.coordinate(i + 1)?));
    if matches!(
        name,
        "clear" | "move_to" | "line_to" | "quad_to" | "cubic_to" | "close"
    ) {
        let handle = l.builder(1)?;
        {
            let mut p = handle.borrow_mut();
            match name {
                "clear" => p.clear(),
                "move_to" => p.move_to(pair(2)?),
                "line_to" => p.line_to(pair(2)?),
                "quad_to" => p.quad_to(pair(2)?, pair(4)?),
                "cubic_to" => p.cubic_to(pair(2)?, pair(4)?, pair(6)?),
                _ => p.close(),
            }
        }
        l.truncate(1);
        return Ok(1);
    }
    let path = l.path(1)?;
    match name {
        "length" => l.push_number(path.length()),
        "clone" => l.push_path(path)?,
        "bounds" => {
            let r = path.bounds();
            l.push_json(&json!({"x":r.x,"y":r.y,"width":r.width,"height":r.height}))?
        }
        "contains_rect" | "clip_rect" => {
            let r = rectangle(l)?;
            let mut b = Path::default();
            b.rectangle(r, pt(0., 0.));
            if name == "contains_rect" {
                l.push_bool(
                    r.width > 0. && r.height > 0. && b.combine(&path, "subtract").is_empty(),
                )
            } else {
                l.push_path(path.combine(&b, name))?
            }
        }
        "united" | "subtracted" => l.push_path(path.combine(&l.path(2)?, name))?,
        "transformed" => {
            l.required_table(2)?;
            let f = |k, v| l.field_number(2, k, v);
            let transform = Transform {
                position: pt(f(c"x", 0.)?, f(c"y", 0.)?),
                anchor: pt(f(c"anchor_x", 0.)?, f(c"anchor_y", 0.)?),
                scale: pt(f(c"scale_x", 1.)?, f(c"scale_y", 1.)?),
                degrees: f(c"rotation", 0.)?,
            };
            l.push_path(path.transformed(transform))?
        }
        "sample" => {
            if !l.absent(3) {
                l.required_table(3)?
            }
            let q = l.coordinate(2)?.clamp(0., 1.);
            if !path.length().is_finite() {
                return Err("path length exceeds the finite numeric range".into());
            }
            let sample = path.sample(q, l.field_bool(3, c"constant_speed", true)?);
            let mut info = json!({"x":sample.point.x,"y":sample.point.y});
            if l.field_bool(3, c"rotate", true)? {
                info["rotation"] =
                    (sample.rotation + l.field_number(3, c"rotation_offset", 0.)?).into()
            }
            l.push_json(&info)?
        }
        "rotate_x" => {
            let n = |i, d| if l.absent(i) { Ok(d) } else { l.coordinate(i) };
            l.push_path(path.projected_x(
                l.coordinate(2)?,
                pair(3)?,
                n(5, 1024.)?,
                n(6, 0.)?,
                n(7, 0.)?,
            )?)?
        }
        _ => return Err("Unknown path operation".into()),
    }
    Ok(1)
}

pub(super) fn call(l: &Stack<'_>, name: &str) -> Result<i32> {
    if let Some(op) = name.strip_prefix("path.") {
        return method(l, op);
    }
    let mut p = Path::default();
    match name {
        "path" => p.move_to(pt(0., 0.)),
        "polyline" => {
            l.required_table(1)?;
            let count = l.length(1);
            if !count.is_multiple_of(2) {
                return Err("polyline requires x,y pairs".into());
            }
            if !l.absent(2) && l.kind(2) != BOOLEAN {
                return Err("polyline closed must be boolean".into());
            }
            let mut points = vec![];
            for i in (1..=count as i64).step_by(2) {
                l.at(1, i);
                l.at(1, i + 1);
                points.push(pt(l.coordinate(-2)?, l.coordinate(-1)?));
                l.pop(2)
            }
            p.polyline(&points, l.boolean(2))
        }
        "_path_from_svg" => {
            p = Path::svg(l.utf8(1)?)
                .ok()
                .filter(|p| !p.is_empty())
                .ok_or("Invalid or empty SVG path")?;
        }
        "_path_label_gap" | "_path_rect_gaps" => {
            p = if l.kind(1) == USERDATA {
                l.path(1)?
            } else {
                Path::svg(l.utf8(1)?).map_err(|_| "Invalid connector path")?
            };
            if name == "_path_label_gap" {
                let (width, height, pad) = (l.coordinate(2)?, l.coordinate(3)?, l.coordinate(4)?);
                if width.min(height).min(pad) < 0. {
                    return Err("connector label bounds must be non-negative".into());
                }
                let (out, c) = p.label_gap(width, height, pad);
                l.push_path(out)?;
                l.push_number(c.x);
                l.push_number(c.y);
                return Ok(3);
            }
            l.required_table(2)?;
            if l.length(2) > 512 {
                return Err("path label gaps exceed 512 rectangles".into());
            }
            let progress = if l.absent(3) { 1. } else { l.coordinate(3)? };
            if !(0.0..=1.).contains(&progress) {
                return Err("path reveal progress must be between 0 and 1".into());
            }
            let mut boxes = vec![];
            for i in 1..=l.length(2) {
                l.at(2, i as i64);
                let b = rect_table(l, -1)?;
                l.pop(1);
                if !valid_rect(b) {
                    return Err("invalid path label rectangle bounds".into());
                }
                if b.width > 0. && b.height > 0. {
                    boxes.push(b)
                }
            }
            p = p.gaps(&boxes, progress);
        }
        "connector" => return connector(l),
        "diagram_shape" => return diagram(l),
        "morph" | "morph.sample" => return morph::call(l, name),
        "_lucide_path" => return icon(l),
        "_qr_path" | "_qr_matrix" => return cells::call(l, name),
        _ => return Err(format!("Unknown geometry helper: {name}")),
    }
    l.push_path(p)?;
    Ok(1)
}
fn diagram(l: &Stack<'_>) -> Result<i32> {
    l.options(2)?;
    let f = |k, v| l.field_number(2, k, v);
    let width = f(c"width", 160.)?;
    let height = f(c"height", 100.)?;
    if width.min(height) <= 0. || width.max(height) > 1e9 {
        return Err("diagram dimensions must be positive and at most 1e9".into());
    }
    let half = width.min(height) / 2.;
    let options = Diagram {
        width,
        height,
        inset: f(c"inset", width * 0.2)?,
        depth: f(c"depth", height * 0.2)?,
        radius: f(c"radius", half.min(12.))?,
        shaft: f(c"shaft", 0.4)?,
        tail: f(c"tail", 0.3)?,
    };
    if !(0.0..=width / 2.).contains(&options.inset)
        || !(0.0..=height / 2.).contains(&options.depth)
        || !(0.0..=half).contains(&options.radius)
        || options.shaft <= 0.
        || options.shaft > 1.
        || !(0.0..=1.).contains(&options.tail)
    {
        return Err("invalid diagram inset, depth, radius, shaft or tail".into());
    }
    let (mut body, mut detail) = (Path::default(), Path::default());
    if !options.build(l.utf8(1)?, &mut body, &mut detail) {
        return Err("unknown diagram shape".into());
    }
    l.push_path(body)?;
    l.push_path(detail)?;
    Ok(2)
}
fn anchor(l: &Stack<'_>, i: i32) -> Result<Point> {
    let b = rect_table(l, i)?;
    let ax = l.field_number(i, c"anchor_x", 0.5)?;
    let ay = l.field_number(i, c"anchor_y", 0.5)?;
    if !valid_rect(b) || !(0.0..=1.).contains(&ax) || !(0.0..=1.).contains(&ay) {
        return Err("invalid connector anchor bounds".into());
    }
    Ok(pt(b.x + ax * b.width, b.y + ay * b.height))
}
fn connector(l: &Stack<'_>) -> Result<i32> {
    let (from, to) = (anchor(l, 1)?, anchor(l, 2)?);
    l.options(3)?;
    let f = |k, v| l.field_number(3, k, v);
    let choice = |k, choices: &[&str], error: &str| -> Result<String> {
        let v = l.field_string(3, k, choices[0])?;
        if choices.contains(&v.as_str()) {
            Ok(v)
        } else {
            Err(error.to_owned())
        }
    };
    let kind = choice(
        c"kind",
        &["straight", "elbow", "curve"],
        "connector kind must be straight, elbow or curve",
    )?;
    let axis = choice(
        c"axis",
        &["horizontal", "vertical"],
        "connector axis must be horizontal or vertical",
    )?;
    let heads = choice(
        c"arrowheads",
        &["end", "start", "none", "both"],
        "arrowheads must be none, start, end or both",
    )?;
    let animation = choice(
        c"animation",
        &["none", "dashes", "circle", "rectangle", "rhombus"],
        "connector animation must be none, dashes, circle, rectangle or rhombus",
    )?;
    let direction = choice(
        c"direction",
        &["forward", "reverse", "center-out", "center-in"],
        "direction must be forward, reverse, center-out or center-in",
    )?;
    let options = Connector {
        from,
        to,
        kind: kind.as_str(),
        animation: animation.as_str(),
        direction: direction.as_str(),
        progress: f(c"progress", 1.)?.clamp(0., 1.),
        bend: f(c"bend", 0.5)?,
        head_length: f(c"head_length", 12.)?,
        head_width: f(c"head_width", 10.)?,
        time: f(c"time", 0.)?,
        period: f(c"period", 2.)?,
        size: f(c"size", 10.)?,
        spacing: f(c"spacing", 40.)?,
        dash: f(c"dash_length", 16.)?,
        horizontal: axis == "horizontal",
        start_head: matches!(heads.as_str(), "start" | "both"),
        end_head: matches!(heads.as_str(), "end" | "both"),
    };
    if !(0.0..=1.).contains(&options.bend)
        || !(0.0..=1e9).contains(&options.head_length)
        || !(0.0..=1e9).contains(&options.head_width)
    {
        return Err("invalid connector bend or arrowhead size".into());
    }
    if options
        .period
        .min(options.size)
        .min(options.spacing)
        .min(options.dash)
        <= 0.
        || options.size > 1e9
        || options.dash > options.spacing
        || !(options.time / options.period).is_finite()
    {
        return Err("invalid connector animation period, size, spacing or dash length".into());
    }
    let mut parts: [Path; 3] = Default::default();
    let [shaft, arrow, flow] = &mut parts;
    if !options.build(shaft, arrow, flow) {
        return Err("connector animation exceeds 4096 dashes per branch; increase spacing".into());
    }
    for p in parts {
        l.push_path(p)?
    }
    Ok(3)
}

fn icon(l: &Stack<'_>) -> Result<i32> {
    let name = l.utf8(1)?;
    let svg = crate::bundle::icon(&format!("{name}.svg"))
        .ok_or_else(|| format!("Unknown Lucide icon: {name}"))?;
    let xml = roxmltree::Document::parse(std::str::from_utf8(svg).map_err(|e| e.to_string())?)
        .map_err(|e| e.to_string())?;
    let (mut stroke, mut fill) = (Path::default(), Path::default());
    for e in xml.descendants().filter(|n| n.is_element()) {
        let tag = e.tag_name().name();
        let number = |k| {
            e.attribute(k)
                .and_then(|v| v.parse::<f64>().ok())
                .unwrap_or_default()
        };
        let mut p = Path::default();
        match tag {
            "path" => {
                p = Path::svg(e.attribute("d").unwrap_or(""))
                    .map_err(|_| "Invalid bundled Lucide path")?
            }
            "circle" | "ellipse" => {
                let rx = number(if tag == "circle" { "r" } else { "rx" });
                let ry = number(if tag == "circle" { "r" } else { "ry" });
                p.ellipse(Rect {
                    x: number("cx") - rx,
                    y: number("cy") - ry,
                    width: rx * 2.,
                    height: ry * 2.,
                })
            }
            "rect" => {
                let rx = number("rx");
                let ry = if e.has_attribute("ry") {
                    number("ry")
                } else {
                    rx
                };
                p.rectangle(
                    Rect {
                        x: number("x"),
                        y: number("y"),
                        width: number("width"),
                        height: number("height"),
                    },
                    pt(rx, ry),
                )
            }
            "line" => {
                p.move_to(pt(number("x1"), number("y1")));
                p.line_to(pt(number("x2"), number("y2")))
            }
            "polyline" | "polygon" => {
                let coords = e
                    .attribute("points")
                    .unwrap_or("")
                    .split(|c: char| c == ',' || c.is_whitespace())
                    .filter_map(|v| v.parse::<f64>().ok())
                    .collect::<Vec<_>>();
                p.extend_polyline(
                    coords.chunks_exact(2).map(|xy| pt(xy[0], xy[1])),
                    tag == "polygon",
                )
            }
            _ => continue,
        }
        stroke.append(&p);
        if e.attribute("fill")
            .is_some_and(|s| s != "none" && !s.is_empty())
        {
            fill.append(&p)
        }
    }
    if stroke.is_empty() {
        return Err("Invalid bundled Lucide icon".into());
    }
    l.push_path(stroke)?;
    l.push_path(fill)?;
    Ok(2)
}
