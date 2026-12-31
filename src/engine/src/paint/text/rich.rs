//! Rich-text runs use UTF-16 offsets in the public caption protocol.
//! Internally, all ranges into strings are UTF-8 byte boundaries.
use super::*;
use crate::paint::color;
use regex::Regex;
use std::sync::LazyLock;
#[derive(Clone, Debug)]
pub(crate) struct Style {
    pub font: Font,
    pub color: [u8; 4],
    pub underline: bool,
    pub strike: bool,
    pub shift: f64,
}
impl Style {
    pub fn new(font: Font, color: [u8; 4]) -> Self {
        Self {
            font,
            color,
            underline: false,
            strike: false,
            shift: 0.,
        }
    }
    fn property(&mut self, key: &str, value: &str) {
        let value = value.trim().trim_matches(['\'', '"']);
        let px = || {
            value
                .trim_end_matches("px")
                .parse::<f64>()
                .ok()
                .filter(|n| n.is_finite())
        };
        match key.trim() {
            "font-weight" => {
                self.font.weight = if value == "bold" {
                    700
                } else {
                    value.parse::<u16>().unwrap_or(400).clamp(1, 1000)
                }
            }
            "font-size" => {
                if let Some(n) = px() {
                    self.font.size = n.round().clamp(1., 4096.)
                }
            }
            "letter-spacing" => {
                if let Some(n) = px() {
                    self.font.spacing = n
                }
            }
            "font-family" | "face" => {
                self.font.family = value
                    .split(',')
                    .next()
                    .unwrap_or("")
                    .trim_matches(['\'', '"'])
                    .into()
            }
            "font-style" => self.font.italic = matches!(value, "italic" | "oblique"),
            "color" => {
                if let Some(c) = color::parse(value) {
                    self.color = c
                }
            }
            "text-decoration" => {
                self.underline = value.contains("underline");
                self.strike = value.contains("line-through")
            }
            _ => {}
        }
    }
}
fn decode(text: &str) -> String {
    static ENTITY: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"&(#x[[:xdigit:]]+|#[0-9]+|[a-zA-Z]+);").unwrap());
    ENTITY
        .replace_all(text, |c: &regex::Captures<'_>| {
            let name = &c[1];
            let value = match name {
                "lt" => Some('<'),
                "gt" => Some('>'),
                "amp" => Some('&'),
                "quot" => Some('"'),
                "apos" => Some('\''),
                "nbsp" => Some('\u{a0}'),
                "ndash" => Some('–'),
                "mdash" => Some('—'),
                "hellip" => Some('…'),
                "copy" => Some('©'),
                "reg" => Some('®'),
                "trade" => Some('™'),
                "bull" => Some('•'),
                _ => name
                    .strip_prefix("#x")
                    .and_then(|s| u32::from_str_radix(s, 16).ok())
                    .or_else(|| name.strip_prefix('#').and_then(|s| s.parse::<u32>().ok()))
                    .and_then(char::from_u32),
            };
            value.map_or_else(|| c[0].to_string(), |v| v.to_string())
        })
        .into_owned()
}
fn parse(html: &str, base: &Style) -> Vec<(Style, String)> {
    static PART: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"(?is)<!--.*?-->|</?[a-z][^>]*>|[^<]+|<").unwrap());
    static ATTR: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(r#"(?i)([\w-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))"#).unwrap()
    });
    let mut stack = vec![(String::new(), base.clone())];
    let mut out = vec![];
    let mut space = false;
    let mut start = true;
    for part in PART.find_iter(html) {
        let s = part.as_str();
        if s.starts_with("<!--") {
            continue;
        }
        let current = &stack.last().unwrap().1;
        if s.starts_with('<') && s.ends_with('>') {
            let tag = s
                .trim_matches(['<', '>', '/'])
                .split_whitespace()
                .next()
                .unwrap_or("")
                .to_ascii_lowercase();
            if tag == "br" || (!start && matches!(tag.as_str(), "div" | "p" | "li" | "pre")) {
                out.push((current.clone(), "\n".into()));
                start = true;
                space = false;
            }
            if s.starts_with("</") {
                if let Some(i) = stack.iter().rposition(|p| p.0 == tag) {
                    stack.truncate(i.max(1));
                }
            } else if tag != "br" && !s.ends_with("/>") && stack.len() < 128 {
                let mut next = current.clone();
                match tag.as_str() {
                    "b" | "strong" => next.font.weight = 700,
                    "i" | "em" => next.font.italic = true,
                    "u" => next.underline = true,
                    "strike" | "s" | "del" => next.strike = true,
                    "code" | "tt" | "pre" => next.font.family = "monospace".into(),
                    "sup" | "sub" => {
                        next.shift += if tag == "sup" { -0.35 } else { 0.18 } * next.font.size;
                        next.font.size *= 0.7
                    }
                    "big" => next.font.size *= 1.2,
                    "small" => next.font.size *= 0.8,
                    _ => {}
                }
                for attr in ATTR.captures_iter(s) {
                    let key = attr[1].to_ascii_lowercase();
                    let value = (2..5).find_map(|i| attr.get(i)).unwrap().as_str();
                    if key == "style" {
                        for rule in value.split(';') {
                            if let Some((k, v)) = rule.split_once(':') {
                                next.property(&k.to_ascii_lowercase(), v)
                            }
                        }
                    } else {
                        next.property(&key, value)
                    }
                }
                stack.push((tag, next));
            }
            continue;
        }
        if stack
            .iter()
            .any(|p| matches!(p.0.as_str(), "style" | "script" | "head"))
        {
            continue;
        }
        let mut buf = String::new();
        let pre = stack.iter().any(|p| p.0 == "pre");
        for ch in decode(s).chars() {
            if !pre && ch.is_ascii_whitespace() {
                space = !start;
                continue;
            }
            if space {
                buf.push(' ');
                space = false
            }
            buf.push(ch);
            start = ch == '\n'
        }
        if !buf.is_empty() {
            out.push((current.clone(), buf))
        }
    }
    out
}
pub(crate) struct Part {
    pub style: Style,
    pub text: String,
    pub x: f64,
    pub offset: usize,
    pub width: f64,
}
#[derive(Default)]
pub(crate) struct Line {
    pub parts: Vec<Part>,
    pub width: f64,
}
pub(crate) fn layout(html: &str, base: &Style, max: f64) -> Result<Vec<Line>, String> {
    let mut lines = vec![Line::default()];
    let mut offset = 0;
    for (style, body) in parse(html, base) {
        for (i, text) in body.split('\n').enumerate() {
            if i != 0 {
                lines.push(Line::default());
                offset += 1
            }
            if text.is_empty() {
                continue;
            }
            let mut line = lines.last_mut().unwrap();
            let mut prefix = String::new();
            let mut start = offset;
            for word in text.split_inclusive(' ') {
                let width = super::width(word, &style.font)?;
                let space = if word.ends_with(' ') {
                    super::width(" ", &style.font)?
                } else {
                    0.
                };
                if max > 0. && line.width + width - space > max && line.width > 0. {
                    if !prefix.is_empty() {
                        let w = super::width(&prefix, &style.font)?;
                        line.parts.push(Part {
                            style: style.clone(),
                            text: std::mem::take(&mut prefix),
                            x: line.width - w,
                            offset: start,
                            width: w,
                        })
                    }
                    start = offset;
                    lines.push(Line::default());
                    line = lines.last_mut().unwrap();
                }
                if width > max && max > 0. && word.graphemes(true).count() > 1 {
                    let parts = super::wrap(word, &style.font, max)?;
                    for (j, part) in parts.into_iter().enumerate() {
                        if j > 0 {
                            lines.push(Line::default());
                            line = lines.last_mut().unwrap()
                        }
                        let w = super::width(&part, &style.font)?;
                        let size = part.encode_utf16().count();
                        line.parts.push(Part {
                            style: style.clone(),
                            text: part,
                            x: line.width,
                            offset: start,
                            width: w,
                        });
                        line.width += w;
                        start += size;
                    }
                    offset += word.encode_utf16().count();
                    start = offset;
                } else {
                    prefix.push_str(word);
                    line.width += width;
                    offset += word.encode_utf16().count();
                }
            }
            if !prefix.is_empty() {
                let w = super::width(&prefix, &style.font)?;
                line.parts.push(Part {
                    style: style.clone(),
                    text: prefix,
                    x: line.width - w,
                    offset: start,
                    width: w,
                })
            }
        }
    }
    Ok(lines)
}
