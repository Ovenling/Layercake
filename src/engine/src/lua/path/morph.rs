//! SVG and authored paths share the same contour correspondence code.
//! Original Béziers are retained for exact endpoints. Import cannot fetch
//! external resources or expand user-defined entities.
use super::*;
use crate::{
    geometry::morph::{Color, Layer, Morph},
    paint::color,
};
use resvg::usvg;
use std::io::Read;

struct Shape {
    path: Path,
    region: Path,
    color: Color,
}
impl Shape {
    fn new(path: Path, paint: [f32; 4]) -> Result<Self> {
        path.check_morph()?;
        let region = path.simplified();
        Ok(Self {
            path,
            region,
            color: Color(paint),
        })
    }
    fn layer(&self) -> Layer<'_> {
        Layer {
            original: &self.path,
            region: &self.region,
            color: self.color,
        }
    }
}

fn traverse(
    out: &mut Vec<Shape>,
    group: &usvg::Group,
    fit: tiny_skia::Transform,
    opacity: f32,
) -> Result<()> {
    if group.blend_mode() != usvg::BlendMode::Normal {
        return Err("SVG blend modes are not supported for morphing".into());
    }
    let opacity = opacity * group.opacity().get();
    for node in group.children() {
        let path = match node {
            usvg::Node::Group(g) => {
                traverse(out, g, fit, opacity)?;
                continue;
            }
            usvg::Node::Text(t) => {
                traverse(out, t.flattened(), fit, opacity)?;
                continue;
            }
            usvg::Node::Image(_) => {
                return Err("Raster SVG content is not supported for morphing".into());
            }
            usvg::Node::Path(p) if !p.is_visible() => continue,
            usvg::Node::Path(p) => p,
        };
        let map = fit.pre_concat(path.abs_transform());
        let mut append = |source: &tiny_skia::Path,
                          paint: &usvg::Paint,
                          alpha: f32,
                          winding: bool|
         -> Result<()> {
            let usvg::Paint::Color(c) = paint else {
                return Err("SVG gradients and patterns are not supported for morphing".into());
            };
            if alpha * opacity <= 0. {
                return Ok(());
            }
            if out.len() >= 128 || source.points().len() > 100_000 {
                return Err("SVG exceeds morph geometry limits".into());
            }
            let mut rgba = color::floats([c.red, c.green, c.blue, 255]);
            rgba[3] = alpha * opacity;
            out.push(Shape::new(
                Path::from_skia_fill(source, map, winding),
                rgba,
            )?);
            Ok(())
        };
        for stroke in [false, true] {
            if stroke == (path.paint_order() == usvg::PaintOrder::FillAndStroke) {
                if let Some(style) = path.stroke()
                    && let Some(p) = path.data().stroke(&style.to_tiny_skia(), 1.)
                {
                    append(&p, style.paint(), style.opacity().get(), true)?
                }
            } else if let Some(fill) = path.fill() {
                append(
                    path.data(),
                    fill.paint(),
                    fill.opacity().get(),
                    fill.rule() == usvg::FillRule::NonZero,
                )?
            }
        }
    }
    Ok(())
}
fn parse_svg(mut xml: String, w: f64, h: f64) -> Result<Vec<Shape>> {
    if let Some(index) = xml.find("<!DOCTYPE") {
        let mut quote = None;
        let mut end = None;
        for (i, c) in xml[index..].char_indices() {
            if let Some(q) = quote {
                if q == c {
                    quote = None
                };
                continue;
            }
            match c{
                '\''|'"'=>quote=Some(c),
                '['=>return Err("SVG internal DTD subsets and entity definitions are not supported for morphing".into()),
                '>'=>{end=Some(index+i+1);break}
                _=>{}
            }
        }
        let end = end.ok_or("Invalid SVG DOCTYPE")?;
        if xml[index..end - 1].split_whitespace().nth(1) != Some("svg") {
            return Err("SVG DOCTYPE must declare svg".into());
        }
        xml.replace_range(index..end, "");
    }
    let doc = roxmltree::Document::parse(&xml).map_err(|e| format!("Invalid SVG XML: {e}"))?;
    let root = doc.root_element();
    if root.tag_name().name() != "svg" {
        return Err("Invalid SVG document".into());
    }
    for (i, node) in doc.descendants().filter(|n| n.is_element()).enumerate() {
        if i >= 100_000 {
            return Err("SVG exceeds element limit".into());
        }
        let name = node.tag_name().name();
        if matches!(
            name,
            "image"
                | "filter"
                | "mask"
                | "clipPath"
                | "pattern"
                | "foreignObject"
                | "linearGradient"
                | "radialGradient"
                | "animate"
                | "animateTransform"
                | "set"
        ) {
            return Err(format!("Unsupported SVG morph element: {name}"));
        }
        if node
            .attributes()
            .any(|a| a.name() == "href" && !a.value().starts_with('#'))
        {
            return Err("External SVG references are not supported for morphing".into());
        }
    }
    if root.tag_name().namespace().is_none() {
        let i = root.range().start + 4;
        xml.insert_str(i, " xmlns=\"http://www.w3.org/2000/svg\"");
    }
    let mut options = usvg::Options::default();
    if xml.contains("<text") {
        options.fontdb_mut().load_system_fonts()
    }
    let tree =
        usvg::Tree::from_str(&xml, &options).map_err(|e| format!("Invalid SVG document: {e}"))?;
    let size = tree.size();
    let scale = (w as f32 / size.width()).min(h as f32 / size.height());
    let fit = tiny_skia::Transform::from_row(
        scale,
        0.,
        0.,
        scale,
        (w as f32 - size.width() * scale) * 0.5,
        (h as f32 - size.height() * scale) * 0.5,
    );
    let mut result = vec![];
    traverse(&mut result, tree.root(), fit, 1.)?;
    Ok(result)
}
fn import(l: &Stack<'_>, idx: i32, w: f64, h: f64) -> Result<Vec<Shape>> {
    match l.kind(idx) {
        USERDATA => Ok(vec![Shape::new(l.path(idx)?, [1.; 4])?]),
        TABLE => {
            let n = l.length(idx);
            if n > 128 {
                return Err("Too many morph layers".into());
            }
            let mut count = 0;
            l.nil();
            while l.next(idx) {
                if !(1..=n as i64).contains(&l.integer(-2)) {
                    return Err("morph layers must be a dense array".into());
                }
                count += 1;
                l.pop(1);
            }
            if count != n {
                return Err("morph layers must be a dense array".into());
            }
            let mut result = vec![];
            for i in 1..=n {
                l.at(idx, i as i64);
                if l.kind(-1) != TABLE {
                    return Err("morph layers must be tables".into());
                }
                l.get(-1, c"data")?;
                let p = l
                    .path(-1)
                    .map_err(|_| "morph layers require native Path data")?;
                l.pop(1);
                l.get(-1, c"fill")?;
                if l.kind(-1) != STRING {
                    return Err("morph layers require fill colors".into());
                }
                let fill = color::parse(l.utf8(-1)?).ok_or("Invalid morph layer color")?;
                result.push(Shape::new(p, color::floats(fill))?);
                l.pop(2)
            }
            Ok(result)
        }
        STRING => {
            let s = l.utf8(idx)?;
            if s.len() > 4 << 20 {
                return Err("SVG source exceeds 4 MiB".into());
            }
            let xml = if s.trim_start().starts_with('<') {
                s.to_owned()
            } else {
                let mut buf = String::new();
                std::fs::File::open(l.root().join(s))
                    .and_then(|f| f.take((4 << 20) + 1).read_to_string(&mut buf))
                    .map_err(|_| format!("Cannot open SVG: {s}"))?;
                if buf.len() > 4 << 20 {
                    return Err("SVG source exceeds 4 MiB".into());
                }
                buf
            };
            parse_svg(xml, w, h)
        }
        _ => Err("morph expects SVG XML strings or file paths".into()),
    }
}
pub(super) fn call(l: &Stack<'_>, name: &str) -> Result<i32> {
    if name == "morph.sample" {
        let morph = l.user::<Morph>(1).ok_or("Expected a morph")?;
        if l.kind(2) != NUMBER || !l.number(2).is_finite() {
            return Err("morph progress must be finite".into());
        }
        l.table();
        for i in 0..morph.len() {
            let (path, Color(c)) = morph.sample(i, l.number(2)).ok_or("Invalid morph sample")?;
            l.table();
            l.push_path(path)?;
            l.set(-2, c"data")?;
            l.push_string(&color::hex(c.map(|v| (v * 255.).round() as u8)));
            l.set(-2, c"fill")?;
            l.store(-2, i as i64 + 1)
        }
        return Ok(1);
    }
    if !l.absent(3) && l.kind(3) != TABLE {
        return Err("morph options must be a table".into());
    }
    let count = l.field_number(3, c"samples", 128.)?;
    let w = l.field_number(3, c"width", 256.)?;
    let h = l.field_number(3, c"height", 256.)?;
    if !(16.0..=512.).contains(&count) || count.fract() != 0. || w.min(h) <= 0. || w.max(h) > 16384.
    {
        return Err(
            "morph requires 16-512 integer samples and positive dimensions up to 16384".into(),
        );
    }
    let from = import(l, 1, w, h)?;
    let to = import(l, 2, w, h)?;
    let mut morph = Morph::default();
    for i in 0..from.len().max(to.len()) {
        morph.add(
            from.get(i).map(Shape::layer).as_ref(),
            to.get(i).map(Shape::layer).as_ref(),
            count as usize,
        )?;
    }
    l.table();
    l.native("sample", "morph.sample")?;
    l.push_user(c"Layercake.Morph", morph, &[]);
    Ok(1)
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn svg_fills_close_each_subpath_without_closing_the_stroke() {
        let src = r#"<svg width="100" height="100"><path fill="red" stroke="blue" stroke-width="2" d="M10 10 L40 10 L40 40 M60 60 Q70 80 90 90 L60 90"/></svg>"#;
        let layers = parse_svg(src.to_owned(), 100., 100.).unwrap();
        assert_eq!(layers.len(), 2);
        assert_eq!(layers[0].path.contours().count(), 2);
        assert!(layers.iter().all(|layer| layer.path.check_morph().is_ok()));
        let stroke = &layers[1].region;
        // The diagonal from (40,40) back to (10,10) is implicit in the
        // fill. There must be no stroke at its midpoint.
        let mut clip = Path::default();
        clip.rectangle(
            crate::geometry::Rect {
                x: 23.,
                y: 23.,
                width: 4.,
                height: 4.,
            },
            Default::default(),
        );
        assert!(stroke.combine(&clip, "intersect").is_empty());
        assert!(!layers[0].region.combine(&clip, "intersect").is_empty());
    }
}
