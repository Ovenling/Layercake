//! Per-worker Lua evaluation, shutter sampling and render statistics.
use super::{Fps, Request, pixel_size, schedule::Still};
use crate::{
    lua::Session,
    paint::{Backend, Raster, Renderer, pack, unpack},
    scene::{self, Layers, Scene},
};
use serde_json::{Value as Json, json};
use std::{path::Path, sync::LazyLock, time::Instant};

type Result<T> = std::result::Result<T, String>;
impl Fps {
    pub(crate) fn value(self) -> f64 {
        self.num as f64 / self.den as f64
    }
}
fn ms(start: Instant) -> f64 {
    start.elapsed().as_secs_f64() * 1000.
}

#[derive(Clone)]
pub(super) struct Plan {
    pub request: Request,
    pub props: Json,
    pub w: u32,
    pub h: u32,
    pub last: i64,
    pub duration: i64,
    pub stills: Vec<Still>,
    pub workers: usize,
    pub samples: u32,
    pub global: bool,
    pub depth: usize,
    pub direct: bool,
    pub queued: bool,
}
impl Plan {
    pub fn new(request: Request, props: Json) -> Result<(Self, Timeline)> {
        let (w, h) = pixel_size(request.width, request.height, request.scale)?;
        Raster::validate(w, h)?;
        let start = request.first;
        let mut plan = Self {
            request,
            props,
            w,
            h,
            last: start,
            duration: 300,
            stills: vec![],
            workers: 1,
            samples: 1,
            global: false,
            depth: 1,
            direct: false,
            queued: false,
        };
        let timeline = Timeline::load(&plan, start)?;
        let scene = &timeline.scene;
        let r = &plan.request;
        plan.duration = r.duration.map(i64::from).unwrap_or(if scene.duration > 0 {
            scene.duration
        } else {
            300
        });
        plan.last = r.last.unwrap_or(plan.duration - 1);
        if plan.last < r.first {
            return Err("Preflight failed: invalid frame range.".into());
        }
        plan.global = !r.selected && r.samples.unwrap_or(1) > 1;
        if r.shutter > 0. && (plan.global || scene.local_blur || r.lua.is_none()) {
            plan.samples = r.samples.unwrap_or(if scene.local_blur { 8 } else { 1 });
        }
        for (i, range) in scene
            .still_ranges
            .as_array()
            .into_iter()
            .flatten()
            .enumerate()
        {
            if !range.is_object() {
                return Err(format!("StillRange metadata entry {i} must be an object."));
            }
            let first = range["from"].as_i64().unwrap_or(-1);
            let last = range["to"].as_i64().unwrap_or(-1);
            if first < 0 || last < first || last > i32::MAX as i64 {
                return Err(format!(
                    "StillRange metadata entry {i} requires integer frames with 0 <= from <= to."
                ));
            }
            plan.stills.push(Still { first, last })
        }
        if plan.samples > 1 {
            plan.stills.clear()
        }
        super::schedule::validate(&plan.stills)?;
        plan.stills.sort_by_key(|s| s.first);
        let count = (plan.last - r.first + 1) as usize;
        let auto = if r.backend == "vulkan"
            && matches!(r.output, super::Output::Video(_))
            && r.directory.is_none()
            && r.codec == super::Codec::H264
            && r.encoder == "auto"
        {
            1
        } else {
            std::thread::available_parallelism().map_or(1, |n| n.get().min(4))
        };
        plan.workers = (r.workers.map_or(auto, |n| n as usize)).min(count).max(1);
        // A worker owns the decoder state and history of every layer. Keep
        // history effects on one timeline, including across a declared hold.
        if timeline.has_history() {
            plan.workers = 1
        }
        let max_buffers = (256 << 20) / (w as usize * h as usize * 4) / plan.workers;
        plan.depth = if r.readback == 0 {
            2
        } else {
            r.readback as usize
        }
        .min(max_buffers.max(1));
        // Only ordinary device-to-host exports can use the ring. A direct
        // encode selects the encoder's pool instead. Keep Vulkan Video input
        // in one decoder cache, and CPU motion accumulation on its worker.
        plan.queued = plan.depth > 1
            && r.backend != "software"
            && r.decoder == "none"
            && !matches!(r.output, super::Output::Still(_) | super::Output::Audio(_))
            && std::env::var_os("LAYERCAKE_DISABLE_GPU_PRIMITIVES").is_none()
            && (plan.samples == 1
                || (!r.transparent
                    && std::env::var_os("LAYERCAKE_DISABLE_GPU_TEMPORAL_READBACK").is_none()));
        Ok((plan, timeline))
    }
}

