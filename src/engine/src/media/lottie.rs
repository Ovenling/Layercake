//! Velato evaluates the timeline. Rasterize into premultiplied layers until
//! the final conversion to Layercake's straight RGBA image format.
mod canvas;
use base64::Engine as _;
use image::RgbaImage;
use kurbo::Affine;
use peniko::{BlendMode, Compose, Mix};
use serde_json::{Value, json};
use std::{collections::HashMap, path::Path};
use tiny_skia as sk;
use velato::{Composition, Renderer, model};

pub(super) struct Lottie {
    pub composition: Composition,
    images: HashMap<String, sk::Pixmap>,
    styles: HashMap<String, LayerStyle>,
    remap: bool,
}

// Keep mask modes that the Velato sink API otherwise reduces to plain clips.
#[derive(Default)]
struct LayerStyle {
    blend: Option<BlendMode>,
    luma: bool,
    hard_mix: bool,
    masks: Vec<(String, bool)>,
}

// Velato 0.12 imports solid layers as transform-only nodes. Represent a
// solid as its equivalent rectangle so it also works in mattes and precomps.
fn normalize_layers(
    doc: &mut Value,
    styles: &mut HashMap<String, LayerStyle>,
) -> Result<(), String> {
    for layer in doc["layers"].as_array_mut().into_iter().flatten() {
        if !layer.is_object() {
            return Err("Invalid Lottie layer".into());
        }
        let id = styles.len().to_string();
        let mut style = LayerStyle {
            luma: matches!(layer["tt"].as_u64(), Some(3 | 4)),
            ..Default::default()
        };
        if let Some(masks) = layer["masksProperties"].as_array_mut() {
            masks.retain(|m| m["mode"] != "n" && !m["pt"].is_null());
            for mask in masks {
                style.masks.push((
                    mask["mode"].as_str().unwrap_or("a").to_owned(),
                    mask["inv"].as_bool().unwrap_or(false),
                ))
            }
        }
        // The sink receives layer names, but nested indices are local to
        // each precomposition. Give each layer an unambiguous internal key.
        layer["nm"] = json!(id);
        if layer["bm"] == 16 {
            style.blend = Some(Compose::Plus.into());
            layer["bm"] = json!(0);
        }
        if layer["bm"] == 17 {
            style.blend = Some(Mix::Normal.into());
            style.hard_mix = true;
            layer["bm"] = json!(0);
        }
        styles.insert(id, style);
        if layer["ks"].is_null() {
            layer["ks"] = json!({});
        }
        let Some(ks) = layer["ks"].as_object_mut() else {
            return Err("Invalid Lottie transform".into());
        };
        let rotation = ks
            .get("rz")
            .cloned()
            .unwrap_or_else(|| json!({"a":0,"k":0}));
        ks.entry("r").or_insert(rotation);
        ks.entry("p").or_insert_with(|| json!({"a":0,"k":[0,0]}));
        if layer["ty"] == 1 {
            let w = layer["sw"].as_f64().ok_or("Missing solid width")?;
            let h = layer["sh"].as_f64().ok_or("Missing solid height")?;
            let color = layer["sc"]
                .as_str()
                .and_then(crate::paint::color::parse)
                .ok_or("Invalid Lottie solid color")?
                .map(|n| n as f64 / 255.);
            layer["ty"] = json!(4);
            layer["shapes"] = json!([
                {"ty":"rc","p":{"a":0,"k":[w/2.,h/2.]},"s":{"a":0,"k":[w,h]},"r":{"a":0,"k":0}},
                {"ty":"fl","c":{"a":0,"k":color},"o":{"a":0,"k":100},"r":1}
            ]);
        }
    }
    Ok(())
}

