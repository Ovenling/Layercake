//! Text selection is sampled at the authored frame. Cursor ranges in
//! captions are UTF-16; all other text units are lines, words or graphemes.
use super::*;
use crate::{
    paint::{
        Raster, color,
        shapes::{fill, mapped, rect, translate, vector},
    },
    scene::{Layer, value::Value},
};
use glam::{Affine2, Vec2};
use std::sync::LazyLock;

#[derive(Clone)]
pub(crate) struct Ink {
    pub path: Outline,
    colors: Vec<color_glyph::Layer>,
    pub transform: Affine2,
    pub color: [u8; 4],
    pub opacity: f64,
}
impl Ink {
    pub(crate) fn bounds(&self) -> impl Iterator<Item = Rect> + '_ {
        (!self.path.is_empty())
            .then(|| self.path.bounds())
            .into_iter()
            .chain(self.colors.iter().map(color_glyph::Layer::bounds))
    }
}
#[derive(Clone, Copy)]
struct Selection {
    selector: f64,
    start: f64,
    end: f64,
    offset: f64,
}
impl Selection {
    fn new(p: &Layer) -> Self {
        Self {
            selector: p.selector,
            start: p.selector_start,
            end: p.selector_end,
            offset: p.selector_offset,
        }
    }
    fn weight(self, p: &Layer, index: usize, count: usize) -> f64 {
        if index >= count || !self.offset.is_finite() {
            return 0.;
        }
        let n = count as f64;
        let amount = |a: f64, b: f64| {
            if !a.is_finite() || !b.is_finite() {
                return 0.;
            }
            if (b - a).abs() >= n {
                return 1.;
            }
            let span = (b - a).rem_euclid(n);
            let at = (index as f64 + 0.5 - a - self.offset).rem_euclid(n);
            if at >= span {
                return 0.;
            }
            if p.selector_smoothness <= 0. {
                return 1.;
            }
            (at.min(span - at) / (p.selector_smoothness * 0.5).max(1e-6)).clamp(0., 1.)
        };
        let mut v = self.selector;
        if v != -1. {
            if p.selector_cycle && v >= 1. {
                v = (v - 1.) % (n + 1.) + 1.
            }
            if !(1.0..=n).contains(&v) {
                return 0.;
            }
            let i = v.floor();
            amount(i - 1., i) * (1. - v.fract()) + amount(i, i + 1.) * v.fract()
        } else if p.selector_unit.string().is_empty() {
            1.
        } else {
            amount(
                self.start,
                if self.end.is_infinite() { n } else { self.end },
            )
        }
    }
    fn samples(p: &Layer) -> Vec<(Self, f64)> {
        let mut items = vec![];
        let mut total = 0.;
        for value in p.selector_background_samples.array().unwrap_or_default() {
            if let Some(o) = value.object() {
                let n = |k: &str, d| o.get(k).and_then(Value::number).unwrap_or(d);
                let w = n("weight", 0.);
                if !w.is_finite() || w <= 0. {
                    continue;
                }
                total += w;
                items.push((
                    Self {
                        selector: n("selector", -1.),
                        start: n("selector-start", 0.),
                        end: n("selector-end", f64::INFINITY),
                        offset: n("selector-offset", 0.),
                    },
                    w,
                ));
            }
        }
        if items.is_empty() {
            return vec![(Self::new(p), 1.)];
        }
        for (_, w) in &mut items {
            *w /= total
        }
        items
    }
}
fn aligned(mode: &str, space: f64) -> f64 {
    match mode {
        "center" => space / 2.,
        "right" | "bottom" | "end" => space,
        _ => 0.,
    }
}
fn compose(position: Point, rotation: f64, scale: f64) -> Affine2 {
    Affine2::from_scale_angle_translation(
        Vec2::splat(scale as f32),
        rotation.to_radians() as f32,
        Vec2::new(position.x as f32, position.y as f32),
    )
}
fn color_at(p: &Layer, weight: f64) -> [u8; 4] {
    let from = vector(&p.colors.color);
    let Some(to) = color::parse(p.animate_color.string()) else {
        return from;
    };
    std::array::from_fn(|i| {
        (from[i] as f64 + (to[i] as f64 - from[i] as f64) * weight).round() as u8
    })
}
fn unit_ink(p: &Layer, shape: &Shaped, transform: Affine2, weight: f64, x: f64, y: f64) -> Ink {
    Ink {
        path: shape.outline(),
        colors: shape.color_layers(),
        transform: transform * translate(x, y),
        color: color_at(p, weight),
        opacity: 1. + (p.animate_opacity - 1.) * weight,
    }
}
fn lines(p: &Layer, font: &Font) -> Result<Vec<String>, String> {
    static WORDS: LazyLock<regex::Regex> =
        LazyLock::new(|| regex::Regex::new(r"\S+\s*|\s+").unwrap());
    let mut out = vec![];
    let wrap = p.wrap.string();
    let w = p.shape.width;
    for para in p.text.string().split('\n') {
        if wrap == "none" || w <= 0. {
            out.push(para.to_string());
            continue;
        }
        let mut line = String::new();
        let parts: Vec<_> = if wrap == "anywhere" {
            para.graphemes(true).collect()
        } else {
            WORDS.find_iter(para).map(|m| m.as_str()).collect()
        };
        for part in parts {
            let n = line.len();
            line.push_str(part);
            if n > 0 && width(line.trim(), font)? > w {
                out.push(line[..n].trim().to_string());
                line.clear();
                line.push_str(part)
            }
        }
        out.push(line.trim().to_owned())
    }
    if p.max_lines > 0 {
        out.truncate(p.max_lines as usize)
    }
    Ok(out)
}

