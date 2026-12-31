//! Geometry and brush preparation are shared by the raster and GPU paths.
use super::{Raster, color, transform};
use crate::{
    geometry::{self, Path, Rect, metrics::Trim, pt},
    scene::{Clip, Layer, Shape, value::Value},
};
use glam::{Affine2, Vec2};
use regex::Regex;
use std::sync::LazyLock;
use tiny_skia as sk;

pub(super) fn translate(x: f64, y: f64) -> Affine2 {
    Affine2::from_translation(Vec2::new(x as f32, y as f32))
}
pub(crate) fn vector(v: &Value) -> [u8; 4] {
    color::parse(v.string()).unwrap_or([0; 4])
}
pub(super) fn pixel([r, g, b, a]: [u8; 4], opacity: f64) -> sk::Color {
    sk::Color::from_rgba8(b, g, r, (a as f64 * opacity.clamp(0., 1.)).round() as u8)
}
pub(super) fn solid(c: [u8; 4], opacity: f64) -> sk::Paint<'static> {
    let mut ink = sk::Paint::default();
    ink.set_color(pixel(c, opacity));
    ink
}
fn path(s: &Shape, kind: &str) -> Path {
    if let Some(path) = Path::decode(&s.data) {
        return path;
    }
    geometry::shapes::Shape {
        bounds: Rect {
            x: 0.,
            y: 0.,
            width: s.width,
            height: s.height,
        },
        radius: s.radius,
        inner_radius: s.inner_radius,
        outer_radius: s.outer_radius,
        roundness: s.roundness,
        points: s.points,
        inner_roundness: s.inner_roundness,
        outer_roundness: s.outer_roundness,
        rotation: s.shape_rotation,
    }
    .path(kind, s.data.string())
}
pub(super) fn mapped(p: &Path, matrix: Affine2) -> Path {
    let [a, b, c, d, x, y] = matrix.to_cols_array().map(f64::from);
    p.mapped(|p| pt(a * p.x + c * p.y + x, b * p.x + d * p.y + y))
}
pub(super) fn shape(p: &Layer) -> Path {
    let mut result = if p.kind.as_ref() == "Boolean" {
        let mut parts = p
            .operands
            .iter()
            .map(|op| mapped(&path(&op.shape, &op.name), op.transform.matrix()));
        let first = parts.next().unwrap_or_default();
        parts.fold(first, |prev, next| {
            prev.combine(&next, p.operation.string())
        })
    } else {
        path(&p.shape, &p.kind)
    };
    if p.trim_start != 0. || p.trim_end != 1. || p.trim_offset != 0. {
        let Trim { start, end } = Trim::new(p.trim_start, p.trim_end, p.trim_offset);
        if start == end {
            return Path::default();
        }
        if start > end {
            let tail = result.trim(0., end);
            result = result.trim(start, 1.);
            result.append(&tail);
        } else if start != 0. || end != 1. {
            result = result.trim(start, end)
        }
    }
    result
}
pub(super) fn rect(r: Rect, radius: f64) -> Path {
    let mut p = Path::default();
    if r.width > 0. && r.height > 0. {
        p.rectangle(r, pt(radius, radius))
    }
    p
}
pub(crate) fn stops(value: &str) -> Vec<(f32, [u8; 4])> {
    static STOP: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"(#[0-9A-Fa-f]{3,8})(?:\s+([0-9]+(?:\.[0-9]+)?)%)?").unwrap());
    let mut stops = STOP
        .captures_iter(value)
        .filter_map(|m| {
            let rgba = color::parse(&m[1])?;
            let at = m
                .get(2)
                .and_then(|v| v.as_str().parse::<f32>().ok())
                .map_or(-1., |v| v / 100.);
            Some((at, rgba))
        })
        .collect::<Vec<_>>();
    let count = stops.len().saturating_sub(1).max(1) as f32;
    for (i, (t, _)) in stops.iter_mut().enumerate() {
        if *t < 0. {
            *t = i as f32 / count
        }
        *t = t.clamp(0., 1.);
    }
    stops.sort_by(|a, b| a.0.total_cmp(&b.0));
    stops
}
#[derive(Clone, Debug)]
pub(crate) enum Gradient {
    Linear([f32; 2], [f32; 2]),
    Radial([f32; 2], f32),
}
type ColorStops = Vec<(f32, [u8; 4])>;

