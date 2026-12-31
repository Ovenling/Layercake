use super::*;
use crate::paint::text::OutlineSink;
use ratex_layout::LayoutOptions;
use ratex_types::{
    color::Color, display_item::DisplayItem, math_style::MathStyle, path_command::PathCommand,
};
use rustybuzz::ttf_parser::Face;
use std::sync::LazyLock;

const EM: f64 = 1000.;

#[derive(Default, Clone)]
struct Paint {
    owners: Vec<String>,
    fill: String,
    background: bool,
    arrow: bool,
}
fn rgb(c: Color) -> [u8; 4] {
    [c.r, c.g, c.b, c.a].map(|v| (v * 255.).round() as u8)
}
// Display lists carry paint, but discard TeX group boundaries. Assign each
// styled parse node a private palette index, then restore its real paint
// and enclosing term IDs when converting the display list to paths.
#[derive(Default)]
struct Palette {
    tags: BTreeSet<String>,
    paints: Vec<Paint>,
    colors: BTreeMap<String, [u8; 4]>,
}
impl Palette {
    fn parse(&mut self, source: &str) -> Result<Vec<ratex_parser::ParseNode>> {
        // Let TeX expand the tags so comments, user macros and repeated
        // macro arguments follow the same rules as all other math.
        const PREAMBLE: &str = concat!(
            r"\newcommand{\id}[2]{\htmlStyle{layercake:#1}{#2}}",
            r"\newcommand{\cssId}[2]{\htmlStyle{layercake:#1}{#2}}",
            r"\newcommand{\class}[2]{#2}",
            r"\newcommand{\cancelto}[2]{\htmlStyle{lc-arrow}{\cancel{#2}}^{#1}}",
            r"\newcommand{\definecolor}[3]{\htmlStyle{lc-color:#1:#2:#3}{}}",
            r"\newcommand{\style}[2]{\htmlStyle{#1}{#2}}",
        );
        let mut s = String::from(PREAMBLE);
        s.push_str(&source.replace(r"\(", "$").replace(r"\)", "$"));
        static PAIRED: LazyLock<regex::Regex> = LazyLock::new(|| {
            regex::Regex::new(r"\\DeclarePairedDelimiter\s*\{(\\[a-zA-Z]+)\}\s*\{(\\[{}]|[^{}]*)\}\s*\{(\\[{}]|[^{}]*)\}").unwrap()
        });
        let s = PAIRED.replace_all(&s, |c: &regex::Captures| {
            format!(
                r"\newcommand{{{}}}[1]{{\left{}#1\right{}}}",
                &c[1], &c[2], &c[3]
            )
        });
        let nodes = ratex_parser::parse(&s).map_err(|e| e.to_string())?;
        // For plain formulas the layout engine needs no extra metadata.
        if !source.contains('\\') {
            return Ok(nodes);
        }
        let mut tree = serde_json::to_value(nodes).map_err(|e| e.to_string())?;
        self.annotate(&mut tree, &Paint::default())?;
        serde_json::from_value(tree).map_err(|e| e.to_string())
    }
    fn annotate(&mut self, node: &mut Json, parent: &Paint) -> Result<()> {
        match node {
            Json::Array(children) => {
                for child in children {
                    self.annotate(child, parent)?
                }
            }
            Json::Object(obj) => {
                let mut active = parent.clone();
                // A rendered path has no hyperlink target. Preserve the
                // authored body without injecting the web renderer's blue.
                if obj.get("type").is_some_and(|t| t == "href") {
                    obj.remove("href");
                    obj.insert("type".into(), json!("ordgroup"));
                }
                if obj.get("type").is_some_and(|t| t == "html") {
                    static ID: LazyLock<regex::Regex> = LazyLock::new(|| {
                        regex::Regex::new(r"^[A-Za-z][A-Za-z0-9_.:-]{0,63}$").unwrap()
                    });
                    let style = obj["attributes"]["style"].as_str().unwrap_or("");
                    if let Some(def) = style.strip_prefix("lc-color:") {
                        let mut parts = def.splitn(3, ':');
                        let name = parts.next().unwrap_or_default();
                        let model = parts.next().unwrap_or_default();
                        let value = parts.next().unwrap_or_default();
                        let color = Color::from_model(model, value)
                            .ok_or("Invalid LaTeX color definition")?;
                        self.colors.insert(name.to_owned(), rgb(color));
                    }
                    if let Some(id) = style.strip_prefix("layercake:") {
                        if !ID.is_match(id) {
                            return Err(format!("Invalid math term ID: {id}"));
                        }
                        if self.tags.len() >= 64 {
                            return Err("At most 64 named terms".into());
                        }
                        if !self.tags.insert(id.into()) {
                            return Err(format!("Duplicate math term ID: {id}"));
                        }
                        active.owners.push(id.into());
                    } else if style == "lc-arrow" {
                        active.arrow = true;
                    } else {
                        let mut rules = Vec::new();
                        for rule in style.split(';') {
                            let Some((key, value)) = rule.split_once(':') else {
                                continue;
                            };
                            let key = key.trim();
                            if matches!(key, "color" | "background-color" | "background") {
                                let mut paint = parent.clone();
                                paint.background = key != "color";
                                paint.fill = self.fill(value.trim())?;
                                if !paint.background {
                                    active = paint.clone()
                                }
                                self.paints.push(paint);
                                rules.push(format!("{key}:#{:06x}", self.paints.len()));
                            } else {
                                rules.push(rule.to_owned())
                            }
                        }
                        obj["attributes"]["style"] = Json::String(rules.join(";"));
                        return self
                            .annotate(obj.get_mut("body").ok_or("Missing styled math")?, &active);
                    }
                    self.paints.push(active.clone());
                    obj.remove("attributes");
                    obj.insert("type".into(), json!("color"));
                    obj.insert("color".into(), json!(format!("#{:06x}", self.paints.len())));
                    return self.annotate(obj.get_mut("body").ok_or("Missing math term")?, &active);
                }
                for key in ["color", "backgroundColor", "borderColor"] {
                    let Some(entry) = obj.get_mut(key) else {
                        continue;
                    };
                    let Some(raw) = entry.as_str() else { continue };
                    let mut paint = parent.clone();
                    paint.fill = self.fill(raw)?;
                    paint.background = key == "backgroundColor";
                    if key == "color" {
                        active = paint.clone()
                    }
                    self.paints.push(paint);
                    *entry = Json::String(format!("#{:06x}", self.paints.len()));
                }
                for child in obj.values_mut() {
                    self.annotate(child, &active)?
                }
            }
            _ => {}
        }
        Ok(())
    }
    fn fill(&self, raw: &str) -> Result<String> {
        self.colors
            .get(raw)
            .copied()
            .or_else(|| Color::parse(raw).map(rgb))
            .or_else(|| color::parse(raw))
            .map(color::hex)
            .ok_or_else(|| format!("Unsupported LaTeX color: {raw}"))
    }
    fn get(&self, c: Color) -> Result<Paint> {
        let [r, g, b, _] = rgb(c);
        let n = u32::from_be_bytes([0, r, g, b]) as usize;
        if n == 0 {
            return Ok(Paint::default());
        }
        self.paints
            .get(n - 1)
            .cloned()
            .ok_or_else(|| "Invalid math paint".into())
    }
}
fn glyph(font: &str, code: u32, x: f64, y: f64, scale: f64) -> Result<Outline> {
    let id = ratex_font::FontId::parse(font).ok_or("Unknown math font")?;
    let ch = ratex_font::katex_ttf_glyph_char(id, code);
    let bytes =
        ratex_katex_fonts::ttf_bytes(&format!("KaTeX_{font}.ttf")).ok_or("Missing math font")?;
    let face = Face::parse(&bytes, 0).map_err(|e| e.to_string())?;
    let glyph = face
        .glyph_index(ch)
        .ok_or_else(|| format!("Missing math glyph {ch} in {font}"))?;
    let sx = EM * scale / f64::from(face.units_per_em());
    let mut sink = OutlineSink {
        path: Outline::with_rule(true),
        origin: pt(EM * x, EM * y),
        sx,
        sy: sx,
    };
    face.outline_glyph(glyph, &mut sink);
    Ok(sink.path)
}
fn primitive(item: DisplayItem, palette: &Palette) -> Result<Primitive> {
    let mut path = Outline::with_rule(true);
    let mut kind = 0;
    let ink = match item {
        DisplayItem::GlyphPath {
            x,
            y,
            scale,
            font,
            char_code,
            color,
        } => {
            path = glyph(&font, char_code, x, y, scale)?;
            kind = 1;
            color
        }
        DisplayItem::Line {
            x,
            y,
            width,
            thickness,
            color,
            dashed,
        } => {
            let dash = if dashed {
                (3. * thickness).max(width / 4096.)
            } else {
                width
            };
            let mut start = 0.;
            while start < width {
                path.rectangle(
                    Rect {
                        x: (x + start) * EM,
                        y: (y - thickness * 0.5) * EM,
                        width: dash.min(width - start) * EM,
                        height: thickness * EM,
                    },
                    pt(0., 0.),
                );
                start += 2. * dash;
            }
            color
        }
        DisplayItem::Rect {
            x,
            y,
            width,
            height,
            color,
        } => {
            path.rectangle(
                Rect {
                    x: x * EM,
                    y: y * EM,
                    width: width * EM,
                    height: height * EM,
                },
                pt(0., 0.),
            );
            color
        }
        DisplayItem::Path {
            x,
            y,
            commands,
            fill,
            color,
        } => {
            let point = |a, b| pt((x + a) * EM, (y + b) * EM);
            if !fill
                && palette.get(color)?.arrow
                && let [
                    PathCommand::MoveTo { x: x0, y: y0 },
                    PathCommand::LineTo { x: x1, y: y1 },
                ] = commands.as_slice()
            {
                let (dx, dy) = (x1 - x0, y1 - y0);
                let scale = 0.18 / dx.hypot(dy).max(0.36);
                path.move_to(point(
                    x1 - scale * (dx + dy * 0.5),
                    y1 - scale * (dy - dx * 0.5),
                ));
                path.line_to(point(*x1, *y1));
                path.line_to(point(
                    x1 - scale * (dx - dy * 0.5),
                    y1 - scale * (dy + dx * 0.5),
                ));
            }
            for cmd in commands {
                match cmd {
                    PathCommand::MoveTo { x, y } => path.move_to(point(x, y)),
                    PathCommand::LineTo { x, y } => path.line_to(point(x, y)),
                    PathCommand::QuadTo { x1, y1, x, y } => {
                        path.quad_to(point(x1, y1), point(x, y))
                    }
                    PathCommand::CubicTo {
                        x1,
                        y1,
                        x2,
                        y2,
                        x,
                        y,
                    } => path.cubic_to(point(x1, y1), point(x2, y2), point(x, y)),
                    PathCommand::Close => path.close(),
                }
            }
            kind = 1;
            if !fill {
                kind = 2;
                let stroke = tiny_skia::Stroke {
                    width: 40.,
                    line_cap: tiny_skia::LineCap::Square,
                    line_join: tiny_skia::LineJoin::Bevel,
                    ..Default::default()
                };
                if let Some(p) = path.to_skia().and_then(|p| p.stroke(&stroke, 1.)) {
                    path = Outline::from_skia_fill(&p, tiny_skia::Transform::identity(), true);
                }
            }
            color
        }
    };
    let Paint {
        owners,
        fill,
        background,
        ..
    } = palette.get(ink)?;
    Ok(Primitive {
        shape: path,
        paint: fill,
        owners,
        kind,
        background,
    })
}

