//! The same in-process composition runtime serves the preview protocol, the
//! renderer and audio preparation. Only the owning thread touches Lua.
mod captions;
mod delta;
mod helpers;
mod host;
mod modules;
mod stack;
mod values;

mod assets;
mod data;
mod highlight;
mod http;
mod math;
mod native;
mod path;
mod shader;
mod text;
pub use host::run as run_host;

use crate::scene::value::{Key, Value};
use serde_json::{Value as Json, json};
use stack::*;
use std::{
    cell::RefCell,
    path::{Path, PathBuf},
    time::Instant,
};

pub(crate) enum Change {
    Create(i32, Key),
    Insert(i32, i32),
    Set(i32, Key, Value),
    Reset(i32, Key),
}
impl Change {
    pub(crate) fn json(&self) -> Json {
        match self {
            Self::Create(id, name) => json!({"op":"create","id":id,"nodeType":name.as_ref()}),
            Self::Insert(parent, id) => json!({"op":"insert","parent":parent,"child":id}),
            Self::Set(id, key, value) => {
                json!({"op":"setProperty","id":id,"key":key.as_ref(),"value":value.json()})
            }
            Self::Reset(id, key) => json!({"op":"resetProperty","id":id,"key":key.as_ref()}),
        }
    }
}
struct Context {
    force_snapshot: bool,
    shaders: RefCell<shader::Shaders>,
    changes: RefCell<Vec<Change>>,
}
impl Context {
    fn emit(&self, c: Change) {
        self.changes.borrow_mut().push(c)
    }
}

pub(crate) struct Frame {
    pub changes: Vec<Change>,
    pub reset: bool,
    pub local_blur: bool,
    pub scoped: bool,
    pub markers: Json,
    pub timeline: Json,
    pub metrics: Json,
    pub number: f64,
}

pub(crate) struct Session {
    lua: Stack<'static>,
    first: bool,
    delta: delta::Delta,
    ctx: Context,
    pub file: PathBuf,
    pub root: PathBuf,
    pub metadata: Json,
    pub composition: Json,
    pub props: Json,
    pub fonts: Vec<PathBuf>,
    pub assets: Json,
}
impl Drop for Session {
    fn drop(&mut self) {
        self.lua.close()
    }
}

fn install(l: &Stack<'_>, directory: &str) -> Result<()> {
    l.global(c"package");
    l.get(-1, c"preload")?;
    for module in modules::PRELOAD {
        l.load(module.chunk, module.source)?;
        l.set(-2, module.name)?;
    }
    l.pop(2);
    l.load(modules::SCENE.0, modules::SCENE.1)?;
    l.call(0, 1)?;
    // Save the explicit timing constructor while registering the separate
    // animation.seconds conversion. Native helpers capture this root table.
    l.get(1, c"seconds")?;
    l.duplicate(1);
    helpers::install(l)?;
    native::install(l)?;
    l.truncate(2);
    l.load(modules::AUDIO.0, modules::AUDIO.1)?;
    l.call(0, 1)?;
    l.duplicate(1);
    l.call(1, 0)?;
    for &(category, names) in modules::CATEGORIES {
        l.get(1, category)?;
        if l.kind(-1) == NIL {
            l.pop(1);
            l.table()
        }
        for &name in names {
            l.get(1, name)?;
            l.set(-2, name)?;
            l.nil();
            l.set(1, name)?;
        }
        l.set(1, category)?;
    }
    l.set(1, c"seconds")?;
    l.publish(c"Layercake");
    l.install(modules::TRANSITIONS)?;
    l.install(modules::COMPONENTS)?;
    l.global(c"Layercake");
    native::bind(l, c"_image_info", "image_info")?;
    l.get(-1, c"_install_motion_styles")?;
    l.call(0, 0)?;
    l.pop(1);
    l.install(modules::TEXT_ENTRANCES)?;
    l.push_string(directory);
    l.registry(c"Layercake.sourceDirectory");
    l.global(c"package");
    l.get(-1, c"path")?;
    let local = Path::new(directory).join("?.lua");
    let search = format!("{};{}", local.display(), l.string(-1).text());
    l.pop(1);
    l.push_string(&search);
    l.set(-2, c"path")?;
    #[cfg(windows)]
    {
        // Lua's built-in file searcher uses narrow fopen on Windows.
        // Keep preloaded and native searchers in their original positions.
        l.get(-1, c"searchers")?;
        l.push_string("lua_file_searcher");
        l.closure(-1, 1);
        l.store(-2, 2);
        l.pop(1);
    }
    l.pop(1);
    Ok(())
}

