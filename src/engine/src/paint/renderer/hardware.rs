//! Lower a scene to ordered GPU targets. Ordinary draws share a render
//! pass. A shader, non-normal blend or referenced matte ends a pass only
//! when another draw needs the pixels from it.
use super::*;
use gpu::{Batch, Brush, Canvas, Fragment, Image};

#[derive(Clone)]
pub(super) struct Tile {
    pixels: Raster,
    offset: Vec2,
    scale: f32,
}
struct Draw {
    brush: Brush,
    input: Option<Image>,
    vector: Option<geometry::Coverage>,
}
impl Draw {
    fn image(image: Image, m: Affine2, size: Vec2, opacity: f64) -> Self {
        Self {
            brush: Brush::texture(m, size, opacity),
            input: Some(image),
            vector: None,
        }
    }
    fn flat(image: Image) -> Self {
        let (w, h) = image.size();
        Self::image(image, Affine2::IDENTITY, Vec2::new(w as f32, h as f32), 1.)
    }
    fn paint(self, canvas: &mut Canvas, renderer: &mut Renderer) -> Result<()> {
        if let Some(vector) = self.vector {
            canvas.vector(&mut renderer.programs, self.brush, vector)
        } else {
            canvas.push(&mut renderer.programs, self.brush, self.input)
        }
    }
    fn isolate(
        self,
        batch: &mut Batch,
        width: u32,
        height: u32,
        renderer: &mut Renderer,
    ) -> Result<Image> {
        let mut canvas = Canvas::new(width, height, false);
        self.paint(&mut canvas, renderer)?;
        canvas.finish(&mut renderer.programs, batch)
    }
}
fn scale(m: Affine2) -> f32 {
    m.matrix2.x_axis.length().max(m.matrix2.y_axis.length())
}
impl Prepared {
    fn paint(&self, pixels: &mut Raster, layer: &Layer, transform: Affine2) {
        match &self.art {
            Art::Shape(path) => shapes::draw(pixels, layer, transform, path),
            Art::Text(ink) => text::draw::draw(pixels, layer, transform, ink),
        }
    }

