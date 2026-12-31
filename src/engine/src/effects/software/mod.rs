//! Apply authored effects to premultiplied surfaces and maintain per-layer history.
mod color;
mod pixels;

use super::{Image, Options, Target, extended};
use crate::paint::Raster;
use crate::{
    geometry::{Point, pt},
    scene::value::Value,
};
use color::Adjustment;
use pixels::{Clip, Kernel};
use serde_json::Value as Json;
use std::collections::VecDeque;

const HISTORY: i32 = 32;

#[derive(Default)]
struct Clock {
    frame: i64,
    token: i64,
    held: bool,
}

impl Clock {
    fn hold(&mut self, token: i64, source: bool) -> Op {
        if self.held && self.token == token {
            return Op::Reuse;
        }
        self.token = token;
        self.held = true;
        if source { Op::HoldSource } else { Op::Hold }
    }
}

fn history(clock: &mut Clock, frame: i64, changed: bool, resized: bool) -> bool {
    let next = clock.frame.saturating_add(1);
    clock.frame = if frame < 0 { next } else { frame };
    let reset = (next != 0 && clock.frame != next) || resized;
    if reset || changed {
        clock.held = false;
    }
    reset
}

struct Extent {
    width: i32,
    height: i32,
}

// Native smooth resampling is shared with raster shadows and mask feathers.
fn blur_extent(width: i32, height: i32, radius: f64) -> Extent {
    let scale = (1. / (1. + radius.max(0.) * 0.18)).clamp(0.02, 1.);
    let side = |x: i32| ((x as f64 * scale).round() as i32).max(1);
    Extent {
        width: side(width),
        height: side(height),
    }
}

#[derive(Clone, Copy, Default, PartialEq, Eq, Debug)]
enum Op {
    #[default]
    Skip,
    Blur,
    Glow,
    Raw,
    Straight,
    Preserve,
    Blocks,
    Motion,
    FrameBlend,
    ClipPolygon,
    ClipEllipse,
    Echo,
    Columns,
    Hold,
    HoldSource,
    Reuse,
    Delay,
}

#[derive(Default)]
struct Step<'a> {
    op: Op,
    delay: i32,
    x: f64,
    y: f64,
    amount: f64,
    radius: f64,
    points: &'a [Point],
    columns: &'a [i32],
    kernel: Option<&'a Kernel>,
}

struct Layer<'a> {
    clock: &'a mut Clock,
    width: i32,
    height: i32,
    history: i32,
}

