//! Headless rendering through Vulkan and desktop OpenGL. Both use the same
//! shader source, reflected layout, texture recipes and top-down pixel order.
mod batch;
mod compiler;
mod dispatch;
mod files;
pub(crate) use files::shader_source;
mod readback;
mod reflect;
pub(crate) use batch::{Batch, Brush, Canvas, Fragment, Image, World};
pub(crate) use readback::Readbacks;
mod opengl;
pub(crate) mod vulkan;
use crate::{
    effects::gpu::{shader, uniforms},
    paint::{Backend, Frame, Raster},
    scene::value::Value,
};
pub(crate) use compiler::spirv;
use serde_json::Value as Json;
use std::{
    collections::{BTreeMap, HashMap},
    path::Path,
    sync::Arc,
};
fn transparent() -> Raster {
    static EMPTY: std::sync::LazyLock<Raster> = std::sync::LazyLock::new(|| Raster::new(1, 1));
    EMPTY.clone()
}
type Result<T> = std::result::Result<T, String>;

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Kind {
    Uniform,
    Sampled,
    Image,
    Storage,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug, Hash)]
enum Format {
    Bgra,
    Half,
    Float,
    Uint,
    Head,
    Buffer,
}
impl Format {
    fn stride(self) -> usize {
        match self {
            Self::Float | Self::Uint => 16,
            Self::Half => 8,
            _ => 4,
        }
    }
}
struct Plane {
    w: u32,
    h: u32,
    format: Format,
    pixels: Option<Raster>,
    video: Option<crate::media::video::VideoRequest>,
    input: Option<usize>,
    buffer: Vec<u32>,
}
impl Plane {
    fn bytes(&self) -> usize {
        self.w as usize * self.h as usize * self.format.stride()
    }
}
struct Program {
    id: u64,
    name: String,
    compute: bool,
    source: String,
    words: Vec<u32>,
    layout: reflect::Layout,
}
impl Program {
    fn additive(&self) -> bool {
        self.name == "layercake://temporal/accumulate.frag"
    }
    fn source_over(&self) -> bool {
        matches!(
            self.name.as_str(),
            "layercake://render/layer.frag" | "layercake://render/vector.frag"
        )
    }
}
// A compiled device object is valid as long as a source cache or an
// in-flight batch still refers to the program that created it. Keep only
// a weak reference here so live shader edits can retire the old pipelines.
struct Compiled<T> {
    source: std::sync::Weak<Program>,
    object: T,
}
impl<T> Compiled<T> {
    fn new(program: &Arc<Program>, object: T) -> Self {
        Self {
            source: Arc::downgrade(program),
            object,
        }
    }
    fn live(&self) -> bool {
        self.source.strong_count() != 0
    }
}
#[derive(Default)]
pub(crate) struct Programs {
    known: HashMap<String, Arc<Program>>,
    channels: HashMap<std::path::PathBuf, (Option<std::time::SystemTime>, Raster)>,
}
const VERTEX: &str = include_str!("fullscreen.vert");
pub(crate) fn canonical(uri: &str) -> String {
    if let Some(path) = uri.strip_prefix(":/layercake/shaders/") {
        return format!(
            "layercake://shaders/{}",
            path.strip_suffix(".qsb").unwrap_or(path)
        );
    }
    uri.into()
}
fn builtin(path: &str) -> Result<&'static str> {
    let (dir, name) = path.split_once('/').ok_or("Invalid shader resource path")?;
    let bytes = match dir {
        "render" if name == "paint.glsl" => Some(include_bytes!("paint.glsl").as_slice()),
        "render" if name == "vector.frag" => Some(include_bytes!("vector.frag").as_slice()),
        "render" if name == "layer.frag" => Some(include_bytes!("layer.frag").as_slice()),
        "render" if name == "nv12.comp" => Some(include_bytes!("nv12.comp").as_slice()),
        "world" if name == "trace.frag" => Some(include_bytes!("../world/trace.frag").as_slice()),
        "shaders" => crate::bundle::shader(name),
        "direct" => crate::bundle::direct(name),
        "effects" => crate::bundle::effect(name),
        "temporal" => crate::bundle::temporal(name),
        _ => None,
    }
    .ok_or_else(|| format!("Missing shader resource {path}"))?;
    std::str::from_utf8(bytes).map_err(|e| e.to_string())
}
fn expand(path: &str, depth: usize, out: &mut String) -> Result<()> {
    if depth > 16 || out.len() > 4 << 20 {
        return Err("Shader include limit exceeded".into());
    }
    let source = builtin(path)?;
    let (dir, _) = path.split_once('/').unwrap();
    for line in source.lines() {
        let stmt = line.trim();
        if let Some(include) = stmt.strip_prefix("#include") {
            let file = include.trim().trim_matches('"');
            if let Some(absolute) = file.strip_prefix("../") {
                expand(absolute, depth + 1, out)?
            } else {
                expand(&format!("{dir}/{file}"), depth + 1, out)?
            }
        } else if !stmt.starts_with("#extension GL_GOOGLE_include_directive") {
            out.push_str(line);
            out.push('\n')
        }
    }
    Ok(())
}
fn source(name: &str) -> Result<String> {
    if let Some(path) = name.strip_prefix("layercake://") {
        let mut out = String::new();
        expand(path, 0, &mut out)?;
        Ok(out)
    } else {
        shader_source(Path::new(name))
    }
}
impl Programs {
    pub(crate) fn reset_sources(&mut self) {
        // Built-ins are immutable. Files on disk can change in place, even
        // when the author keeps the same path or channel name on reload.
        self.known
            .retain(|name, _| name.starts_with("layercake://"));
        self.channels.clear();
    }
    fn load(&mut self, name: &str) -> Result<Arc<Program>> {
        if let Some(program) = self.known.get(name) {
            return Ok(program.clone());
        }
        let source = source(name)?;
        let compute = name.ends_with(".comp") && name.starts_with("layercake://");
        let words = spirv(if compute { name } else { "layercake.frag" }, &source)
            .map_err(|e| format!("{name}: {e}"))?;
        let layout = reflect::layout(&words).map_err(|e| format!("{name}: {e}"))?;
        static NEXT: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(1);
        let program = Arc::new(Program {
            id: NEXT.fetch_add(1, std::sync::atomic::Ordering::Relaxed),
            name: name.to_owned(),
            compute,
            source,
            words,
            layout,
        });
        self.known.insert(program.name.clone(), program.clone());
        Ok(program)
    }
}
struct Pass {
    shader: Arc<Program>,
    uniform: Vec<u8>,
    bindings: BTreeMap<u32, usize>,
    groups: [u32; 2],
    scissor: Option<[u32; 4]>,
}
struct Job {
    w: u32,
    h: u32,
    planes: Vec<Plane>,
    passes: Vec<Pass>,
    opaque: bool,
}
impl Job {
    fn new(src: &Raster) -> Self {
        let mut job = Self::blank(src.w, src.h);
        job.upload(src.clone());
        job
    }
    fn plane(&mut self, w: u32, h: u32, format: Format) -> usize {
        let i = self.planes.len();
        self.planes.push(Plane {
            w,
            h,
            format,
            pixels: None,
            video: None,
            input: None,
            buffer: vec![],
        });
        i
    }
    fn upload(&mut self, src: Raster) -> usize {
        let i = self.plane(src.w, src.h, Format::Bgra);
        self.planes[i].pixels = Some(src);
        i
    }
    fn storage(&mut self, data: Vec<u32>) -> usize {
        let slot = self.plane(data.len() as u32, 1, Format::Buffer);
        self.planes[slot].buffer = data;
        slot
    }
    fn pass(
        &mut self,
        shader: Arc<Program>,
        uniform: Vec<u8>,
        bindings: BTreeMap<u32, usize>,
        groups: [u32; 2],
    ) -> Result<()> {
        for (&id, &kind) in &shader.layout.bindings {
            if kind == Kind::Uniform {
                if uniform.len() < shader.layout.bytes {
                    return Err(format!("Uniform block too small for {}", shader.name));
                }
                continue;
            }
            let plane = bindings
                .get(&id)
                .and_then(|&slot| self.planes.get(slot))
                .ok_or_else(|| format!("Missing {} binding {id}", shader.name))?;
            if (plane.format == Format::Buffer) != (kind == Kind::Storage)
                || kind == Kind::Image && plane.format == Format::Bgra
            {
                return Err("Invalid shader image binding".into());
            }
        }
        self.passes.push(Pass {
            shader,
            uniform,
            bindings,
            groups,
            scissor: None,
        });
        Ok(())
    }
}
enum Device {
    Vulkan(Box<vulkan::Device>),
    Gl(Box<opengl::Device>),
}
pub(crate) struct Graphics {
    device: Device,
    programs: Programs,
}
impl Graphics {
    pub fn reset_sources(&mut self) {
        self.programs.reset_sources()
    }