fn duration(l: &Stack<'_>) -> Option<f64> {
    if l.kind(-1) != TABLE {
        return None;
    }
    l.raw(-1, c"duration_in_frames");
    let value = match l.kind(-1) {
        NIL | FUNCTION => None,
        NUMBER => Some(l.number(-1)),
        _ => Some(f64::NAN),
    };
    l.pop(1);
    value
}
fn checked_duration(frames: f64) -> Result<i32> {
    if !(1.0..=i32::MAX as f64).contains(&frames) || frames.fract() != 0. {
        return Err("duration_in_frames must be a positive integer".into());
    }
    Ok(frames as i32)
}

impl Session {
    pub fn load(file: &Path, props: Json, width: i32, height: i32, fps: f64) -> Result<Self> {
        let file = std::path::absolute(file).map_err(|e| e.to_string())?;
        let root = file.parent().ok_or("Missing source directory")?.to_owned();
        let mut s = Self {
            lua: Stack::new()?,
            first: true,
            delta: delta::Delta::default(),
            ctx: Context {
                force_snapshot: std::env::var_os("LAYERCAKE_DISABLE_LUA_INCREMENTAL").is_some(),
                shaders: RefCell::new(shader::Shaders::new(root.clone())),
                changes: RefCell::new(Vec::new()),
            },
            file,
            root,
            props,
            composition: json!({"width":width,"height":height,"fps":fps}),
            fonts: vec![],
            assets: json!({}),
            metadata: json!({}),
        };
        s.initialize()?;
        Ok(s)
    }
    fn initialize(&mut self) -> Result<()> {
        let l = &self.lua;
        install(l, &self.root.to_string_lossy())?;
        l.budget();
        l.file(&self.file)?;
        l.call(0, 1)?;
        if l.kind(-1) != TABLE {
            return Err("Lua composition must return a table with a render function".into());
        }
        for key in [c"style", c"styles"] {
            l.raw(-1, key);
            if !matches!(l.kind(-1), NIL | FUNCTION) {
                return Err(
                    "Stylesheets are no longer supported; define properties inline on each node."
                        .into(),
                );
            }
            l.pop(1);
        }
        for (name, key) in [("width", c"width"), ("height", c"height"), ("fps", c"fps")] {
            l.raw(-1, key);
            if l.kind(-1) == NUMBER {
                self.composition[name] = crate::scene::value::Value::Number(l.number(-1)).json()
            }
            l.pop(1);
        }
        let declared = duration(l);
        self.metadata = l.json(-1)?;
        (self.assets, self.fonts) = assets::resolve(&self.root, &self.metadata["assets"])?;
        crate::paint::text::set_fonts(&self.fonts)?;
        self.ctx
            .shaders
            .borrow_mut()
            .declare(&self.metadata["shaders"])?;
        let mut defaults = self.metadata["props"]
            .as_object()
            .cloned()
            .unwrap_or_default();
        if let Some(props) = self.props.as_object() {
            defaults.extend(props.clone());
        }
        self.props = Json::Object(defaults);
        l.publish(c"__composition");
        l.global(c"Layercake");
        l.push_json(&self.assets)?;
        l.set(-2, c"_resolved_assets")?;
        l.pop(1);
        l.global(c"__composition");
        l.get(-1, c"resolve_metadata")?;
        let computed = if l.kind(-1) == FUNCTION {
            l.push_json(&self.props)?;
            l.budget();
            l.call(1, 1)?;
            duration(l)
        } else {
            None
        };
        if let Some(frames) = computed.or(declared) {
            self.composition["durationInFrames"] = checked_duration(frames)?.into();
        }

        l.truncate(0);
        Ok(())
    }
    pub fn frame(&mut self, frame: f64) -> Result<Frame> {
        self.ctx.changes.borrow_mut().clear();
        self.ctx.shaders.borrow_mut().begin_frame();
        let result = self.render_frame(frame);
        self.lua.truncate(0);
        result
    }
    fn render_frame(&mut self, frame: f64) -> Result<Frame> {
        let ctx = &self.ctx;
        let (mut markers, mut timeline) = (json!([]), json!({}));
        if !frame.is_finite() || frame < 0. {
            return Err("Invalid Lua session or frame".into());
        }
        let start = Instant::now();
        let l = &self.lua;
        l.budget();
        l.global(c"__composition");
        l.get(-1, c"render")?;
        if frame.fract() == 0. && frame < i64::MAX as f64 {
            l.push_integer(frame as i64)
        } else {
            l.push_number(frame)
        }
        l.push_json(&self.props)?;
        l.push_json(&self.composition)?;
        l.call(3, 1)?;
        let callback_ms = start.elapsed().as_secs_f64() * 1000.;
        let pending = self.delta.collect(l, ctx, self.first)?;
        for (method, out, fps) in [
            (c"cue_markers", &mut markers, true),
            (c"timeline_sections", &mut timeline, false),
        ] {
            l.get(1, method)?;
            if l.kind(-1) == FUNCTION {
                if fps {
                    l.push_number(self.composition["fps"].as_f64().unwrap_or(60.))
                }
                l.call(i32::from(fps), 1)?;
                let data = l.json(-1)?;
                if (fps && data.is_array()) || (!fps && data.is_object()) {
                    *out = data;
                }
            }
            l.pop(1);
        }
        // A failed callback must never acknowledge pending scene changes.
        let evaluation_ms = start.elapsed().as_secs_f64() * 1000.;
        let metrics = self.delta.commit(l, pending)?;
        self.first = false;
        let changes = ctx.changes.take();
        let profile = json!({"commandCount":changes.len(),"evaluationMs":evaluation_ms,
            "luaNodesConverted":metrics.nodes,"luaPropertiesConverted":metrics.properties,
            "luaRetainedNodesReused":metrics.reused,"luaPropertiesCompared":metrics.compared,
            "luaChangeDescriptorsBuilt":metrics.descriptors,"luaShaderFileReads":ctx.shaders.borrow().reads,
            "luaCallbackMs":callback_ms,"luaDeltaMs":metrics.collect_ms,"luaAckMs":metrics.ack_ms});
        Ok(Frame {
            changes,
            reset: metrics.reset,
            local_blur: metrics.local_blur,
            scoped: metrics.scoped,
            number: frame,
            markers,
            timeline,
            metrics: profile,
        })
    }
    pub fn message(&self, frame: Frame, kind: &str) -> Json {
        let commands: Vec<_> = frame.changes.iter().map(Change::json).collect();
        let mut data = json!({"protocolVersion":1,"type":kind,"frame":crate::scene::value::Value::Number(frame.number).json(),"reset":frame.reset,
            "commands":commands,"sourceFile":self.file,"sourceRoot":self.root,"composition":self.composition,
            "stillRanges":self.metadata["stillRanges"].as_array().cloned().unwrap_or_default(),
            "markers":frame.markers,"timelineSections":frame.timeline,"fontAssets":self.fonts,
            "resolvedAssets":self.assets,"localMotionBlur":frame.local_blur,"motionBlurOverrides":frame.scoped,
            "inputProps":self.props,"metrics":frame.metrics});
        if let Some(inputs) = self.metadata.get("inputs") {
            data["inputs"] = inputs.clone();
        }
        data
    }
    pub fn prepare_audio(&mut self) -> Result<()> {
        let audio = self.audio_data();
        self.lua.truncate(0);
        self.metadata["audio"] = audio?;
        Ok(())
    }
    fn audio_data(&self) -> Result<Json> {
        let l = &self.lua;
        l.budget();
        l.global(c"__composition");
        l.get(1, c"prepare_audio")?;
        if l.kind(-1) == FUNCTION {
            l.push_json(&self.composition)?;
            l.push_json(&self.props)?;
            l.call(2, 0)?;
        } else {
            // Raw composition tables still support scheduled sound effects.
            l.pop(1);
            l.global(c"Layercake");
            l.get(-1, c"_sfx")?;
            l.get(-1, c"_tracks")?;
            l.get(1, c"audio")?;
            l.call(1, 1)?;
            l.set(1, c"audio")?;
            l.truncate(1);
        }
        l.get(1, c"audio")?;
        let check = || -> Result<()> {
            if l.kind(-1) == TABLE {
                l.get(-1, c"sounds")?;
                if l.kind(-1) != NIL {
                    values::check_sound(l, -1, 0)?
                }
                l.pop(1);
            }
            Ok(())
        };
        if l.kind(-1) == TABLE && l.length(-1) > 0 {
            for i in 1..=l.length(-1) {
                l.at(-1, i as i64);
                check()?;
                l.pop(1);
            }
        } else {
            check()?
        }
        l.json(-1)
    }
    pub fn volume(&self, track: i32, frame: f64, fps: f64) -> Result<f64> {
        let result = self.read_volume(track, frame, fps);
        self.lua.truncate(0);
        result
    }
    fn read_volume(&self, track: i32, frame: f64, fps: f64) -> Result<f64> {
        let l = &self.lua;
        l.budget();
        l.global(c"__composition");
        l.get(1, c"audio")?;
        let index = i64::from(track) + 1;
        if l.kind(-1) == TABLE && l.length(-1) > 0 {
            l.at(-1, index)
        }
        l.get(-1, c"volume")?;
        if l.kind(-1) == NIL {
            return Ok(1.);
        }
        if l.kind(-1) == FUNCTION {
            l.table();
            for (name, v) in [(c"frame", frame), (c"time", frame / fps), (c"fps", fps)] {
                l.push_number(v);
                l.set(-2, name)?;
            }
            l.call(1, 1)
                .map_err(|e| format!("Audio track {index} volume: {e}"))?;
        }
        if l.kind(-1) == NUMBER {
            let n = l.number(-1);
            if n.is_finite() && n >= 0. {
                return Ok(n);
            }
        }
        Err(format!(
            "Audio track {index} volume must be a finite non-negative number"
        ))
    }
}

