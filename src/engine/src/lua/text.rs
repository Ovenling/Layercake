use super::*;
use crate::paint::text::{self, Font, rich};
use std::ffi::CStr;
use unicode_segmentation::UnicodeSegmentation;

fn num(l: &Stack<'_>, key: &CStr, default: f64) -> Result<f64> {
    l.get(2, key)?;
    let n = match l.kind(-1) {
        NUMBER => l.number(-1),
        NIL => default,
        _ => return Err(format!("{} must be numeric", key.to_string_lossy())),
    };
    l.pop(1);
    if !n.is_finite() {
        return Err(format!("{} must be finite", key.to_string_lossy()));
    }
    Ok(n)
}
fn bounded(n: f64, low: f64, high: f64) -> bool {
    n.fract() == 0. && (low..=high).contains(&n)
}

fn shapes(l: &Stack<'_>, s: &str, font: &Font) -> Result<()> {
    if s.contains('\n') {
        return Err("text shapes expects one line".into());
    }
    let shaped = text::shape(s, font, true)?;
    let outline = shaped.outline();
    let bounds = outline.bounds();
    l.push_json(
        &json!({"font_family":shaped.family,"width":shaped.width,"height":shaped.height().ceil(),
        "ascent":text::shape("",font,false)?.ascent,"line_ascent":shaped.ascent,
        "ink_bounds":{"x":bounds.x,"y":bounds.y,"width":bounds.width,"height":bounds.height}}),
    )?;
    l.push_path(outline)?;
    l.set(-2, c"path")?;
    for words in [false, true] {
        let parts = if words {
            s.split_whitespace()
                .map(|t| ((t.as_ptr() as usize) - (s.as_ptr() as usize), t))
                .collect::<Vec<_>>()
        } else {
            s.grapheme_indices(true).collect::<Vec<_>>()
        };
        l.table();
        for (index, (start, part)) in parts.into_iter().enumerate() {
            let (path, a, b) = shaped.range(s, start..start + part.len());
            let x = a.min(b);
            l.push_json(
                &json!({"text":part,"x":x,"width":(b-a).abs(),"cursor_start":a,"cursor_end":b}),
            )?;
            l.push_path(path.mapped(|p| crate::geometry::pt(p.x - x, p.y)))?;
            l.set(-2, c"path")?;
            l.store(-2, index as i64 + 1)
        }
        l.set(-2, if words { c"words" } else { c"glyphs" })?;
    }
    Ok(())
}

struct Measured {
    lines: Vec<String>,
    width: f64,
    height: f64,
    line_height: f64,
}
impl Measured {
    fn update(&mut self, font: &Font) -> Result<()> {
        self.width = 0.;
        for line in &self.lines {
            self.width = self.width.max(text::width(line, font)?)
        }
        self.height = self.lines.len() as f64 * self.line_height;
        Ok(())
    }
    fn new(s: &str, font: &Font, width: f64, spacing: f64, wrap: bool) -> Result<Self> {
        let line_height = if spacing > 0. {
            spacing
        } else {
            text::shape("", font, false)?.height() * 1.15
        };
        let lines = if s.is_empty() {
            vec![]
        } else if wrap {
            text::wrap(s, font, width)?
        } else {
            s.split('\n').map(str::to_owned).collect()
        };
        let mut measured = Self {
            lines,
            width: 0.,
            height: 0.,
            line_height,
        };
        measured.update(font)?;
        Ok(measured)
    }
    fn truncate(
        &mut self,
        font: &Font,
        width: f64,
        height: f64,
        limit: usize,
        ellipsis: bool,
    ) -> Result<bool> {
        let allowed = limit.min((height / self.line_height).floor() as usize);
        let removed = self.lines.len() > allowed;
        self.lines.truncate(allowed);
        let mut changed = removed;
        let end = self.lines.len();
        for (i, line) in self.lines.iter_mut().enumerate() {
            if !(removed && i + 1 == end) && text::width(line, font)? <= width {
                continue;
            }
            changed = true;
            let suffix = if ellipsis { "…" } else { "" };
            if text::width(suffix, font)? > width {
                line.clear();
                continue;
            }
            let mut offsets: Vec<_> = line.grapheme_indices(true).map(|(i, _)| i).collect();
            offsets.push(line.len());
            let (mut lo, mut hi) = (0, offsets.len());
            while lo + 1 < hi {
                let mid = (lo + hi) / 2;
                if text::width(&format!("{}{suffix}", &line[..offsets[mid]]), font)? <= width {
                    lo = mid
                } else {
                    hi = mid
                }
            }
            line.truncate(offsets[lo]);
            line.push_str(suffix);
        }
        self.update(font)?;
        Ok(changed)
    }
}