struct SelectionBox {
    index: usize,
    outline: Outline,
}
fn union(a: Rect, b: Rect) -> Rect {
    let x = a.x.min(b.x);
    let y = a.y.min(b.y);
    Rect {
        x,
        y,
        width: (a.x + a.width).max(b.x + b.width) - x,
        height: (a.y + a.height).max(b.y + b.height) - y,
    }
}
fn selected_boxes(p: &Layer, source: &[SelectionBox], count: usize, out: &mut Vec<Ink>) {
    let color = vector(&p.animate_background_color);
    if color[3] == 0 || source.is_empty() {
        return;
    }
    let samples = Selection::samples(p);
    let radius = p.animate_background_radius.max(0.);
    let ink = |path, opacity| Ink {
        path,
        colors: vec![],
        color,
        transform: Affine2::IDENTITY,
        opacity,
    };
    if p.selector_background_transition.string() == "move" {
        let mut weight = 0.;
        let mut visible = 0.;
        let mut sum = [0.; 4];
        for (selection, factor) in samples {
            let mut strength = 0f64;
            let mut combined = None;
            let mut total = 0.;
            let mut coords = [0.; 4];
            for b in source {
                let k = selection.weight(p, b.index, count);
                if k <= 0. || b.outline.is_empty() {
                    continue;
                }
                let r = b.outline.bounds();
                if selection.selector != -1. {
                    total += k;
                    for (d, v) in coords.iter_mut().zip([r.x, r.y, r.width, r.height]) {
                        *d += k * v
                    }
                } else {
                    combined = Some(combined.map_or(r, |prev| union(prev, r)));
                    strength = strength.max(k)
                }
            }
            if let Some(r) = combined {
                coords = [r.x, r.y, r.width, r.height]
            } else if total > 0. {
                coords = coords.map(|v| v / total);
                strength = total.min(1.)
            } else {
                continue;
            }
            visible += factor * strength;
            weight += factor;
            for i in 0..4 {
                sum[i] += factor * coords[i]
            }
        }
        if visible > 0. && weight > 0. {
            let [x, y, width, height] = sum.map(|n| n / weight);
            out.push(ink(
                rect(
                    Rect {
                        x,
                        y,
                        width,
                        height,
                    },
                    radius,
                ),
                visible.min(1.),
            ))
        }
        return;
    }
    // A stack of nested unions represents the maximum coverage without
    // drawing the overlapping parts of adjacent selectors twice.
    let mut levels: Vec<(f64, Outline)> = vec![];
    for b in source {
        let opacity = samples
            .iter()
            .map(|(s, w)| w * s.weight(p, b.index, count))
            .sum::<f64>()
            .min(1.);
        if opacity <= 0. {
            continue;
        }
        let path = if radius <= 0. {
            b.outline.clone()
        } else {
            b.outline.rounded_background(radius)
        };
        if let Some((_, merged)) = levels.iter_mut().find(|(v, _)| (*v - opacity).abs() < 1e-7) {
            merged.append(&path)
        } else {
            levels.push((opacity, path))
        }
    }
    levels.sort_by(|a, b| a.0.total_cmp(&b.0));
    let mut covered = Outline::with_rule(true);
    for (_, path) in levels.iter_mut().rev() {
        covered.append(path);
        *path = covered.clone()
    }
    let alpha = p.opacity * f64::from(color[3]) / 255.;
    let mut old = 0.;
    for (level, path) in levels {
        out.push(ink(path, (level - old) / (1. - old * alpha)));
        old = level;
    }
}
fn push_bounds(boxes: &mut Vec<SelectionBox>, index: usize, p: &Layer, matrix: Affine2, b: Rect) {
    let pad_x = p.animate_background_padding_x.max(0.);
    let pad_y = p.animate_background_padding_y.max(0.);
    let path = rect(
        Rect {
            x: b.x - pad_x,
            y: b.y - pad_y,
            width: b.width + 2. * pad_x,
            height: b.height + 2. * pad_y,
        },
        0.,
    );
    boxes.push(SelectionBox {
        index,
        outline: mapped(&path, matrix),
    })
}
fn animation(p: &Layer, x: f64, y: f64, angle: f64, k: f64) -> Affine2 {
    compose(
        pt(x + p.animate_x * k, y + p.animate_y * k),
        angle + p.animate_rotation * k,
        1. + (p.animate_scale - 1.) * k,
    )
}
fn on_path(p: &Layer, font: &Font) -> Result<Vec<Ink>, String> {
    let path = Outline::decode(&p.shape.data)
        .unwrap_or_else(|| Outline::svg(p.shape.data.string()).unwrap_or_default());
    let length = path.length();
    if length <= 0. {
        return Ok(vec![]);
    }
    let units = p
        .text
        .string()
        .graphemes(true)
        .map(|g| shape(g, font, true))
        .collect::<Result<Vec<_>, _>>()?;
    let advance = units.iter().map(|g| g.width).sum::<f64>();
    let mut cursor = p.path_offset + aligned(p.path_align.string(), length - advance);
    let reverse = p.path_side.string() == "reverse";
    let mut marks = vec![];
    let mut glyphs = vec![];
    let selected = vector(&p.animate_background_color)[3] != 0;
    for (index, s) in units.iter().enumerate() {
        let k = Selection::new(p).weight(p, index, units.len());
        let distance = cursor + s.width / 2.;
        let at = path.sample_distance(if reverse { length - distance } else { distance }, true);
        let transform = animation(
            p,
            at.point.x,
            at.point.y,
            at.rotation + if reverse { 180. } else { 0. },
            k,
        );
        let (x, y) = (-s.width / 2., -s.ascent / 2.);
        if selected {
            push_bounds(
                &mut marks,
                index,
                p,
                transform,
                Rect {
                    x,
                    y,
                    width: s.width,
                    height: s.height(),
                },
            )
        }
        glyphs.push(unit_ink(p, s, transform, k, x, y));
        cursor += s.width + p.animate_tracking * k;
    }
    let mut out = vec![];
    selected_boxes(p, &marks, units.len(), &mut out);
    out.extend(glyphs);
    Ok(out)
}
fn plain(p: &Layer, font: &Font) -> Result<Vec<Ink>, String> {
    static WORDS: LazyLock<regex::Regex> = LazyLock::new(|| regex::Regex::new(r"\S+|\s+").unwrap());
    let mut out = vec![];
    let all = lines(p, font)?;
    let unit = p.selector_unit.string();
    let metrics = shape("", font, false)?;
    let lh = if p.line_height > 0. {
        p.line_height
    } else {
        metrics.height() * 1.15
    };
    let top = aligned(
        p.vertical_align.string(),
        p.shape.height - lh * all.len() as f64,
    );
    let count = all
        .iter()
        .map(|s| match unit {
            "" | "line" => 1,
            "word" => s.split_whitespace().count(),
            _ => s.graphemes(true).count(),
        })
        .sum();
    let mut index = 0;
    let mut glyphs = vec![];
    let mut marks = vec![];
    let mut block = Outline::with_rule(true);
    let bg = vector(&p.colors.background_color);
    let selected = vector(&p.animate_background_color)[3] != 0;
    let finish = |out: &mut Vec<Ink>, block: &mut Outline| {
        if block.is_empty() {
            return;
        }
        let path = block.rounded_background(p.background_radius);
        out.push(Ink {
            path,
            colors: vec![],
            transform: Affine2::IDENTITY,
            color: bg,
            opacity: 1.,
        });
        *block = Outline::with_rule(true)
    };
    let extra = (lh - metrics.height()) / 2.;
    for (i, line) in all.iter().enumerate() {
        let w = width(line, font)?;
        let mut x = aligned(p.text_align.string(), p.shape.width - w);
        let y = top + i as f64 * lh;
        if bg[3] != 0 && p.kind.as_ref() == "Text" {
            if line.trim().is_empty() {
                finish(&mut out, &mut block)
            } else {
                let (px, py) = (
                    p.background_padding_x.max(0.),
                    p.background_padding_y.max(0.),
                );
                block.rectangle(
                    Rect {
                        x: x - px,
                        y: y - extra - py,
                        width: w + 2. * px,
                        height: lh + 2. * py,
                    },
                    Point::default(),
                )
            }
        }
        let pieces: Vec<_> = match unit {
            "" | "line" => vec![line.as_str()],
            "word" => WORDS.find_iter(line).map(|m| m.as_str()).collect(),
            _ => line.graphemes(true).collect(),
        };
        for text in pieces {
            let selectable = unit != "word" || !text.trim().is_empty();
            let k = if selectable {
                Selection::new(p).weight(p, index, count)
            } else {
                0.
            };
            let s = shape(text, font, true)?;
            let matrix = animation(p, x, y + metrics.ascent, 0., k);
            if selectable && selected && !text.is_empty() {
                push_bounds(
                    &mut marks,
                    index,
                    p,
                    matrix,
                    Rect {
                        x: 0.,
                        y: -metrics.ascent - extra,
                        width: s.width,
                        height: lh,
                    },
                )
            }
            glyphs.push(unit_ink(p, &s, matrix, k, 0., -s.ascent));
            x += s.width + p.animate_tracking * k;
            index += usize::from(selectable)
        }
    }
    finish(&mut out, &mut block);
    selected_boxes(p, &marks, count, &mut out);
    out.extend(glyphs);
    Ok(out)
}
fn rich_text(p: &Layer, font: &Font) -> Result<Vec<Ink>, String> {
    let base = rich::Style::new(font.clone(), vector(&p.colors.color));
    let lines = rich::layout(p.text.string(), &base, p.shape.width)?;
    let lh = if p.line_height > 0. {
        p.line_height
    } else {
        font.size * 1.2
    };
    let top = aligned(
        p.vertical_align.string(),
        p.shape.height - lh * lines.len() as f64,
    );
    let spans = p.colors.caption_word_spans.array().unwrap_or_default();
    let mut out = vec![];
    for (i, line) in lines.into_iter().enumerate() {
        let left = aligned(p.text_align.string(), p.shape.width - line.width);
        let baseline = top + i as f64 * lh + (lh - font.size) * 0.5 + font.size * 0.85;
        for part in line.parts {
            let style = part.style;
            let shaped = shape(&part.text, &style.font, true)?;
            let x = left + part.x;
            let y = baseline - shaped.ascent + style.shift;
            let ink = |path, colors, transform, opacity| Ink {
                path,
                colors,
                transform,
                opacity,
                color: style.color,
            };
            if spans.is_empty() {
                out.push(ink(
                    shaped.outline(),
                    shaped.color_layers(),
                    translate(x, y),
                    1.,
                ))
            } else {
                let mut cursor = part.offset;
                for g in &shaped.glyphs {
                    let mut alpha = 1.;
                    let mut offset = 0.;
                    for span in spans {
                        let Some(o) = span.object() else { continue };
                        let n = |key: &str, d: f64| o.get(key).and_then(Value::number).unwrap_or(d);
                        let start = n("start", -1.) as i64;
                        if start >= 0
                            && cursor as i64 >= start
                            && (cursor as i64) < start.saturating_add(n("length", 0.) as i64)
                        {
                            offset = n("offset_y", 0.);
                            alpha = n("opacity", 1.).clamp(0., 1.);
                            break;
                        }
                    }
                    cursor += part.text[g.bytes.clone()].encode_utf16().count();
                    out.push(ink(
                        g.path.clone(),
                        g.colors.clone(),
                        translate(x, y + offset),
                        alpha,
                    ))
                }
            }
            for (visible, dy) in [(style.underline, 0.08), (style.strike, -0.32)] {
                if visible {
                    out.push(ink(
                        rect(
                            Rect {
                                x,
                                y: baseline + dy * style.font.size,
                                width: part.width,
                                height: (style.font.size / 17.).max(1.),
                            },
                            0.,
                        ),
                        vec![],
                        Affine2::IDENTITY,
                        1.,
                    ))
                }
            }
        }
    }
    Ok(out)
}
pub(crate) fn prepare(p: &Layer) -> Result<Vec<Ink>, String> {
    let font = Font {
        family: p.font_family.string().to_owned(),
        size: p.font_size.round().max(1.),
        weight: p.font_weight.clamp(1, 1000) as u16,
        italic: matches!(p.font_style.string(), "italic" | "oblique"),
        spacing: p.letter_spacing,
        stretch: 1.,
        ligatures: p.font_ligatures,
    };
    match p.kind.as_ref() {
        "TextPath" => on_path(p, &font),
        "RichText"
            if p.selector_unit.string().is_empty()
                || p.colors
                    .caption_word_spans
                    .array()
                    .is_some_and(|v| !v.is_empty()) =>
        {
            rich_text(p, &font)
        }
        _ => plain(p, &font),
    }
}
pub(crate) fn draw(canvas: &mut Raster, p: &Layer, matrix: Affine2, ink: &[Ink]) {
    for item in ink {
        fill(
            canvas,
            &item.path,
            matrix * item.transform,
            item.color,
            p.opacity * item.opacity,
        );
        for layer in &item.colors {
            layer.draw(
                canvas,
                matrix * item.transform,
                item.color,
                p.opacity * item.opacity,
            );
        }
    }
    if p.kind.as_ref() == "RichText" && p.shape.width > 0. && p.shape.height > 0. {
        let clip = rect(
            Rect {
                width: p.shape.width,
                height: p.shape.height,
                ..Default::default()
            },
            0.,
        );
        let mut mask = canvas.like();
        fill(&mut mask, &clip, matrix, [255; 4], 1.);
        canvas.matte(&mask, 0)
    }
}