pub(super) struct Timeline {
    pub lua: Option<Session>,
    scene: Scene,
    renderer: Renderer,
    initial: Option<Layers>,
    profile: Json,
}
impl Timeline {
    pub fn load(plan: &Plan, first: i64) -> Result<Self> {
        let r = &plan.request;
        let lua = r
            .lua
            .as_ref()
            .map(|path| {
                Session::load(
                    Path::new(path),
                    plan.props.clone(),
                    r.width as i32,
                    r.height as i32,
                    r.fps.value(),
                )
            })
            .transpose()?;
        let mut renderer = Renderer::new(Backend::parse(&r.backend)?);
        renderer.transparent = r.transparent;
        renderer.hardware_video = r.decoder == "vulkan";
        let mut t = Self {
            lua,
            renderer,
            scene: Scene::default(),
            initial: None,
            profile: json!({}),
        };
        t.initial = Some(t.at(plan, first as f64)?);
        Ok(t)
    }
    fn has_history(&self) -> bool {
        fn check(layers: &Layers) -> bool {
            layers
                .iter()
                .any(|p| p.effects.iter().any(crate::paint::temporal) || check(&p.children))
        }
        self.initial.as_ref().is_some_and(check)
    }
    fn at(&mut self, plan: &Plan, n: f64) -> Result<Layers> {
        let start = Instant::now();
        let r = &plan.request;
        if let Some(lua) = &mut self.lua {
            self.scene.update(lua, n)?;
        } else {
            self.scene = Scene::example(r.width, r.height, n, r.fps.value())?
        }
        let bridge = ms(start)
            - self.scene.metrics["evaluationMs"]
                .as_f64()
                .unwrap_or_default();
        let resolve = Instant::now();
        let (layers, stats) = self.scene.prepare()?;
        if r.profile {
            let (nodes, copies) = self.scene.stats();
            let mut report = stats.json();
            let out = report.as_object_mut().unwrap();
            if let Some(lua) = self.scene.metrics.as_object() {
                out.extend(lua.clone())
            }
            out.extend(json!({
                "frame":n,"backend":r.backend,"bridgeMs":bridge.max(0.),"styleResolveMs":ms(resolve),
                "nativeNodes":nodes,"nativeNodeCopies":copies,"assemblyNodesVisited":stats.visited,
                "assemblySubtreesReused":stats.reused,"preparedRecordsBuilt":stats.built,
                "preparedRecordsReused":stats.shared,"textLayoutDecodes":stats.layouts,
                "preparedPaintUpdates":stats.paints,"preparedContextUpdates":stats.contexts,
                "localTransformDecodes":stats.transforms,
                "commands":self.scene.metrics["commandCount"],"prepareWallMs":ms(start)
            }).as_object().unwrap().clone());
            self.profile = report;
        }
        Ok(layers)
    }
    fn paint(&mut self, plan: &Plan, layers: &Layers) -> Result<Raster> {
        let r = &plan.request;
        self.renderer.render(
            &self.scene,
            layers,
            plan.w,
            plan.h,
            r.scale as f64,
            r.fps.value(),
        )
    }
    pub fn render(&mut self, plan: &Plan, n: i64) -> Result<Rendered> {
        let start = Instant::now();
        let center = if let Some(first) = self.initial.take() {
            self.renderer.videos.resize(plan.workers);
            first
        } else {
            self.at(plan, n as f64)?
        };
        let paint = Instant::now();
        let r = &plan.request;
        let gpu_temporal = plan.samples > 1
            && r.backend != "software"
            && !r.transparent
            && (plan.direct
                || std::env::var_os("LAYERCAKE_DISABLE_GPU_TEMPORAL_READBACK").is_none());
        let mut batch = crate::gpu::Batch::default();
        let mut samples = vec![];
        let mut sum = Accumulator::default();
        let profile = self.profile.clone();
        let scoped = self.scene.scoped;
        let mut cpu = None;
        for i in 0..plan.samples {
            let list;
            let layers = if plan.samples <= 1 {
                &center
            } else {
                let position = (n as f64
                    + ((i as f64 + 0.5) / plan.samples as f64 - 0.5) * r.shutter / 360.)
                    .clamp(0., (plan.duration - 1).max(0) as f64);
                let sample = self.at(plan, position)?;
                list = if scoped {
                    scene::temporal::resolve(&center, &sample, plan.global)
                } else {
                    sample
                };
                &list
            };
            if plan.direct || plan.queued || gpu_temporal {
                samples.push(self.renderer.plan(
                    &mut batch,
                    &self.scene,
                    layers,
                    (plan.w, plan.h),
                    r.scale as f64,
                    r.fps.value(),
                )?);
            } else {
                let pixels = self.paint(plan, layers)?;
                if plan.samples > 1 {
                    sum.add(&pixels)
                } else {
                    cpu = Some(pixels)
                }
            }
        }
        self.profile = profile;
        if gpu_temporal {
            self.renderer.programs.accumulate(&mut batch, samples)?
        }
        let image = if plan.direct || plan.queued {
            Picture::Device(batch)
        } else if gpu_temporal {
            Picture::Pixels(self.renderer.submit(&batch)?)
        } else if let Some(image) = cpu {
            Picture::Pixels(image)
        } else {
            Picture::Pixels(sum.finish(plan.w, plan.h, plan.samples))
        };
        let profile = if plan.request.profile {
            let mut report = std::mem::take(&mut self.profile);
            if let Some(counters) = self.renderer.counters.as_object() {
                report.as_object_mut().unwrap().extend(counters.clone())
            }
            report["frame"] = n.into();
            report["compositeMs"] = ms(paint).into();
            report["renderTotalMs"] = ms(start).into();
            report["readbackDepth"] = if plan.direct {
                0.into()
            } else {
                plan.depth.into()
            };
            report["gpuAccumulatedSamples"] = if gpu_temporal {
                plan.samples.into()
            } else {
                0.into()
            };
            report["textureReadbacks"] = self.renderer.readbacks.into();
            report["temporalSamples"] = plan.samples.into();
            Some(report)
        } else {
            None
        };
        Ok(Rendered {
            frame: n,
            image,
            profile,
        })
    }
}
pub(super) enum Picture {
    Pixels(Raster),
    Device(crate::gpu::Batch),
}
pub(super) struct Rendered {
    pub frame: i64,
    pub image: Picture,
    pub profile: Option<Json>,
}