impl Stack<'_> {
    fn json(&self, i: i32) -> Result<Json> {
        values::read(self, i, false).map(|v| v.json())
    }
    fn push_json(&self, v: &Json) -> Result<()> {
        if !self.check(4) {
            return Err("Lua props exceed available stack space".into());
        }
        match v {
            Json::Null => self.nil(),
            Json::Bool(b) => self.push_bool(*b),
            Json::Number(n) => self.push_number(n.as_f64().ok_or("Invalid number")?),
            Json::String(s) => self.push_string(s),
            Json::Array(a) => {
                self.table();
                for (i, item) in a.iter().enumerate() {
                    self.push_json(item)?;
                    self.store(-2, (i + 1) as i64)
                }
            }
            Json::Object(o) => {
                self.table();
                for (key, val) in o {
                    self.push_string(key);
                    self.push_json(val)?;
                    self.cache(-3)
                }
            }
        }
        Ok(())
    }
    fn root(&self) -> PathBuf {
        self.raw(mlua_sys::LUA_REGISTRYINDEX, c"Layercake.sourceDirectory");
        let root = PathBuf::from(self.string(-1).text());
        self.pop(1);
        root
    }
    fn utf8(&self, index: i32) -> Result<&str> {
        if !matches!(self.kind(index), STRING | NUMBER) {
            return Err(format!("bad argument #{index} (string expected)"));
        }
        std::str::from_utf8(self.string(index).slice()).map_err(|_| "Expected valid UTF-8".into())
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn metadata_duration_is_exact() {
        assert_eq!(checked_duration(45.), Ok(45));
        for n in [0., -1., f64::NAN, 1.5, i32::MAX as f64 + 1.] {
            assert!(checked_duration(n).is_err())
        }
    }
}