impl Lottie {
    pub fn new(mut desc: Value, parent: &Path) -> Result<Self, String> {
        let mut styles = HashMap::new();
        normalize_layers(&mut desc, &mut styles)?;
        for asset in desc["assets"].as_array_mut().into_iter().flatten() {
            if asset.get("layers").is_some() {
                normalize_layers(asset, &mut styles)?
            }
        }
        // Some valid but unsupported transforms currently panic upstream.
        let composition = std::panic::catch_unwind(|| Composition::from_json(desc))
            .map_err(|_| "Unsupported Lottie transform")?
            .map_err(|e| format!("Could not import Lottie animation: {e}"))?;

        let mut remap = false;
        for layer in composition
            .layers
            .iter()
            .chain(composition.assets.values().flatten())
        {
            remap |= matches!(
                layer.content,
                model::Content::Instance {
                    time_remap: Some(_),
                    ..
                }
            );
            let style = styles.get_mut(&layer.name).ok_or("Missing Lottie layer")?;
            if layer.masks.len() != style.masks.len() {
                return Err("Unsupported Lottie mask geometry".into());
            }
            if style.blend.is_none() {
                style.blend = layer.blend_mode
            }
        }
        let mut images = HashMap::new();
        for (id, asset) in &composition.images {
            let rgba = if asset.is_data_url() {
                let (_, data) = asset
                    .file_name
                    .split_once(',')
                    .ok_or("Invalid Lottie image URL")?;
                let data = base64::engine::general_purpose::STANDARD
                    .decode(data)
                    .map_err(|e| e.to_string())?;
                image::load_from_memory(&data)
                    .map_err(|e| e.to_string())?
                    .into_rgba8()
            } else {
                super::assets::load_image(
                    &parent
                        .join(asset.directory.as_deref().unwrap_or(""))
                        .join(&asset.file_name),
                    None,
                )?
            };
            let mut pix =
                sk::Pixmap::new(rgba.width(), rgba.height()).ok_or("Invalid Lottie image")?;
            for (out, p) in pix.pixels_mut().iter_mut().zip(rgba.pixels()) {
                *out = sk::ColorU8::from_rgba(p[0], p[1], p[2], p[3]).premultiply();
            }
            images.insert(id.clone(), pix);
        }
        Ok(Self {
            composition,
            remap,
            styles,
            images,
        })
    }
    pub fn render(&self, index: usize, w: u32, h: u32) -> Result<RgbaImage, String> {
        let c = &self.composition;
        let frame = c.frames.start + index as f64;
        let transform = fit(c.width as f64, c.height as f64, w as f64, h as f64);
        check_layers(c, &c.layers, frame, 0, &mut 100000)?;
        let timed;
        let c = if self.remap {
            timed = remapped(c, frame);
            &timed
        } else {
            c
        };
        canvas::draw(self, c, frame, transform, w, h)
    }
}

fn fit(width: f64, height: f64, w: f64, h: f64) -> Affine {
    let scale = (w / width).min(h / height);
    Affine::translate(((w - width * scale) * 0.5, (h - height * scale) * 0.5))
        * Affine::scale(scale)
}

fn local_frame(layer: &model::Layer, frame: f64, fps: f64) -> f64 {
    if let model::Content::Instance {
        time_remap: Some(tm),
        ..
    } = &layer.content
    {
        tm.evaluate(frame) * fps
    } else {
        (frame - layer.start_frame) / layer.stretch
    }
}

// Velato stores tm (source seconds) but evaluates precomps using st/sr.
// Resolve each instance separately: two references to one asset may sample
// different frames. The original timeline stays immutable for reverse seeks.
fn remapped(c: &Composition, frame: f64) -> Composition {
    fn resolve(
        c: &Composition,
        layers: &mut [model::Layer],
        frame: f64,
        assets: &mut HashMap<String, Vec<model::Layer>>,
    ) {
        for layer in layers {
            let local = local_frame(layer, frame, c.frame_rate);
            if let model::Content::Instance { name, .. } = &mut layer.content
                && let Some(children) = c.assets.get(name)
            {
                let mut nested = children.clone();
                resolve(c, &mut nested, local, assets);
                *name = assets.len().to_string();
                assets.insert(name.clone(), nested);
                layer.start_frame = frame - local;
                layer.stretch = 1.;
            }
        }
    }
    let mut result = c.clone();
    result.assets.clear();
    resolve(c, &mut result.layers, frame, &mut result.assets);
    result
}

// Bound cyclic references and the multiplicative cost of nested repeaters
// before entering Velato's recursive renderer.
fn check_layers(
    c: &Composition,
    layers: &[model::Layer],
    frame: f64,
    depth: usize,
    budget: &mut usize,
) -> Result<(), String> {
    fn cost(shapes: &[model::Shape], frame: f64) -> usize {
        shapes.iter().fold(1usize, |n, s| match s {
            model::Shape::Group(children, _) => n.saturating_add(cost(children, frame)),
            model::Shape::Repeater(r) => n.saturating_mul(r.evaluate(frame).as_ref().copies.max(1)),
            _ => n.saturating_add(1),
        })
    }
    if depth > 64 {
        return Err("Excessive Lottie nesting".into());
    }
    for layer in layers {
        let mut matte = layer.mask_layer;
        for _ in 0..=layers.len().min(64) {
            let Some((_, i)) = matte else { break };
            matte = layers.get(i).ok_or("Invalid Lottie matte")?.mask_layer;
        }
        if matte.is_some() {
            return Err("Cyclic or deeply nested Lottie mattes".into());
        }
        let mut parent = layer.parent;
        for _ in 0..=layers.len() {
            let Some(i) = parent else { break };
            parent = layers.get(i).ok_or("Invalid Lottie parent")?.parent;
        }
        if parent.is_some() {
            return Err("Cyclic Lottie parents".into());
        }
        let work = match &layer.content {
            model::Content::Shape(shapes) => cost(shapes, frame),
            model::Content::Instance { name, .. } => {
                if let Some(children) = c.assets.get(name) {
                    check_layers(
                        c,
                        children,
                        local_frame(layer, frame, c.frame_rate),
                        depth + 1,
                        budget,
                    )?
                }
                1
            }
            _ => 1,
        };
        *budget = budget
            .checked_sub(work)
            .ok_or("Excessive Lottie expansion")?;
    }
    Ok(())
}
#[cfg(test)]
mod tests;