/// Accumulate linear light, weighting by coverage before resolving alpha.
#[derive(Default)]
struct Accumulator(Vec<[f32; 4]>);
impl Accumulator {
    fn add(&mut self, image: &Raster) {
        static LINEAR: LazyLock<[f32; 256]> = LazyLock::new(|| {
            std::array::from_fn(|i| {
                let v = i as f64 / 255.;
                (if v <= 0.04045 {
                    v / 12.92
                } else {
                    ((v + 0.055) / 1.055).powf(2.4)
                }) as f32
            })
        });
        if self.0.is_empty() {
            self.0.resize(image.pixels().len(), [0.; 4])
        }
        for (sum, &p) in self.0.iter_mut().zip(image.pixels()) {
            let [r, g, b, a] = unpack(p);
            let alpha = a as f32 / 255.;
            for (k, c) in [r, g, b].into_iter().enumerate() {
                sum[k] += LINEAR[c as usize] * alpha
            }
            sum[3] += alpha
        }
    }
    fn finish(self, w: u32, h: u32, samples: u32) -> Raster {
        let pixels = self
            .0
            .into_iter()
            .map(|[r, g, b, a]| {
                if a <= 0. {
                    return 0;
                }
                let srgb = |c: f32| {
                    let v = (c / a) as f64;
                    ((if v <= 0.0031308 {
                        12.92 * v
                    } else {
                        1.055 * v.powf(1. / 2.4) - 0.055
                    }) * 255.)
                        .round() as u8
                };
                pack([
                    srgb(r),
                    srgb(g),
                    srgb(b),
                    (a * 255. / samples as f32).round() as u8,
                ])
            })
            .collect();
        Raster::from_pixels(w, h, pixels)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn shutter_combines_light_and_coverage() {
        let mut sum = Accumulator::default();
        sum.add(&Raster::from_pixels(2, 1, vec![0xff000000, 0]));
        sum.add(&Raster::from_pixels(2, 1, vec![0xffffffff, 0xffff0000]));
        assert_eq!(sum.finish(2, 1, 2).pixels(), &[0xffbcbcbc, 0x80800000])
    }
}