    fn rasterize(&mut self, layer: &Layer, quality: f32) -> Option<Tile> {
        if let Some(tile) = &self.tile
            && tile.scale == quality
        {
            return Some(tile.clone());
        }
        let mut lo = Vec2::splat(f32::INFINITY);
        let mut hi = Vec2::splat(f32::NEG_INFINITY);
        let mut extend = |rect: geometry::Rect, m: Affine2| {
            let center = Vec2::new(rect.x as f32, rect.y as f32);
            let half = Vec2::new(rect.width as f32, rect.height as f32) * 0.5;
            let mid = m.transform_point2(center + half);
            let ext = m.matrix2.x_axis.abs() * half.x + m.matrix2.y_axis.abs() * half.y;
            lo = lo.min(mid - ext);
            hi = hi.max(mid + ext)
        };
        match &self.art {
            Art::Shape(path) => extend(path.bounds(), Affine2::IDENTITY),
            Art::Text(ink) => {
                for item in ink {
                    for bounds in item.bounds() {
                        extend(bounds, item.transform)
                    }
                }
            }
        }
        if !lo.is_finite() || !hi.is_finite() {
            lo = Vec2::ZERO;
            hi = Vec2::ZERO
        }
        let mut margin = Vec2::splat(2. / quality + layer.stroke_width.max(0.) as f32 * 2.);
        if shapes::vector(&layer.shadow_color)[3] != 0 {
            margin += Vec2::splat(layer.shadow_blur.max(0.) as f32)
                + Vec2::new(layer.shadow_offset_x as f32, layer.shadow_offset_y as f32).abs();
        }
        let start = ((lo - margin) * quality).floor();
        let end = ((hi + margin) * quality).ceil();
        let [w, h] = (end - start).to_array().map(|v| (v as u32).max(1));
        // A very long line of text or a path crossing the viewport can
        // have enormous local bounds. Paint only the visible target then.
        if w > 8192 || h > 8192 || u64::from(w) * u64::from(h) > 16 << 20 {
            return None;
        }
        let mut pixels = Raster::new(w, h);
        let transform =
            Affine2::from_translation(-start) * Affine2::from_scale(Vec2::splat(quality));
        let mut paint = layer.clone();
        paint.opacity = 1.;
        self.paint(&mut pixels, &paint, transform);
        let tile = Tile {
            pixels,
            offset: start / quality,
            scale: quality,
        };
        self.tile = Some(tile.clone());
        Some(tile)
    }
}
#[derive(Clone, Copy)]
struct Target<'a> {
    w: u32,
    h: u32,
    base: Affine2,
    frame: Frame<'a>,
}
impl Target<'_> {
    fn canvas(self, opaque: bool) -> Canvas {
        Canvas::new(self.w, self.h, opaque)
    }
}
impl Renderer {
    fn count(&mut self, key: &str, delta: usize) {
        self.counters[key] = (self.counters[key].as_u64().unwrap_or_default() + delta as u64).into()
    }
    pub fn plan(
        &mut self,
        batch: &mut Batch,
        scene: &Scene,
        layers: &Layers,
        (w, h): (u32, u32),
        percent: f64,
        fps: f64,
    ) -> Result<Image> {
        Raster::validate(w, h)?;
        self.begin_frame();
        let frame = Frame::new(scene, (w, h), percent, fps);
        let target = Target {
            w,
            h,
            base: Affine2::from_scale(Vec2::splat((percent / 100.) as f32)),
            frame,
        };
        self.counters["gpuCompositionSources"] = layers.len().into();
        let output = self.hardware(batch, layers, target, !self.transparent)?;
        self.end_frame();
        Ok(output)
    }
    fn hardware(
        &mut self,
        batch: &mut Batch,
        layers: &Layers,
        target: Target<'_>,
        opaque: bool,
    ) -> Result<Image> {
        let passes = capture::passes(layers);
        let Target { w, h, .. } = target;
        let plain = passes
            .iter()
            .all(|p| p.blend == 0 && p.matte.is_none() && !p.hidden);
        let mut canvas = target.canvas(opaque && plain);
        if plain {
            for pass in passes {
                let p = &layers[pass.source];
                if p.opacity <= 0. && p.effects.is_empty() {
                    continue;
                }
                self.item(batch, p, target)?.paint(&mut canvas, self)?;
            }
            return canvas.finish(&mut self.programs, batch);
        }
        let mut named = HashMap::<usize, Image>::new();
        let mut bottom = None;
        for pass in passes {
            if pass.hidden {
                continue;
            }
            let p = &layers[pass.source];
            if pass.blend == 0 && pass.matte.is_none() {
                if let Some(previous) = bottom.take() {
                    canvas.place(&mut self.programs, previous)?
                }
                if let Some(source) = named.get(&pass.source) {
                    canvas.place(&mut self.programs, source.clone())?
                } else {
                    self.item(batch, p, target)?.paint(&mut canvas, self)?
                }
                continue;
            }
            let back = if let Some(image) = bottom.take() {
                image
            } else {
                let active = std::mem::replace(&mut canvas, target.canvas(false));
                self.count("gpuCompositionCaptures", 1);
                active.finish(&mut self.programs, batch)?
            };
            let mut isolate = |i: usize| -> Result<Image> {
                if let Some(image) = named.get(&i) {
                    return Ok(image.clone());
                }
                let draw = self.item(batch, &layers[i], target)?;
                let image = draw.isolate(batch, w, h, self)?;
                self.count("gpuCompositionCaptures", 1);
                named.insert(i, image.clone());
                Ok(image)
            };
            let top = isolate(pass.source)?;
            let matte = pass.matte.map(isolate).transpose()?;
            let pair = p
                .effects
                .iter()
                .find(|e| kind(e) == "scene-transition-pair");
            let params =
                effects::blend_params(pass.blend, matte.is_some(), pass.matte_mode, pair, w, h);
            bottom = Some(self.programs.blend(batch, back, top, matte, &params)?);
            self.count("gpuCompositionPasses", 1);
        }
        let result = if let Some(image) = bottom {
            image
        } else {
            canvas.finish(&mut self.programs, batch)?
        };
        if !opaque {
            return Ok(result);
        }
        let mut flat = target.canvas(true);
        flat.place(&mut self.programs, result)?;
        flat.finish(&mut self.programs, batch)
    }