impl Layer<'_> {
    fn plan(&mut self, kind: &str, o: Options, mut apply: impl FnMut(Step<'_>)) {
        use Op::*;
        let simple = |op| Step {
            op,
            ..Default::default()
        };
        let mut effect = |op, kernel: &Kernel| {
            apply(Step {
                kernel: Some(kernel),
                ..simple(op)
            });
        };
        let x = o.number("x", 0.);
        let y = o.number("y", 0.);
        let w = self.width as f64;
        let h = self.height as f64;
        match kind {
            "color" | "color-adjust" => effect(Straight, &Kernel::Adjust(Adjustment::new(o))),
            "motion-blur" | "motionblur" => {
                let samples = o.int("samples", 8);
                if samples > 1 && (x.abs() > 1e-12 || y.abs() > 1e-12) {
                    effect(Motion, &Kernel::Motion { x, y, samples });
                }
            }
            "grain" => {
                let strength = o.unit("amount", 0.) * 255.;
                if strength > 0. {
                    effect(
                        Straight,
                        &Kernel::Grain {
                            strength,
                            seed: o.int("seed", 0) as u32,
                        },
                    );
                }
            }
            "displacement" => {
                if x.abs() > 1e-12 || y.abs() > 1e-12 {
                    effect(
                        Raw,
                        &Kernel::Displace {
                            x,
                            y,
                            frequency: o.number("frequency", 0.025),
                            phase: o.number("phase", 0.),
                        },
                    );
                }
            }
            "pixelate" => {
                let size = o
                    .number("pixelSize", o.number("pixel-size", 8.))
                    .round()
                    .clamp(1., 4096.) as i32;
                effect(Blocks, &Kernel::Pixelate(size));
            }
            "clip-gradient" | "clip-diagonal" | "clip-blinds" | "clip-iris" | "clip-radial" => {
                effect(Preserve, &Kernel::Clip(Clip::parse(kind, o, w, h)));
            }
            "frame-blend" if self.history > 0 => {
                let weight = (255. * o.unit("amount", 0.5)).round() as u32;
                effect(FrameBlend, &Kernel::FrameBlend(weight));
            }
            _ => self.draw(kind, o, apply),
        }
    }

    fn draw(&mut self, kind: &str, o: Options, mut apply: impl FnMut(Step<'_>)) {
        use Op::*;
        let simple = |op| Step {
            op,
            ..Default::default()
        };
        let w = self.width as f64;
        let h = self.height as f64;
        let history = self.history;
        match kind {
            "clip-rectangle" | "clip-circle" | "clip-shape" => {
                let mut step = simple(ClipPolygon);
                step.radius = o.number("feather", 0.);
                let points = match kind {
                    "clip-circle" => {
                        step.op = ClipEllipse;
                        let r = o.number("radius", 0.5) * w.min(h);
                        vec![
                            pt(o.number("center-x", 0.5) * w, o.number("center-y", 0.5) * h),
                            pt(r, r),
                        ]
                    }
                    "clip-rectangle" => {
                        let (l, t) = (o.number("left", 0.), o.number("top", 0.));
                        let (r, b) = (
                            l + (o.number("right", 0.) - l),
                            t + (o.number("bottom", 0.) - t),
                        );
                        vec![
                            pt(l * w, t * h),
                            pt(r * w, t * h),
                            pt(r * w, b * h),
                            pt(l * w, b * h),
                        ]
                    }
                    _ => o
                        .array("path")
                        .iter()
                        .map(|point| {
                            let pair = point.array().unwrap_or_default();
                            let coord =
                                |i: usize| pair.get(i).and_then(Value::number).unwrap_or(0.);
                            pt(coord(0) * w, coord(1) * h)
                        })
                        .collect(),
                };
                step.points = &points;
                step.kernel = Some(&Kernel::PathMask);
                apply(step);
            }
            "blur" => apply(Step {
                radius: o.number("radius", 0.),
                ..simple(Blur)
            }),
            "glow" => {
                let tint = Kernel::Tint(o.named("color", "#ffffff"));
                apply(Step {
                    radius: o.number("radius", 12.),
                    amount: o.unit("strength", 1.),
                    kernel: Some(&tint),
                    ..simple(Glow)
                });
            }
            "echo" | "trail" if history > 0 => {
                let mut amount = o.unit("amount", 0.5);
                if kind == "trail" {
                    amount *= o.unit("decay", 0.8);
                }
                apply(Step {
                    x: o.number("offset-x", 0.),
                    y: o.number("offset-y", 0.),
                    amount,
                    ..simple(Echo)
                });
            }
            "slit-scan" if history > 0 => {
                let amount = o.unit("amount", 1.);
                let phase = o.number("phase", 0.5);
                let delays: Vec<_> = (0..self.width)
                    .map(|x| {
                        let t = x as f64 / (self.width - 1).max(1) as f64;
                        (((t - phase).abs() * amount * history as f64) as i32).clamp(0, history)
                    })
                    .collect();
                apply(Step {
                    columns: &delays,
                    ..simple(Columns)
                });
            }
            "time-displace" if history > 0 => {
                let delay = o.int("delay", 2).clamp(0, history);
                if delay > 0 {
                    apply(Step {
                        delay,
                        amount: o.unit("amount", 1.),
                        ..simple(Delay)
                    });
                }
            }
            "stutter" => {
                let interval = o.int("interval", 3).max(1) as i64;
                let phase = o.int("phase", 0) as i64;
                let token = self.clock.frame.saturating_add(phase) / interval;
                apply(simple(self.clock.hold(token, false)));
            }
            // Freeze captures the unmodified source, even after other effects.
            "freeze" => apply(simple(self.clock.hold(0, true))),
            // Remaining shader-only effects have no software stage.
            _ => {}
        }
    }
}

impl Raster {
    pub fn blurred(&self, radius: f64) -> Self {
        if radius <= 0. {
            return self.clone();
        }
        let extent = blur_extent(self.w as i32, self.h as i32, radius);
        self.resized(extent.width as u32, extent.height as u32)
            .resized(self.w, self.h)
    }
    fn extended(&self, kind: &str, options: Options<'_>) -> Self {
        let radius = extended::focus::box_radius(kind, options.number("radius", 12.));
        let source = self.straight();
        let blurred = if radius > 0 {
            let mut b = self.like();
            extended::focus::box_blur(self.read(), b.write(), radius);
            b.straight()
        } else {
            source.clone()
        };
        let mut out = self.like();
        if !extended::extended_apply(kind, options, source.read(), blurred.read(), out.write()) {
            return self.clone();
        }
        out.premultiply();
        out
    }
    fn coverage(&self, step: &Step<'_>) -> Self {
        let mut output = self.like();
        let coords = step.points;
        let mut shape = crate::geometry::Path::default();
        if step.op == Op::ClipEllipse && coords.len() >= 2 {
            let (c, r) = (coords[0], coords[1]);
            shape.ellipse(crate::geometry::Rect {
                x: c.x - r.x,
                y: c.y - r.y,
                width: 2. * r.x,
                height: 2. * r.y,
            });
        } else if coords.len() >= 3 {
            shape.polyline(coords, true)
        }
        if let Some(path) = shape.to_skia() {
            let mut paint = tiny_skia::Paint::default();
            paint.set_color_rgba8(255, 255, 255, 255);
            paint.anti_alias = false;
            output.surface().fill_path(
                &path,
                &paint,
                tiny_skia::FillRule::EvenOdd,
                tiny_skia::Transform::identity(),
                None,
            );
        }
        output.blurred(step.radius)
    }
}

#[derive(Default)]
pub(crate) struct History {
    clock: Clock,
    frames: VecDeque<Raster>,
    held: Option<Raster>,
    signature: String,
}
impl History {
    pub fn begin(&mut self, source: &Raster, effects: &[Json], frame: i64) {
        let signature = effects
            .iter()
            .filter_map(|v| v["type"].as_str())
            .collect::<Vec<_>>()
            .join(";");
        let resized = self
            .frames
            .front()
            .or(self.held.as_ref())
            .is_some_and(|v| v.w != source.w || v.h != source.h);
        if history(&mut self.clock, frame, signature != self.signature, resized) {
            self.frames.clear()
        }
        if !self.clock.held {
            self.held = None
        }
        self.signature = signature;
    }
    pub fn finish(&mut self, source: Raster) {
        self.frames.push_front(source);
        let cap = (128 * 1024 * 1024 / self.frames[0].bytes().len()).clamp(1, HISTORY as usize);
        self.frames.truncate(cap);
    }
    pub fn apply(&mut self, image: &mut Raster, original: &Raster, effect: &Json) {
        let Some(raw) = effect["type"].as_str() else {
            return;
        };
        let kind = super::normalize(raw);
        let v = Value::from_json(effect);
        let Some(fields) = v.object() else { return };
        let options = Options(fields);
        if kind == "scene-transition" {
            if let Some(t) = super::transition::Transition::parse(options) {
                if t.progress <= 0. || t.progress >= 1. {
                    if t.invert != (t.progress >= 1.) {
                        *image = image.like()
                    }
                } else {
                    let mut out = image.like();
                    if super::transition::transition(image.read(), out.write(), &t) {
                        *image = out
                    }
                }
            }
            return;
        }
        if extended::registered(&kind) {
            *image = image.extended(&kind, options);
            return;
        }
        let mut layer = Layer {
            clock: &mut self.clock,
            width: image.w as i32,
            height: image.h as i32,
            history: self.frames.len() as i32,
        };
        layer.plan(&kind, options, |step| {
            use Op::*;
            if let Some(kernel) = step.kernel {
                let straight = step.op == Straight;
                let src = if straight {
                    image.straight()
                } else {
                    image.clone()
                };
                let aux = match step.op {
                    ClipPolygon | ClipEllipse => image.coverage(&step),
                    FrameBlend => self.frames[0].clone(),
                    _ => src.clone(),
                };
                let mut out = image.like();
                if !kernel.run(src.read(), aux.read(), &mut out.write(), !straight) {
                    return;
                }
                if matches!(step.op, Straight | Glow) {
                    out.premultiply()
                }
                if step.op == Glow {
                    out = out.blurred(step.radius).faded(step.amount);
                    out.composite(image, 0);
                }
                *image = out;
                return;
            }
            match step.op {
                Blur => *image = image.blurred(step.radius),
                HoldSource => {
                    self.held = Some(original.clone());
                    *image = original.clone()
                }
                Hold => self.held = Some(image.clone()),
                Reuse => {
                    if let Some(v) = &self.held {
                        *image = v.clone()
                    }
                }
                Delay | Echo => {
                    let past = &self.frames[if step.op == Echo {
                        0
                    } else {
                        step.delay as usize - 1
                    }];
                    if step.op == Delay && step.amount == 1. {
                        *image = past.clone()
                    } else {
                        image.blit(
                            past,
                            glam::Affine2::from_translation(glam::Vec2::new(
                                step.x as f32,
                                step.y as f32,
                            )),
                            step.amount,
                        )
                    }
                }
                Columns => {
                    let w = image.w as usize;
                    for (y, row) in image.pixels_mut().chunks_exact_mut(w).enumerate() {
                        for (x, (&delay, p)) in step.columns.iter().zip(row).enumerate() {
                            if delay > 0 {
                                *p = self.frames[delay as usize - 1].pixels()[y * w + x]
                            }
                        }
                    }
                }
                _ => {}
            }
        });
    }
}