pub(super) fn call(l: &Stack<'_>, op: &str) -> Result<i32> {
    let s = l.utf8(1)?;
    if s.len() > 65536 {
        return Err("text exceeds 65536 UTF-8 bytes".into());
    }
    l.options(2)?;
    let n = |k, v| num(l, k, v);
    let text_shape = op == "shapes";
    let size = n(c"font_size", if text_shape { 72. } else { 32. })?;
    let weight = n(c"font_weight", if text_shape { 700. } else { 400. })?;
    let stretch = if text_shape {
        n(c"font_stretch", 100.)?
    } else {
        100.
    };
    if !bounded(size, 1., 4096.) || !bounded(weight, 1., 1000.) || !bounded(stretch, 50., 200.) {
        return Err("invalid text shape font size or weight".into());
    }
    let family = l.field_string(2, c"font_family", "Sans Serif")?;
    let style = l.field_string(2, c"font_style", "normal")?;
    if !matches!(style.as_str(), "normal" | "italic" | "oblique") {
        return Err("invalid font_style".into());
    }
    let mut font = Font {
        size,
        weight: weight as u16,
        family,
        italic: style != "normal",
        spacing: n(c"letter_spacing", 0.)?,
        stretch: stretch / 100.,
        ligatures: !text_shape && l.field_bool(2, c"font_ligatures", false)?,
    };
    if text_shape {
        shapes(l, s, &font)?;
        return Ok(1);
    }
    let width = n(c"width", 0.)?;
    let height = n(c"height", 0.)?;
    let spacing = n(c"line_height", 0.)?;
    if op == "measure_rich_text" {
        if width <= 0. || height < 0. || spacing < 0. {
            return Err("invalid rich text measurement bounds or font size".into());
        }
        if !matches!(
            l.field_string(2, c"text_align", "center")?.as_str(),
            "left" | "center" | "right"
        ) {
            return Err("text_align must be left, center or right".into());
        }
        let line_height = if spacing > 0. { spacing } else { size * 1.2 };
        let lines = rich::layout(s, &rich::Style::new(font, [255; 4]), width)?;
        let actual = lines.len() as f64 * line_height;
        let ideal = lines.iter().map(|l| l.width).fold(0., f64::max);
        l.push_json(
            &json!({"width":ideal.min(width),"height":actual,"line_height":line_height,
            "fits":ideal<=width+0.01&&(height<=0.||actual<=height+0.01)}),
        )?;
        return Ok(1);
    }
    let fitting = op == "fit_text";
    let (min, max, limit) = (
        n(c"min_font_size", 12.)?,
        n(c"max_font_size", 72.)?,
        n(c"max_lines", 10000.)?,
    );
    let wrap = match l.field_string(2, c"wrap", "word")?.as_str() {
        "none" => false,
        "word" => true,
        _ => return Err("wrap must be word or none".into()),
    };
    let ellipsis = l.field_bool(2, c"ellipsis", true)?;
    if width <= 0.
        || (fitting && height <= 0.)
        || height < 0.
        || spacing < 0.
        || !bounded(min, 1., 4096.)
        || !bounded(max, min, 4096.)
        || !bounded(limit, 1., 10000.)
    {
        return Err("invalid text fitting bounds, font size, weight or line limit".into());
    }
    let fits = |m: &Measured| {
        m.width <= width && (!fitting || m.height <= height) && m.lines.len() <= limit as usize
    };
    if fitting {
        let (mut lo, mut hi) = (min as u32, max as u32);
        let mut chosen = lo;
        while lo <= hi {
            let mid = (lo + hi) / 2;
            font.size = mid as f64;
            if fits(&Measured::new(s, &font, width, spacing, wrap)?) {
                chosen = mid;
                lo = mid + 1
            } else {
                hi = mid - 1
            }
        }
        font.size = chosen as f64;
    }
    let mut measured = Measured::new(s, &font, width, spacing, wrap)?;
    let ok = fits(&measured);
    let truncated =
        fitting && !ok && measured.truncate(&font, width, height, limit as usize, ellipsis)?;
    if fitting {
        l.push_json(&json!({"text":measured.lines.join("\n"),"font_size":font.size,"line_height":measured.line_height,
            "font_family":font.family,"font_weight":weight,"font_style":style,"letter_spacing":font.spacing,"font_ligatures":font.ligatures,
            "wrap":"none","width":width,"height":height}))?;
    }
    l.push_json(&json!({"width":measured.width,"height":measured.height,"line_height":measured.line_height,"font_size":font.size,
        "fits":ok,"truncated":truncated,"lines":measured.lines}))?;
    Ok(if fitting { 2 } else { 1 })
}