    fn overlay(&mut self, batch: &mut Batch, base: Image, tracks: Raster) -> Result<Image> {
        let mut canvas = Canvas::new(tracks.w, tracks.h, false);
        canvas.place(&mut self.programs, base)?;
        canvas.place(&mut self.programs, Image::Cpu(tracks))?;
        canvas.finish(&mut self.programs, batch)
    }
    fn source(
        &mut self,
        batch: &mut Batch,
        p: &Layer,
        m: Affine2,
        frame: Frame<'_>,
        target: (u32, u32),
    ) -> Result<Draw> {
        let extent = Vec2::new(p.shape.width as f32, p.shape.height as f32);
        let image = match p.kind.as_ref() {
            "Image" => {
                let (w, h) = size(p)?;
                Image::Cpu(self.image(p, frame, w, h)?)
            }
            "Video" if self.hardware_video => {
                let time = if p.source_time >= 0. {
                    p.source_time
                } else {
                    frame.seconds()
                };
                let path = frame.path(p.source.string())?;
                if let Some((request, transform)) = self.videos.request(&path, time)? {
                    // The source has normalized UVs. Apply its display
                    // matrix around the unit square before fitting the layer.
                    let orientation = match transform.as_str() {
                        "transpose=clock" => Affine2::from_cols(Vec2::Y, -Vec2::X, Vec2::X),
                        "transpose=cclock" => Affine2::from_cols(-Vec2::Y, Vec2::X, Vec2::Y),
                        "transpose=clock_flip" => Affine2::from_cols(-Vec2::Y, -Vec2::X, Vec2::ONE),
                        "transpose=cclock_flip" => Affine2::from_cols(Vec2::Y, Vec2::X, Vec2::ZERO),
                        "hflip" => Affine2::from_cols(-Vec2::X, Vec2::Y, Vec2::X),
                        "vflip" => Affine2::from_cols(Vec2::X, -Vec2::Y, Vec2::Y),
                        "hflip,vflip" => Affine2::from_cols(-Vec2::X, -Vec2::Y, Vec2::ONE),
                        _ => Affine2::IDENTITY,
                    };
                    let placement = if transform.is_empty() {
                        m
                    } else {
                        m * Affine2::from_scale(extent)
                            * orientation
                            * Affine2::from_scale(extent.recip())
                    };
                    return Ok(Draw::image(
                        Image::Video(request),
                        placement,
                        extent,
                        p.opacity,
                    ));
                }
                Image::Cpu(self.video(p, frame)?)
            }
            "Video" => Image::Cpu(self.video(p, frame)?),
            "Scene3D" => {
                let data = self
                    .world
                    .prepare(&p.scene3d, frame, extent, scale(m))
                    .map_err(|e| format!("3D scene: {e}"))?;
                self.programs.scene(batch, data)?
            }
            "Shader" | "Composite" => {
                let size = size(p)?;
                let local = Target {
                    w: size.0,
                    h: size.1,
                    base: Affine2::IDENTITY,
                    frame,
                };
                let track = if p.source.string() == shader("dashed_outline") {
                    self.outlines(p, &p.uniforms, frame)?
                } else {
                    None
                };
                let remaining = track.as_ref().map_or(&p.children, |o| &o.children);
                if remaining.is_empty()
                    && let Some(open) = track.as_ref()
                {
                    return Ok(Draw::image(
                        Image::Cpu(open.tracks.clone()),
                        m,
                        extent,
                        p.opacity,
                    ));
                }
                let children = if remaining.is_empty() && p.kind.as_ref() == "Shader" {
                    None
                } else {
                    Some(self.hardware(batch, remaining, local, false)?)
                };
                if p.kind.as_ref() == "Composite" {
                    children.unwrap()
                } else {
                    self.count("gpuEffectCaptures", 1);
                    let output = self.programs.shade(
                        batch,
                        size,
                        children,
                        Fragment {
                            file: p.source.string(),
                            uniforms: &p.uniforms,
                            channels: &p.shader_toy_channels.json(),
                        },
                        frame,
                    )?;
                    if let Some(open) = track {
                        self.overlay(batch, output, open.tracks)?
                    } else {
                        output
                    }
                }
            }
            _ => {
                let rotated_border = p.kind.as_ref() == "Rectangle"
                    && p.stroke_width > 0.
                    && (m.matrix2.x_axis.y != 0. || m.matrix2.y_axis.x != 0.);
                if !rotated_border && let Some(brush) = Brush::shape(m, p) {
                    return Ok(Draw {
                        brush,
                        input: None,
                        vector: None,
                    });
                }
                let data = self.art(p)?;
                if let Art::Shape(path) = &data.art
                    && let Some(rect) = path.as_box()
                    && let Some(brush) = Brush::rectangle(m, p, rect)
                {
                    return Ok(Draw {
                        brush,
                        input: None,
                        vector: None,
                    });
                }
                if let Art::Shape(path) = &data.art
                    && std::env::var_os("LAYERCAKE_DISABLE_GPU_DIRECT_PATH").is_none()
                    && let Some(brush) = Brush::vector(m, p)
                    && let Some(vector) = shapes::coverage(p, m, path)
                {
                    self.count("gpuVectorDraws", 1);
                    return Ok(Draw {
                        brush,
                        input: None,
                        vector: Some(vector),
                    });
                }
                // Authors often draw in unit coordinates and scale a group
                // to its final size. Keep a texel per projected pixel even
                // for those paths. rasterize bounds the allocation itself.
                let quality = scale(m).ceil().max(1.);
                let reused = data.tile.as_ref().is_some_and(|v| v.scale == quality);
                let Some(tile) = data.rasterize(p, quality) else {
                    let mut pixels = Raster::new(target.0, target.1);
                    data.paint(&mut pixels, p, m);
                    self.count("clippedGeometryDraws", 1);
                    return Ok(Draw::flat(Image::Cpu(pixels)));
                };
                self.count(
                    if reused {
                        "geometryCacheHits"
                    } else {
                        "geometryCacheMisses"
                    },
                    1,
                );
                let offset = m * Affine2::from_translation(tile.offset);
                let size = Vec2::new(tile.pixels.w as f32, tile.pixels.h as f32) / tile.scale;
                return Ok(Draw::image(
                    Image::Cpu(tile.pixels),
                    offset,
                    size,
                    p.opacity,
                ));
            }
        };
        Ok(Draw::image(image, m, extent, p.opacity))
    }
    fn item(&mut self, batch: &mut Batch, p: &Layer, target: Target<'_>) -> Result<Draw> {
        let Target { w, h, base, frame } = target;
        let matrix = base * p.matrix;
        let fallback = |renderer: &mut Renderer| -> Result<Draw> {
            renderer.count("cpuEffectCaptures", 1);
            Ok(Draw::flat(Image::Cpu(
                renderer.capture(p, w, h, base, frame)?,
            )))
        };
        if !matrix.is_finite() || matrix.matrix2.determinant() == 0. {
            return Ok(Draw {
                brush: Brush::texture(Affine2::IDENTITY, Vec2::ONE, 0.),
                input: None,
                vector: None,
            });
        }
        let mut stages = vec![];
        let mut local = false;
        for effect in p.effects.iter() {
            let file = shader(kind(effect));
            if kind(effect) == "scene-transition-pair" {
                continue;
            }
            if !file.is_empty() {
                local = p.shape.width > 0. && p.shape.height > 0.;
                stages.push((file, effect["params"].clone()));
            } else if let Some(value) = effects::gpu::filter(effect) {
                stages.push(("", value))
            } else {
                return fallback(self);
            }
        }
        let mut tracks = None;
        let mut draw = if local {
            let mut child = p.clone();
            if p.kind.as_ref() == "Composite"
                && let Some((file, params)) = stages.first()
                && *file == shader("dashed_outline")
                && let Some(mut open) = self.outlines(p, params, frame)?
            {
                child.children = open.children;
                shapes::masks(&mut open.tracks, &p.masks, p.matrix.inverse());
                tracks = Some(open.tracks);
            }
            child.opacity = 1.;
            self.source(batch, &child, Affine2::IDENTITY, frame, size(p)?)?
        } else {
            self.source(batch, p, matrix, frame, (w, h))?
        };
        if !draw
            .brush
            .clips(if local { p.matrix.inverse() } else { base }, &p.masks)
        {
            return fallback(self);
        }
        if stages.is_empty() {
            return Ok(draw);
        }
        let (cw, ch) = if local { size(p)? } else { (w, h) };
        let mut input = draw.isolate(batch, cw, ch, self)?;
        self.count("gpuEffectCaptures", 1);
        for (file, params) in stages {
            input = if file.is_empty() {
                self.programs.effect(batch, input, params)?
            } else {
                self.programs.shade(
                    batch,
                    (cw, ch),
                    Some(input),
                    Fragment {
                        file,
                        uniforms: &params,
                        channels: &Json::Null,
                    },
                    frame,
                )?
            };
            if let Some(track) = tracks.take() {
                input = self.overlay(batch, input, track)?
            }
        }
        if local {
            Ok(Draw::image(
                input,
                matrix,
                Vec2::new(cw as f32, ch as f32),
                p.opacity,
            ))
        } else {
            Ok(Draw::flat(input))
        }
    }
}