pub(crate) fn gradient(p: &Layer) -> Option<(Gradient, ColorStops)> {
    let raw = p.gradient.string();
    if raw.is_empty() {
        return None;
    }
    let stops = stops(raw);
    if stops.is_empty() {
        return None;
    }
    let or = |n: f64, v: f64| if n.is_finite() { n as f32 } else { v as f32 };
    let (w, h) = (p.shape.width, p.shape.height);
    let kind = if raw.starts_with("radial-gradient") {
        Gradient::Radial(
            [
                or(p.gradient_center_x, w / 2.),
                or(p.gradient_center_y, h / 2.),
            ],
            or(p.gradient_radius, w.max(h) / 2.).max(0.001),
        )
    } else {
        Gradient::Linear(
            [or(p.gradient_start_x, 0.), or(p.gradient_start_y, 0.)],
            [or(p.gradient_end_x, w), or(p.gradient_end_y, 0.)],
        )
    };
    Some((kind, stops))
}
fn brush(p: &Layer) -> sk::Paint<'static> {
    let mut fill = solid(vector(&p.colors.fill), p.opacity);
    if let Some((gradient, stops)) = gradient(p) {
        let stops = stops
            .into_iter()
            .map(|(t, c)| sk::GradientStop::new(t, pixel(c, p.opacity)))
            .collect();
        let point = |[x, y]: [f32; 2]| sk::Point::from_xy(x, y);
        let shader = match gradient {
            Gradient::Radial(center, r) => sk::RadialGradient::new(
                point(center),
                0.,
                point(center),
                r,
                stops,
                sk::SpreadMode::Pad,
                sk::Transform::identity(),
            ),
            Gradient::Linear(a, b) => sk::LinearGradient::new(
                point(a),
                point(b),
                stops,
                sk::SpreadMode::Pad,
                sk::Transform::identity(),
            ),
        };
        if let Some(shader) = shader {
            fill.shader = shader
        }
    }
    fill
}
pub(crate) fn pen(p: &Layer) -> ([u8; 4], sk::Stroke) {
    let mut color = vector(&p.colors.stroke);
    if color[3] == 0 {
        color = vector(&p.border_color)
    }
    let mut dash: Vec<_> = p
        .stroke_dash_array
        .iter()
        .map(|d| (d * p.stroke_width.min(1.)) as f32)
        .collect();
    if dash.len() % 2 == 1 {
        dash.push(p.stroke_width as f32)
    }
    let phase = (p.stroke_dash_offset * p.stroke_width.min(1.)) as f32;
    let stroke = sk::Stroke {
        width: p.stroke_width as f32,
        line_cap: match p.stroke_cap.string() {
            "round" => sk::LineCap::Round,
            "square" => sk::LineCap::Square,
            _ => sk::LineCap::Butt,
        },
        line_join: match p.stroke_join.string() {
            "round" => sk::LineJoin::Round,
            "bevel" => sk::LineJoin::Bevel,
            _ => sk::LineJoin::Miter,
        },
        miter_limit: 4.,
        dash: sk::StrokeDash::new(dash, phase),
    };
    (color, stroke)
}

