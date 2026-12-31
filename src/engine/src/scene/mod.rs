//! Retained scenes shared by the render worker and the export pipeline.
pub(crate) mod capture;
pub(crate) mod graph;
pub(crate) mod layout;
pub(crate) mod schema;
pub(crate) mod temporal;
pub(crate) mod value;

use crate::{lua, paint};
pub(crate) use graph::prepare::{Clip, Layer, Layers, Metrics, Paint, Shape};
use serde_json::{Value as Json, json};
use std::{
    path::{Path, PathBuf},
    sync::Arc,
};

#[derive(Clone)]
pub(crate) struct Scene {
    graph: graph::Graph,
    schema: Arc<schema::Uniforms>,
    ready: bool,
    pub root: PathBuf,
    pub source: PathBuf,
    pub fonts: Vec<PathBuf>,
    pub width: u32,
    pub height: u32,
    pub frame: f64,
    pub duration: i64,
    pub local_blur: bool,
    pub scoped: bool,
    pub metrics: Json,
    pub still_ranges: Json,
}
impl Default for Scene {
    fn default() -> Self {
        Self {
            graph: graph::Graph::new(),
            schema: Arc::default(),
            ready: false,
            root: PathBuf::new(),
            source: PathBuf::new(),
            fonts: vec![],
            width: 1920,
            height: 1080,
            frame: 0.,
            duration: 0,
            local_blur: false,
            scoped: false,
            metrics: json!({}),
            still_ranges: json!([]),
        }
    }
}
fn dimensions(config: &Json) -> (u32, u32) {
    let size = |k: &str, d| {
        config[k]
            .as_f64()
            .filter(|&s| s > 0.)
            .map_or(d, |s| (s.round() as u32).max(1))
    };
    (size("width", 1920), size("height", 1080))
}
fn from_metadata(data: &Json) -> Result<Scene, String> {
    let mut scene = Scene::default();
    if let Some(shaders) = data.get("shaders") {
        scene.schema = Arc::new(schema::Uniforms::parse(&value::Value::from_json(shaders))?)
    }
    if let Some(fonts) = data.get("fontAssets") {
        scene.fonts = fonts
            .as_array()
            .ok_or("Live Lua font assets must be an array.")?
            .iter()
            .filter_map(Json::as_str)
            .map(PathBuf::from)
            .collect()
    }
    scene.source = data["sourceFile"].as_str().unwrap_or("").into();
    scene.root = data["sourceRoot"]
        .as_str()
        .map(PathBuf::from)
        .unwrap_or_else(|| scene.source.parent().unwrap_or(Path::new("")).to_path_buf());
    (scene.width, scene.height) = dimensions(&data["composition"]);
    scene.duration = data["composition"]["durationInFrames"]
        .as_i64()
        .unwrap_or_default();
    scene.ready = true;
    Ok(scene)
}
impl Scene {
    pub fn message(&mut self, message: &Json) -> Result<(), String> {
        if message.get("style").is_some() || message.get("styles").is_some() {
            return Err("Stylesheets are no longer supported.".into());
        }
        if message["protocolVersion"].as_f64() != Some(1.) {
            return Err("Unsupported live Lua protocol version.".into());
        }
        let changes = message["commands"]
            .as_array()
            .ok_or("Live Lua state message does not contain a mutation batch.")?;
        if message["reset"].as_bool().unwrap_or(false) {
            let mut next = from_metadata(message)?;
            next.graph.wire(changes, &next.schema)?;
            paint::text::set_fonts(&next.fonts)?;
            *self = next;
        } else {
            if !self.ready {
                return Err(
                    "Incremental live Lua mutations arrived before an initial scene.".into(),
                );
            }
            self.graph.wire(changes, &self.schema)?;
        }
        self.frame = message["frame"].as_f64().unwrap_or(self.frame);
        self.local_blur = message["localMotionBlur"].as_bool().unwrap_or_default();
        self.scoped = message["motionBlurOverrides"].as_bool().unwrap_or_default();
        if message["stillRanges"].is_array() {
            self.still_ranges = message["stillRanges"].clone()
        }
        self.metrics = message["metrics"].clone();
        Ok(())
    }
    pub fn update(&mut self, lua: &mut lua::Session, number: f64) -> Result<(), String> {
        let frame = lua.frame(number)?;
        if frame.reset {
            let mut next = Self {
                ready: true,
                root: lua.root.clone(),
                source: lua.file.clone(),
                fonts: lua.fonts.clone(),
                duration: lua.composition["durationInFrames"].as_i64().unwrap_or(0),
                still_ranges: lua.metadata["stillRanges"].clone(),
                ..Self::default()
            };
            (next.width, next.height) = dimensions(&lua.composition);
            next.graph.changes(frame.changes, &next.schema)?;
            *self = next;
        } else {
            if !self.ready {
                return Err("Missing initial Lua snapshot".into());
            }
            self.graph.changes(frame.changes, &self.schema)?;
        }
        self.frame = number;
        self.scoped = frame.scoped;
        self.local_blur = frame.local_blur;
        self.metrics = frame.metrics;
        Ok(())
    }
    pub fn prepare(&mut self) -> Result<(Layers, Metrics), String> {
        if !self.ready {
            return Err("Live Lua scene has not received its initial mutation batch.".into());
        }
        paint::text::ensure_fonts(&self.fonts)?;
        self.graph
            .prepare(self.width as i32, self.height as i32, &self.schema)
    }
    pub fn stats(&self) -> (usize, usize) {
        (self.graph.native, self.graph.copies)
    }
    pub fn inspect(&self, selected: &str, result: &mut Json) -> Result<(), String> {
        self.graph
            .inspect(&self.schema, &self.source, &self.root, selected, result)
    }
}

