//! A renderer is local to one worker. Immutable draw lists may be shared by
//! multiple renderers, while clocks, asset caches and GPU objects stay local.
mod hardware;
mod outlines;
use super::{Raster, shapes, text};
use crate::gpu;
use crate::{
    effects::{self, History, gpu::shader::shader},
    geometry,
    media::assets::{self, Animated},
    scene::{Layer, Layers, Paint, Scene, capture},
};
use glam::{Affine2, Vec2};
use serde_json::{Value as Json, json};
use std::{
    collections::HashMap,
    path::{Path, PathBuf},
    sync::{Arc, Weak},
    time::SystemTime,
};

type Result<T> = std::result::Result<T, String>;
type Key = (u64, u64);

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub(crate) enum Backend {
    Software,
    Vulkan,
    Egl,
    OpenGL,
}
impl Backend {
    pub fn default_name() -> &'static str {
        #[cfg(windows)]
        if !crate::gpu::vulkan::available() {
            return "software";
        }
        "vulkan"
    }
    pub fn parse(name: &str) -> Result<Self> {
        match name.trim().to_ascii_lowercase().as_str() {
            "software" => Ok(Self::Software),
            "vulkan" => Ok(Self::Vulkan),
            "egl" => Ok(Self::Egl),
            "opengl" => Ok(Self::OpenGL),
            _ => Err(format!("Unknown rendering backend: {name}")),
        }
    }
}
#[derive(Clone, Copy)]
pub(crate) struct Frame<'a> {
    pub root: &'a Path,
    pub frame: f64,
    pub fps: f64,
    authored_size: (u32, u32),
}
impl<'a> Frame<'a> {
    fn new(scene: &'a Scene, output: (u32, u32), percent: f64, fps: f64) -> Self {
        // Prefer the composition dimensions when the output was rounded
        // (e.g. a 101 px scene at 50%). Explicit CLI dimensions can differ.
        let logical = |actual: u32, declared: u32| {
            if (declared as f64 * percent / 100.).round().max(1.) as u32 == actual {
                declared
            } else {
                (actual as f64 * 100. / percent).round().max(1.) as u32
            }
        };
        Self {
            root: &scene.root,
            frame: scene.frame,
            fps,
            authored_size: (
                logical(output.0, scene.width),
                logical(output.1, scene.height),
            ),
        }
    }

    pub fn seconds(&self) -> f64 {
        self.frame / self.fps.max(0.0001)
    }
    pub fn path(&self, name: &str) -> Result<PathBuf> {
        if name.is_empty() {
            return Err("Missing media source".into());
        }
        if name.starts_with("file:") {
            return url::Url::parse(name)
                .ok()
                .and_then(|u| u.to_file_path().ok())
                .ok_or_else(|| format!("Invalid file URL: {name}"));
        }
        Ok(self.root.join(name))
    }
}

enum Art {
    Text(Vec<text::draw::Ink>),
    Shape(geometry::Path),
}
struct Prepared {
    paint: Weak<Paint>,
    // Fading selector backgrounds compensate for overlap using the final
    // layer opacity when preparing the glyphs. Other tiles apply it at draw.
    selection_opacity: Option<f64>,
    art: Art,
    touched: u64,
    tile: Option<hardware::Tile>,
}
struct Asset<T> {
    stamp: Option<SystemTime>,
    touched: u64,
    data: T,
}
fn cached<'a, T>(
    cache: &'a mut HashMap<PathBuf, Asset<T>>,
    path: &Path,
    tick: u64,
    open: impl FnOnce() -> Result<T>,
) -> Result<&'a mut T> {
    let stamp = std::fs::metadata(path).ok().and_then(|m| m.modified().ok());
    if !cache.get(path).is_some_and(|old| old.stamp == stamp) {
        let data = open()?;
        cache.insert(
            path.into(),
            Asset {
                stamp,
                touched: tick,
                data,
            },
        );
    }
    let a = cache.get_mut(path).unwrap();
    a.touched = tick;
    Ok(&mut a.data)
}
pub(crate) struct Renderer {
    pub backend: Backend,
    graphics: Option<crate::gpu::Graphics>,
    pub programs: gpu::Programs,
    pub readbacks: u64,
    world: crate::world::Cache,
    geometry: HashMap<Key, Prepared>,
    history: HashMap<Key, (u64, History)>,
    images: HashMap<PathBuf, Asset<Raster>>,
    animations: HashMap<PathBuf, Asset<Animated>>,
    pub videos: crate::media::video::VideoCache,
    tick: u64,
    pub counters: Json,
    pub transparent: bool,
    pub hardware_video: bool,
}
fn size(p: &Layer) -> Result<(u32, u32)> {
    let w = (p.shape.width.round() as u32).max(1);
    let h = (p.shape.height.round() as u32).max(1);
    Raster::validate(w, h)?;
    Ok((w, h))
}
fn kind(e: &Json) -> &str {
    e["type"].as_str().unwrap_or_default()
}
pub(crate) fn temporal(e: &Json) -> bool {
    matches!(
        effects::normalize(kind(e)).as_ref(),
        "echo" | "trail" | "slit-scan" | "time-displace" | "stutter" | "freeze" | "frame-blend"
    )
}