pub(super) fn fill(
    canvas: &mut Raster,
    path: &Path,
    matrix: Affine2,
    color: [u8; 4],
    opacity: f64,
) {
    if color[3] == 0 || opacity <= 0. || !matrix.is_finite() {
        return;
    }
    if let Some(shape) = path.to_skia() {
        let rule = if path.winding() {
            sk::FillRule::Winding
        } else {
            sk::FillRule::EvenOdd
        };
        canvas.surface().fill_path(
            &shape,
            &solid(color, opacity),
            rule,
            transform(matrix),
            None,
        )
    }
}
pub(super) fn draw(canvas: &mut Raster, p: &Layer, matrix: Affine2, geometry: &Path) {
    if p.stroke_width <= 0.
        && p.gradient.string().is_empty()
        && vector(&p.shadow_color)[3] == 0
        && matrix.matrix2.x_axis.y == 0.
        && matrix.matrix2.y_axis.x == 0.
        && let Some(rect) = geometry.as_box()
    {
        box_fill(canvas, matrix, rect, vector(&p.colors.fill), p.opacity);
        return;
    }
    if (matrix.matrix2.x_axis.y != 0. || matrix.matrix2.y_axis.x != 0.)
        && p.kind.as_ref() == "Rectangle"
        && p.stroke_width > 0.
        && p.gradient.string().is_empty()
        && let Some(shape) = coverage(p, matrix, geometry)
    {
        analytic(canvas, p, shape);
        return;
    }
    let Some(path) = geometry.to_skia() else {
        return;
    };
    let rule = if geometry.winding() {
        sk::FillRule::Winding
    } else {
        sk::FillRule::EvenOdd
    };
    let shadow = vector(&p.shadow_color);
    if shadow[3] != 0 {
        let at = matrix * translate(p.shadow_offset_x, p.shadow_offset_y);
        if p.shadow_blur <= 0. {
            fill(canvas, geometry, at, shadow, p.opacity)
        } else {
            let mut layer = canvas.like();
            fill(&mut layer, geometry, at, shadow, p.opacity);
            canvas.composite(&layer.blurred(p.shadow_blur), 0);
        }
    }
    if vector(&p.colors.fill)[3] != 0 || !p.gradient.string().is_empty() {
        canvas
            .surface()
            .fill_path(&path, &brush(p), rule, transform(matrix), None)
    }
    if p.stroke_width > 0. {
        let (color, stroke) = pen(p);
        if color[3] != 0 {
            canvas.surface().stroke_path(
                &path,
                &solid(color, p.opacity),
                &stroke,
                transform(matrix),
                None,
            )
        }
    }
}
pub(super) fn mask_path(clip: &Clip) -> Path {
    let m = &clip.mask;
    let mut p = if let Some(path) = Path::decode(&m.data) {
        path
    } else if !m.data.string().is_empty() {
        Path::svg(m.data.string()).unwrap_or_else(|p| p)
    } else {
        geometry::shapes::Shape {
            bounds: Rect {
                width: m.width,
                height: m.height,
                ..Default::default()
            },
            radius: m.radius,
            points: 5,
            ..Default::default()
        }
        .path(m.shape.string(), "")
    };
    if m.expansion != 0. {
        p = p.expanded(m.expansion)
    }
    p
}
pub(super) fn masks(canvas: &mut Raster, masks: &[Clip], base: Affine2) {
    let mut combined: Option<Raster> = None;
    for clip in masks {
        let m = &clip.mask;
        let path = mask_path(clip);
        let mut layer = canvas.like();
        fill(&mut layer, &path, base * clip.matrix, [255; 4], m.opacity);
        let next = layer.blurred(m.feather);
        if let Some(dest) = combined.as_mut() {
            dest.combine_mask(&next, m.mode.string())
        } else {
            combined = Some(next)
        }
    }
    if let Some(mask) = combined {
        canvas.matte(&mask, 0)
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn gradient_defaults_and_alpha() {
        let list = stops("linear-gradient(#fff, #80334455 31%, #000)");
        assert_eq!(list.len(), 3);
        assert_eq!(list[1], (0.31, [51, 68, 85, 128]));
        assert_eq!(list[2].0, 1.);
    }
}

/// Integrate an axis-aligned solid over each pixel. Very small scales need
/// full device-space coverage even when a pixel centre lies outside the path.
fn box_fill(canvas: &mut Raster, m: Affine2, r: Rect, mut color: [u8; 4], opacity: f64) {
    use crate::paint::pack;
    let p = m.transform_point2(Vec2::new(r.x as f32, r.y as f32));
    let q = m.transform_point2(Vec2::new((r.x + r.width) as f32, (r.y + r.height) as f32));
    let lo = p.min(q).max(Vec2::ZERO);
    let hi = p.max(q).min(Vec2::new(canvas.w as f32, canvas.h as f32));
    if lo.cmpge(hi).any() {
        return;
    }
    let alpha = color[3] as f32 * opacity.clamp(0., 1.) as f32;
    let width = canvas.w as usize;
    let data = canvas.pixels_mut();
    let cover = |min: f32, max: f32, n: usize| max.min(n as f32 + 1.) - min.max(n as f32);
    for y in lo.y as usize..hi.y.ceil() as usize {
        let a = alpha * cover(lo.y, hi.y, y);
        let row = &mut data[y * width..(y + 1) * width];
        for (x, pixel) in row
            .iter_mut()
            .enumerate()
            .take(hi.x.ceil() as usize)
            .skip(lo.x as usize)
        {
            color[3] = (a * cover(lo.x, hi.x, x)).round() as u8;
            *pixel = crate::effects::over(*pixel, pack(color))
        }
    }
}

#[cfg(test)]
mod coverage_tests {
    use super::*;
    #[test]
    fn fractional_coverage_survives_minification() {
        let mut canvas = Raster::new(10, 10);
        let m = translate(2.65, 2.65) * Affine2::from_scale(Vec2::new(0.025, 0.05));
        box_fill(
            &mut canvas,
            m,
            Rect {
                width: 200.,
                height: 100.,
                ..Default::default()
            },
            [255; 4],
            1.,
        );
        assert_eq!(canvas.pixels()[42] >> 24, 89);
        assert_eq!(canvas.pixels()[22] >> 24, 31);
        assert_eq!(canvas.pixels()[43], u32::MAX);
    }
}

pub(crate) fn coverage(p: &Layer, matrix: Affine2, path: &Path) -> Option<geometry::Coverage> {
    if path.is_empty() || path.elements().len() > 2048 || vector(&p.shadow_color)[3] != 0 {
        return None;
    }
    let fill = (vector(&p.colors.fill)[3] != 0 || !p.gradient.string().is_empty())
        .then(|| mapped(path, matrix));
    let (color, style) = pen(p);
    let stroke = if p.stroke_width > 0. && color[3] > 0 {
        let scale = matrix
            .matrix2
            .x_axis
            .length()
            .max(matrix.matrix2.y_axis.length())
            .clamp(0.01, 32.);
        let center = path.to_skia()?;
        let line = if let Some(dashes) = &style.dash {
            center.dash(dashes, scale)?
        } else {
            center
        };
        let outline = line.stroke(&style, scale)?;
        Some(Path::from_skia_fill(&outline, transform(matrix), true))
    } else {
        None
    };
    geometry::Coverage::new(fill.as_ref(), stroke.as_ref())
}

// For transformed shapes a single fractional row can be important to the
// entire outline. Integrate in device coordinates, independent of stroke width.
fn analytic(canvas: &mut Raster, layer: &Layer, shape: geometry::Coverage) {
    let Some([left, top, w, h]) = shape.scissor(canvas.w, canvas.h) else {
        return;
    };
    let fill = vector(&layer.colors.fill);
    let (stroke, _) = pen(layer);
    let width = canvas.w as usize;
    let dest = canvas.pixels_mut();
    let tint = |mut color: [u8; 4], coverage: f32| {
        color[3] = (color[3] as f32 * layer.opacity as f32 * coverage).round() as u8;
        crate::paint::pack(color)
    };
    for y in top..top + h {
        for x in left..left + w {
            let [base, outline] = shape.at(x, y);
            let pixel = &mut dest[y as usize * width + x as usize];
            *pixel = crate::effects::over(
                crate::effects::over(*pixel, tint(fill, base)),
                tint(stroke, outline),
            )
        }
    }
}