    pub fn program_count(&self) -> usize {
        match &self.device {
            Device::Vulkan(device) => device.program_count(),
            Device::Gl(device) => device.program_count(),
        }
    }

    pub fn open(backend: Backend) -> Result<Self> {
        let device = match backend {
            Backend::Vulkan => Device::Vulkan(Box::new(vulkan::Device::new()?)),
            Backend::Egl | Backend::OpenGL => Device::Gl(Box::new(opengl::Device::new()?)),
            Backend::Software => return Err("Hardware shaders require Vulkan or OpenGL.".into()),
        };
        Ok(Self {
            device,
            programs: Programs::default(),
        })
    }
    pub fn render(
        &mut self,
        input: &Raster,
        file: &str,
        params: &Json,
        channels: &Json,
        frame: Frame<'_>,
    ) -> Result<Raster> {
        let mut job = Job::new(input);
        self.programs
            .fragment(&mut job, &canonical(file), params, channels, frame)?;
        self.execute(&job)
    }
    pub fn world(&mut self, scene: World) -> Result<Raster> {
        let job = self.programs.world(scene)?;
        self.execute(&job)
    }
    pub fn video_stats(&self, profile: &mut Json) {
        if let Device::Vulkan(device) = &self.device {
            device.video_stats(profile)
        }
    }
    pub fn submit(&mut self, batch: &Batch) -> Result<Raster> {
        match &mut self.device {
            Device::Vulkan(device) => device.render_batch(batch),
            Device::Gl(device) => device.render_batch(batch),
        }
    }
    fn execute(&mut self, job: &Job) -> Result<Raster> {
        match &mut self.device {
            Device::Vulkan(device) => device.render(job),
            Device::Gl(device) => device.render(job),
        }
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn shipped_shaders_compile_and_reflect() {
        let mut shaders = Programs::default();
        let path = Path::new(env!("CARGO_MANIFEST_DIR")).join("../shaders");
        for file in std::fs::read_dir(path).unwrap().flatten() {
            let name = file.file_name().into_string().unwrap();
            if name.ends_with(".frag") {
                let shader = shaders
                    .load(&format!("layercake://shaders/{name}"))
                    .unwrap();
                assert_eq!(
                    shader.layout.bindings.get(&0),
                    Some(&Kind::Uniform),
                    "{name}"
                );
            }
        }
        for file in [
            "contour-init",
            "contour-rank",
            "contour-smooth",
            "money-poses",
            "money-sort",
            "border-objects",
            "alpha-bounds",
            "alpha-bounds-finish",
        ] {
            shaders
                .load(&format!("layercake://direct/{file}.comp"))
                .unwrap();
        }
    }
}