pub(super) fn formula(source: &str, display: bool) -> Result<Formula> {
    let mut palette = Palette::default();
    let nodes = palette.parse(source)?;
    let opts = LayoutOptions {
        style: if display {
            MathStyle::Display
        } else {
            MathStyle::Text
        },
        ..Default::default()
    };
    let root = ratex_layout::layout(&nodes, &opts);
    ratex_layout::validate_layout(&root)?;
    let list = ratex_layout::to_display_list(&root);
    if list.items.len() > 4096 {
        return Err("Exceeds 4096 vector primitives".into());
    }
    let (width, height, baseline) = (EM * list.width, EM * list.total_height(), EM * list.height);
    if ![width, height, baseline].into_iter().all(f64::is_finite) || width < 0. || height < 0. {
        return Err("Invalid math dimensions".into());
    }
    let mut terms: BTreeMap<String, Outline> = palette
        .tags
        .iter()
        .map(|id| (id.clone(), Outline::default()))
        .collect();
    let mut parts = Vec::new();
    for item in list.items {
        let p = primitive(item, &palette)?;
        for id in &p.owners {
            terms.entry(id.clone()).or_default().append(&p.shape)
        }
        parts.push(p);
    }
    Ok(Formula {
        width,
        height,
        baseline,
        parts,
        terms: terms.into_iter().map(|(k, p)| (k, p.bounds())).collect(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn local_extensions() {
        for src in [
            r"\cancelto{0}{x}",
            r"\class{test}{a+b}",
            r"\href{https://example.com}{x}",
            r"\DeclarePairedDelimiter{\abs}{\lvert}{\rvert}\abs{x}",
        ] {
            assert!(
                formula(src, true)
                    .unwrap_or_else(|e| panic!("{src}: {e}"))
                    .width
                    > 0.
            );
        }
        for src in [
            r"\style{color:red}{x}",
            r"\definecolor{foo}{RGB}{255,0,0}\textcolor{foo}{x}",
        ] {
            let f = formula(src, true).unwrap_or_else(|e| panic!("{src}: {e}"));
            assert_eq!(f.parts.last().unwrap().paint, "#ffff0000", "{src}");
        }
    }
    #[test]
    fn named_math() {
        let f = formula(r"\newcommand{\term}[1]{\cssId{#1}{x}}\term{left}", true).unwrap();
        assert!(f.terms["left"].width > 0.);
        assert!(formula(r"\newcommand{\term}{\id{same}{x}}\term+\term", true).is_err());
        let f = formula(r"\id{outer}{\textcolor{#ff0000}{a}+\id{inner}{b}}", true).unwrap();
        assert_eq!(f.parts[0].paint, "#ffff0000");
        assert_eq!(f.parts.last().unwrap().owners, ["outer", "inner"]);
        let f = formula(r"\id{box}{\colorbox{red}{\(x\)}}", true).unwrap();
        assert!(
            f.parts
                .iter()
                .any(|p| p.background && p.paint == "#ffff0000")
        );
        let f = formula(r"y=\frac{\id{x}{2}}{2}", true).unwrap();
        assert!(f.terms["x"].width > 0.);
        assert!(formula(r"\badcommand{x}", true).is_err());
        assert!(formula(r"\newcommand{\mytest}{a}\mytest", true).is_ok());
        assert!(formula(r"\mytest", true).is_err());
    }
}