impl Renderer {
    pub fn new(backend: Backend) -> Self {
        Self {
            backend,
            readbacks: 0,
            programs: Default::default(),
            world: Default::default(),
            graphics: None,
            videos: Default::default(),
            geometry: Default::default(),
            history: Default::default(),
            images: Default::default(),
            animations: Default::default(),
            tick: 0,
            counters: json!({}),
            hardware_video: false,
            transparent: false,
        }
    }
    pub fn reset(&mut self) {
        self.history.clear();
        self.geometry.clear();
        self.images.clear();
        self.animations.clear();
        self.world = Default::default();
        self.programs.reset_sources();
        if let Some(graphics) = &mut self.graphics {
            graphics.reset_sources();
        }
    }
    pub fn render(
        &mut self,
        scene: &Scene,
        layers: &Layers,
        w: u32,
        h: u32,
        percent: f64,
        fps: f64,
    ) -> Result<Raster> {
        Raster::validate(w, h)?;
        if self.backend != Backend::Software
            && std::env::var_os("LAYERCAKE_DISABLE_GPU_PRIMITIVES").is_none()
        {
            let mut batch = gpu::Batch::default();
            self.plan(&mut batch, scene, layers, (w, h), percent, fps)?;
            return self.submit(&batch);
        }
        self.begin_frame();
        let frame = Frame::new(scene, (w, h), percent, fps);
        let mut canvas = self.compose(
            layers,
            w,
            h,
            Affine2::from_scale(Vec2::splat((percent / 100.) as f32)),
            frame,
        )?;
        if !self.transparent {
            // Premultiplied RGB already contains the contribution over black.
            for v in canvas.pixels_mut() {
                *v |= 0xff000000
            }
        }
        self.end_frame();
        Ok(canvas)
    }
    fn begin_frame(&mut self) {
        if std::env::var_os("LAYERCAKE_DISABLE_GEOMETRY_CACHE").is_some() {
            self.geometry.clear();
        }
        if std::env::var_os("LAYERCAKE_DISABLE_IMAGE_RETENTION").is_some() {
            self.images.clear();
            self.animations.clear();
        }
        self.tick = self.tick.wrapping_add(1);
        self.counters = json!({"cpuDecodedVideoFrames":0,"cpuVideoFrameCacheHits":0,"gpuDecodedVideoFrames":0,"gpuVideoFrameCacheHits":0});
    }
    fn end_frame(&mut self) {
        self.counters["scene3dCacheBytes"] = self.world.retained().into();
        self.counters["cpuVideoFrameCacheBytes"] = self.videos.retained().into();
        self.history.retain(|_, (time, _)| *time == self.tick);
        self.geometry.retain(|_, v| v.touched == self.tick);
        self.images.retain(|_, v| v.touched == self.tick);
        self.animations.retain(|_, v| v.touched == self.tick);
    }
    fn compose(
        &mut self,
        layers: &Layers,
        w: u32,
        h: u32,
        base: Affine2,
        frame: Frame<'_>,
    ) -> Result<Raster> {
        let mut canvas = Raster::new(w, h);
        let passes = capture::passes(layers);
        if passes.iter().all(|p| p.matte.is_none() && !p.hidden) {
            // Draw directly in paint order when no one reads another layer.
            // No temporary full-frame allocations for ordinary vector scenes.
            for pass in passes {
                let p = &layers[pass.source];
                if p.opacity <= 0. && p.effects.is_empty() {
                    continue;
                }
                if pass.blend == 0
                    && p.masks.is_empty()
                    && p.effects.is_empty()
                    && p.kind.as_ref() != "RichText"
                {
                    self.draw(&mut canvas, p, base * p.matrix, frame)?;
                } else {
                    let source = self.capture(p, w, h, base, frame)?;
                    Self::merge(&mut canvas, &source, p, pass.blend)?;
                }
            }
            return Ok(canvas);
        }
        let mut sources = vec![None; layers.len()];
        let mut rendered = 0;
        for pass in passes {
            while rendered < pass.through {
                sources[rendered] = Some(self.capture(&layers[rendered], w, h, base, frame)?);
                rendered += 1;
            }
            // A visible matte can be its own input. Take both references before
            // releasing a slot so editing a copy cannot change another read.
            let mut src = sources[pass.source].clone().unwrap();
            let matte = pass.matte.and_then(|i| sources[i].clone());
            if pass.release_source {
                sources[pass.source] = None
            }
            if pass.release_matte
                && let Some(i) = pass.matte
            {
                sources[i] = None
            }
            if pass.hidden {
                continue;
            }
            if let Some(mask) = matte {
                src.matte(&mask, pass.matte_mode)
            }
            Self::merge(&mut canvas, &src, &layers[pass.source], pass.blend)?;
        }
        Ok(canvas)
    }
    fn merge(canvas: &mut Raster, src: &Raster, p: &Layer, blend: i32) -> Result<()> {
        if blend == 15
            && let Some(pair) = p
                .effects
                .iter()
                .find(|e| kind(e) == "scene-transition-pair")
        {
            return canvas.paired(src, pair);
        }
        canvas.composite(src, blend);
        Ok(())
    }
    fn capture(
        &mut self,
        p: &Layer,
        w: u32,
        h: u32,
        base: Affine2,
        frame: Frame<'_>,
    ) -> Result<Raster> {
        let matrix = base * p.matrix;
        let local = p.shape.width > 0.
            && p.shape.height > 0.
            && p.effects.iter().any(|e| !shader(kind(e)).is_empty());
        // A screen-space software effect addresses the authored pixel grid,
        // including its noise seed, distances and overlays. Resolve it there
        // before scaling for Preview or a resized export. The GPU path also
        // uses this branch when an effect needs a software capture.
        if !local
            && base != Affine2::IDENTITY
            && p.effects.iter().any(|e| kind(e) != "scene-transition-pair")
        {
            let (aw, ah) = frame.authored_size;
            if Raster::validate(aw, ah).is_ok() {
                let full = self.capture(p, aw, ah, Affine2::IDENTITY, frame)?;
                let mut scaled = Raster::new(w, h);
                scaled.blit(&full, base, 1.);
                return Ok(scaled);
            }
        }
        let (cw, ch) = if local { size(p)? } else { (w, h) };
        let mut src = Raster::new(cw, ch);
        if !matrix.is_finite() || matrix.matrix2.determinant() == 0. {
            return Ok(Raster::new(w, h));
        }
        let mut tracks = None;
        if local {
            let mut child = p.clone();
            if p.kind.as_ref() == "Composite"
                && let Some(e) = p.effects.first()
                && shader(kind(e)) == shader("dashed_outline")
                && let Some(open) = self.outlines(p, &e["params"], frame)?
            {
                child.children = open.children;
                tracks = Some(open.tracks);
            }
            child.opacity = 1.;
            self.draw(&mut src, &child, Affine2::IDENTITY, frame)?;
        } else {
            self.draw(&mut src, p, matrix, frame)?
        }
        shapes::masks(
            &mut src,
            &p.masks,
            if local { p.matrix.inverse() } else { base },
        );
        if !p.effects.is_empty() {
            let persist = p.effects.iter().any(temporal);
            let mut history = if persist {
                self.history
                    .remove(&p.identity)
                    .map(|x| x.1)
                    .unwrap_or_default()
            } else {
                History::default()
            };
            let original = src.clone();
            if persist {
                history.begin(&original, &p.effects, frame.frame.round() as i64)
            }
            for e in p.effects.iter() {
                let file = shader(kind(e));
                if !file.is_empty() {
                    src = self.shader(&src, file, &e["params"], &Json::Null, frame)?;
                    if let Some(mut overlay) = tracks.take() {
                        shapes::masks(&mut overlay, &p.masks, p.matrix.inverse());
                        src.composite(&overlay, 0);
                    }
                } else {
                    history.apply(&mut src, &original, e)
                }
            }
            if persist {
                history.finish(original);
                self.history.insert(p.identity, (self.tick, history));
            }
        }
        if !local {
            return Ok(src);
        }
        let mut dest = Raster::new(w, h);
        dest.blit(&src, matrix, p.opacity);
        Ok(dest)
    }
    fn shader(
        &mut self,
        src: &Raster,
        file: &str,
        params: &Json,
        _channels: &Json,
        frame: Frame<'_>,
    ) -> Result<Raster> {
        if self.backend != Backend::Software {
            if self.graphics.is_none() {
                self.graphics = Some(crate::gpu::Graphics::open(self.backend)?)
            }
            let image = self
                .graphics
                .as_mut()
                .unwrap()
                .render(src, file, params, _channels, frame)?;
            self.counters["gpuEffectCaptures"] =
                (self.counters["gpuEffectCaptures"].as_u64().unwrap_or(0) + 1).into();
            return Ok(image);
        }
        let path = gpu::canonical(file);
        if !effects::gpu::shader::resources(&path).gpu_only
            && let Some(name) = path
                .rsplit('/')
                .next()
                .and_then(|name| name.strip_suffix(".frag"))
            && let Some(image) = src.filter_fallback(name, params, frame.seconds())
        {
            return Ok(image);
        }
        Err(
            "Native shaders and source-processing filters require Vulkan or OpenGL rendering."
                .into(),
        )
    }
    fn draw(
        &mut self,
        canvas: &mut Raster,
        p: &Layer,
        matrix: Affine2,
        frame: Frame<'_>,
    ) -> Result<()> {
        if p.opacity <= 0. || !matrix.is_finite() || matrix.matrix2.determinant() == 0. {
            return Ok(());
        }
        match p.kind.as_ref() {
            "Image" | "Video" | "Shader" | "Composite" | "Scene3D" => {
                let (w, h) = size(p)?;
                let src = match p.kind.as_ref() {
                    "Image" => self.image(p, frame, w, h)?,
                    "Video" => self.video(p, frame)?,
                    "Scene3D" => {
                        if self.backend == Backend::Software {
                            return Err("3D scenes require Vulkan or OpenGL rendering.".into());
                        }
                        if self.graphics.is_none() {
                            self.graphics = Some(crate::gpu::Graphics::open(self.backend)?)
                        }
                        let scale = matrix
                            .matrix2
                            .x_axis
                            .length()
                            .max(matrix.matrix2.y_axis.length());
                        let size = Vec2::new(p.shape.width as f32, p.shape.height as f32);
                        let world = self
                            .world
                            .prepare(&p.scene3d, frame, size, scale)
                            .map_err(|e| format!("3D scene: {e}"))?;
                        self.graphics.as_mut().unwrap().world(world)?
                    }
                    _ => {
                        let track = if p.source.string() == shader("dashed_outline") {
                            self.outlines(p, &p.uniforms, frame)?
                        } else {
                            None
                        };
                        let children = track.as_ref().map_or(&p.children, |o| &o.children);
                        let input = self.compose(children, w, h, Affine2::IDENTITY, frame)?;
                        if p.kind.as_ref() == "Composite" {
                            input
                        } else {
                            let mut result = self.shader(
                                &input,
                                p.source.string(),
                                &p.uniforms,
                                &p.shader_toy_channels.json(),
                                frame,
                            )?;
                            if let Some(open) = track {
                                result.composite(&open.tracks, 0)
                            }
                            result
                        }
                    }
                };
                let scale = Vec2::new(
                    p.shape.width as f32 / src.w as f32,
                    p.shape.height as f32 / src.h as f32,
                );
                canvas.blit(&src, matrix * Affine2::from_scale(scale), p.opacity)
            }
            _ => {
                let prepared = self.art(p)?;
                match &prepared.art {
                    Art::Shape(path) => shapes::draw(canvas, p, matrix, path),
                    Art::Text(ink) => text::draw::draw(canvas, p, matrix, ink),
                }
            }
        }
        Ok(())
    }
    fn art(&mut self, p: &Layer) -> Result<&mut Prepared> {
        if !self.geometry.get(&p.identity).is_some_and(|v| {
            v.paint.as_ptr() == Arc::as_ptr(&p.paint)
                && p.kind.as_ref() != "Boolean"
                && v.selection_opacity
                    .is_none_or(|opacity| opacity == p.opacity)
        }) {
            let art = match p.kind.as_ref() {
                "Text" | "TextPath" | "RichText" => Art::Text(text::draw::prepare(p)?),
                _ => Art::Shape(shapes::shape(p)),
            };
            self.geometry.insert(
                p.identity,
                Prepared {
                    paint: Arc::downgrade(&p.paint),
                    selection_opacity: (matches!(art, Art::Text(_))
                        && shapes::vector(&p.animate_background_color)[3] != 0)
                        .then_some(p.opacity),
                    art,
                    touched: self.tick,
                    tile: None,
                },
            );
        }
        let prepared = self.geometry.get_mut(&p.identity).unwrap();
        prepared.touched = self.tick;
        Ok(prepared)
    }
    fn video(&mut self, p: &Layer, frame: Frame<'_>) -> Result<Raster> {
        let t = if p.source_time >= 0. {
            p.source_time
        } else {
            frame.seconds()
        };
        let (image, hit) =
            self.videos
                .load(&frame.path(p.source.string())?, t, self.hardware_video)?;
        if self.hardware_video && !hit {
            self.counters["videoReadbacks"] =
                (self.counters["videoReadbacks"].as_u64().unwrap_or_default() + 1).into();
        }
        let key = match (hit, self.hardware_video) {
            (true, true) => "gpuVideoFrameCacheHits",
            (true, false) => "cpuVideoFrameCacheHits",
            (false, true) => "gpuDecodedVideoFrames",
            (false, false) => "cpuDecodedVideoFrames",
        };
        self.counters[key] = (self.counters[key].as_u64().unwrap_or_default() + 1).into();
        Ok(image)
    }
    fn image(&mut self, p: &Layer, frame: Frame<'_>, w: u32, h: u32) -> Result<Raster> {
        let path = frame.path(p.source.string())?;
        let format = p.animated_format.string();
        if !format.is_empty() {
            let image = cached(&mut self.animations, &path, self.tick, || {
                Animated::open(&path, format)
            })?;
            let t = if p.source_time >= 0. {
                p.source_time
            } else {
                frame.seconds()
            };
            return Ok(Raster::from_rgba(&image.render(t, w, h)?));
        }
        let image = cached(&mut self.images, &path, self.tick, || {
            Ok(Raster::from_rgba(&assets::load_image(&path, None)?))
        })?;
        Ok(image.clone())
    }
}

impl Renderer {
    pub(crate) fn initialize_device(&mut self) -> Result<()> {
        if self.backend != Backend::Software && self.graphics.is_none() {
            self.graphics = Some(gpu::Graphics::open(self.backend)?);
        }
        Ok(())
    }

    pub fn submit(&mut self, batch: &gpu::Batch) -> Result<Raster> {
        self.initialize_device()?;
        let start = std::time::Instant::now();
        let graphics = self.graphics.as_mut().ok_or("No graphics device")?;
        let image = graphics.submit(batch)?;
        graphics.video_stats(&mut self.counters);
        self.counters["gpuPrograms"] = graphics.program_count().into();
        self.readbacks += 1;
        self.counters["gpuMs"] = (start.elapsed().as_secs_f64() * 1000.).into();
        self.counters["textureReadbacks"] = self.readbacks.into();
        Ok(image)
    }
}