impl Scene {
    /// A small, asset-independent render when no Lua source is supplied.
    pub fn example(width: u32, height: u32, frame: f64, fps: f64) -> Result<Self, String> {
        let mut state = Scene {
            width,
            height,
            frame,
            ready: true,
            ..Default::default()
        };
        let scale = (width as f64 / 1920.).min(height as f64 / 1080.);
        let x = (width as f64 - 1920. * scale) / 2.
            + scale * (-500. + 620. * (frame / 60.).clamp(0., 1.));
        let y = (height as f64 - 1080. * scale) / 2.;
        let color = if frame.floor() < fps.floor() {
            "#ff3355"
        } else {
            "#4488ff"
        };
        let node = json!({"type":"Scene","children":[
            {"type":"Rectangle","props":{"x":x,"y":y+380.*scale,"width":900.*scale,"height":320.*scale,
                "radius":32.*scale,"stroke":color,"strokeWidth":2.*scale,"fill":"#ffffff"}},
            {"type":"Text","props":{"x":x+30.*scale,"y":y+490.*scale,"width":840.*scale,"height":120.*scale,
                "fontSize":72.*scale,"fontWeight":700,"text":"Native motion graphics","color":color,"verticalAlign":"center"}}
        ]});
        state.graph.tree(&node, &state.schema)?;
        Ok(state)
    }
}
#[cfg(test)]
mod native_tests {
    use super::*;
    fn scene() -> Scene {
        let mut s = Scene::default();
        s.message(&json!({"protocolVersion":1,"reset":true,"commands":[
            {"op":"create","id":1,"nodeType":"Rectangle"},
            {"op":"setProperty","id":1,"key":"width","value":8},
            {"op":"insert","parent":0,"child":1},
            {"op":"create","id":2,"nodeType":"Text"},
            {"op":"setProperty","id":2,"key":"text","value":"hello"},
            {"op":"insert","parent":0,"child":2}
        ]}))
        .unwrap();
        s
    }
    #[test]
    fn moving_a_group_shares_local_paint_but_keeps_the_new_transform() {
        let mut scene = Scene::default();
        scene
            .message(&json!({"protocolVersion":1,"reset":true,"commands":[
                {"op":"create","id":1,"nodeType":"Group"},
                {"op":"insert","parent":0,"child":1},
                {"op":"create","id":2,"nodeType":"Rectangle"},
                {"op":"setProperty","id":2,"key":"width","value":90},
                {"op":"setProperty","id":2,"key":"height","value":130},
                {"op":"setProperty","id":2,"key":"shadowBlur","value":12},
                {"op":"insert","parent":1,"child":2}
            ]}))
            .unwrap();
        let (initial, _) = scene.prepare().unwrap();
        scene
            .message(&json!({"protocolVersion":1,"commands":[
                {"op":"setProperty","id":1,"key":"x","value":47},
                {"op":"setProperty","id":1,"key":"opacity","value":0.25}
            ]}))
            .unwrap();
        let (moved, _) = scene.prepare().unwrap();
        assert_eq!(moved[0].matrix.translation.x, 47.);
        assert_eq!(moved[0].opacity, 0.25);
        assert_eq!(initial[0].opacity, 1.);
        assert!(Arc::ptr_eq(&initial[0].paint, &moved[0].paint));
        scene
            .message(&json!({"protocolVersion":1,"commands":[
                {"op":"setProperty","id":2,"key":"shadowBlur","value":18}
            ]}))
            .unwrap();
        let (edited, _) = scene.prepare().unwrap();
        assert_eq!(edited[0].shadow_blur, 18.);
        assert_eq!(moved[0].shadow_blur, 12.);
        assert!(!Arc::ptr_eq(&moved[0].paint, &edited[0].paint));
    }
    #[test]
    fn revealing_an_image_keeps_the_following_text_layout() {
        let mut s = Scene::default();
        s.message(&json!({"protocolVersion":1,"reset":true,"commands":[
            {"op":"create","id":1,"nodeType":"Image"},
            {"op":"setProperty","id":1,"key":"opacity","value":0},
            {"op":"insert","parent":0,"child":1},
            {"op":"create","id":2,"nodeType":"Text"},
            {"op":"setProperty","id":2,"key":"text","value":"hello"},
            {"op":"insert","parent":0,"child":2}
        ]}))
        .unwrap();
        let (before, _) = s.prepare().unwrap();
        s.message(&json!({"protocolVersion":1,"commands":[
            {"op":"setProperty","id":1,"key":"opacity","value":1},
            {"op":"setProperty","id":1,"key":"src","value":"photo.png"}
        ]}))
        .unwrap();
        let (after, _) = s.prepare().unwrap();
        assert_eq!(before.len(), 1);
        assert_eq!(after.len(), 2);
        assert!(Arc::ptr_eq(&before[0], &after[1]));
    }

    #[test]
    fn retains_old_frames_and_rejects_partial_mutation() {
        let mut s = scene();
        let (frame, _) = s.prepare().unwrap();
        assert_eq!(frame.len(), 2);
        let bad = json!({"protocolVersion":1,"commands":[
            {"op":"setProperty","id":1,"key":"width","value":90},
            {"op":"insert","parent":55,"child":1}
        ]});
        assert!(s.message(&bad).is_err());
        assert_eq!(s.prepare().unwrap().0[0].shape.width, 8.);
        s.message(&json!({"protocolVersion":1,"commands":[bad["commands"][0]]}))
            .unwrap();
        assert_eq!(s.prepare().unwrap().0[0].shape.width, 90.);
        assert_eq!(frame[0].shape.width, 8.);
    }
    #[test]
    fn inspection_reflects_validated_properties() {
        let s = scene();
        let mut out = json!({});
        s.inspect("root/1", &mut out).unwrap();
        assert_eq!(out["layers"][1]["label"], "Text  ·  hello");
        assert_eq!(out["properties"][0]["value"], "hello")
    }
}
