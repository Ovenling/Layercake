//! Cache unscaled RaTeX geometry independently of size and highlights.
mod typeset;
use super::*;
use crate::{
    geometry::{Path as Outline, Rect, pt},
    paint::color,
};
use sha2::{Digest, Sha256};
use std::{
    collections::{BTreeMap, BTreeSet},
    rc::Rc,
};

#[derive(Default)]
struct Engine {
    cache: BTreeMap<(String, bool), Rc<Formula>>,
}
thread_local! {static ENGINE:RefCell<Engine>=RefCell::new(Engine::default());}
impl Engine {
    fn typeset(&mut self, s: &str, display: bool) -> Result<Rc<Formula>> {
        let key = (s.into(), display);
        if let Some(value) = self.cache.get(&key) {
            return Ok(value.clone());
        }
        let value = Rc::new(typeset::formula(s, display).map_err(|e| format!("LaTeX: {e}"))?);
        if self.cache.len() >= 128 {
            self.cache.pop_first();
        }
        self.cache.insert(key, value.clone());
        Ok(value)
    }
}

struct Primitive {
    shape: Outline,
    paint: String,
    owners: Vec<String>,
    kind: u8,
    background: bool,
}
struct Formula {
    width: f64,
    height: f64,
    baseline: f64,
    terms: BTreeMap<String, Rect>,
    parts: Vec<Primitive>,
}
type Layers = BTreeMap<(u8, String), Outline>;
fn hex(c: &str) -> Result<String> {
    color::parse(c)
        .map(color::hex)
        .ok_or_else(|| format!("Unsupported LaTeX color: {c}"))
}
fn bounds(b: Rect, k: f64) -> Json {
    json!({"x":b.x*k,"y":b.y*k,"width":b.width*k,"height":b.height*k})
}
impl Formula {
    fn layers(&self, colors: &BTreeMap<String, String>, segment: Option<&str>) -> Result<Layers> {
        let mut groups = Layers::new();
        let mut paints = BTreeSet::new();
        for p in &self.parts {
            if segment.is_some_and(|id| id != p.owners.last().map_or("", String::as_str)) {
                continue;
            }
            let mut fill = &p.paint;
            if !p.background
                && let Some(c) = p.owners.iter().rev().find_map(|k| colors.get(k))
                && !c.is_empty()
            {
                fill = c
            }
            paints.insert(fill);
            let path = groups
                .entry((p.kind, fill.clone()))
                .or_insert_with(|| Outline::with_rule(true));
            path.append(&p.shape);
        }
        if paints.len() > 32 {
            return Err("LaTeX supports at most 32 distinct colors".into());
        }
        Ok(groups)
    }
}
fn push_layers(l: &Stack<'_>, items: Layers, k: f64, signature: bool) -> Result<()> {
    let mut combined = Outline::default();
    let mut layers = vec![];
    for ((_, paint), path) in items {
        let scaled = path.mapped(|v| v * k);
        if signature {
            combined.append(&scaled)
        }
        layers.push((paint, scaled))
    }
    let b = combined.bounds();
    let mut hash = Sha256::new();
    l.table();
    for (i, (paint, path)) in layers.into_iter().enumerate() {
        if signature {
            hash.update(((paint.encode_utf16().count() * 2) as u32).to_be_bytes());
            for ch in paint.encode_utf16() {
                hash.update(ch.to_be_bytes())
            }
            hash.update((path.elements().len() as i32).to_be_bytes());
            for e in path.elements() {
                hash.update(e.kind.to_be_bytes());
                for n in [e.point.x - b.x, e.point.y - b.y] {
                    let quantized = if n.abs() < 1e12 {
                        (n * 1e6).round() / 1e6
                    } else {
                        n
                    };
                    hash.update(quantized.to_be_bytes())
                }
            }
        }
        l.table();
        l.push_path(path)?;
        l.set(-2, c"path")?;
        if !paint.is_empty() {
            l.push_string(&paint);
            l.set(-2, c"color")?
        }
        l.store(-2, i as i64 + 1)
    }
    l.set(-2, c"paths")?;
    if signature {
        l.push_json(&bounds(b, 1.))?;
        l.set(-2, c"bounds")?;
        l.push_string(&format!("{:x}", hash.finalize()));
        l.set(-2, c"signature")?;
    }
    Ok(())
}
pub(super) fn call(l: &Stack<'_>) -> Result<i32> {
    let s = l.utf8(1)?;
    if s.len() > 16384 {
        return Err("LaTeX exceeds 16384 UTF-8 bytes".into());
    }
    l.options(2)?;
    let size = l.field_number(2, c"font_size", 30.)?;
    if !(1.0..=4096.).contains(&size) {
        return Err("LaTeX font_size must be 1 to 4096".into());
    }
    let display = l.field_bool(2, c"display", true)?;
    let separate = l.field_bool(2, c"separate_terms", false)?;
    let mut colors = BTreeMap::new();
    l.get(2, c"textcolors")?;
    if l.kind(-1) != NIL {
        if l.kind(-1) != TABLE {
            return Err("LaTeX textcolors must be an ID-to-color map".into());
        }
        l.nil();
        while l.next(-2) {
            if l.kind(-2) != STRING {
                return Err("LaTeX textcolor IDs must be strings".into());
            }
            let color = match l.kind(-1) {
                BOOLEAN if !l.boolean(-1) => String::new(),
                STRING => hex(l.utf8(-1)?)?,
                _ => return Err("LaTeX textcolors must be colors or false".into()),
            };
            colors.insert(l.utf8(-2)?.to_owned(), color);
            if colors.len() > 64 {
                return Err("LaTeX textcolors supports at most 64 terms".into());
            }
            l.pop(1)
        }
    }
    l.pop(1);
    let f = ENGINE.with_borrow_mut(|engine| engine.typeset(s, display))?;
    if colors.keys().any(|k| !f.terms.contains_key(k)) {
        return Err("Unknown LaTeX textcolor term ID".into());
    }
    let k = size / 1000.;
    let by_id: serde_json::Map<_, _> = f
        .terms
        .iter()
        .map(|(id, &b)| (id.clone(), bounds(b, k)))
        .collect();
    l.push_json(
        &json!({"width":f.width*k,"height":f.height*k,"baseline":f.baseline*k,"by_id":by_id}),
    )?;
    push_layers(l, f.layers(&colors, None)?, k, false)?;
    if separate {
        let ids: BTreeSet<_> = f
            .parts
            .iter()
            .map(|p| p.owners.last().map_or("", String::as_str))
            .collect();
        l.table();
        for (i, id) in ids.into_iter().enumerate() {
            l.table();
            l.push_string(id);
            l.set(-2, c"id")?;
            push_layers(l, f.layers(&colors, Some(id))?, k, true)?;
            l.store(-2, i as i64 + 1)
        }
        l.set(-2, c"segments")?
    }
    Ok(1)
}
