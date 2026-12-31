//! A frame can contain several shader invocations. Each intermediate is
//! referenced by its earlier pass index and never needs a host readback.
use super::*;

#[derive(Clone)]
pub(crate) enum Image {
    Cpu(Raster),
    Video(crate::media::video::VideoRequest),
    Texture { index: usize, w: u32, h: u32 },
}
impl Image {
    pub fn size(&self) -> (u32, u32) {
        match self {
            Self::Cpu(p) => (p.w, p.h),
            Self::Video(request) => request.size,
            Self::Texture { w, h, .. } => (*w, *h),
        }
    }
}
#[derive(Default)]
pub(crate) struct Batch {
    pub(super) jobs: Vec<Job>,
}
impl Batch {
    fn finish(&mut self, job: Job) -> Image {
        let index = self.jobs.len();
        let (w, h) = (job.w, job.h);
        self.jobs.push(job);
        Image::Texture { index, w, h }
    }
}
impl Job {
    fn image(&mut self, image: Image) -> usize {
        match image {
            Image::Cpu(p) => self.upload(p),
            Image::Video(request) => {
                let (w, h) = request.size;
                let i = self.plane(w, h, Format::Bgra);
                self.planes[i].video = Some(request);
                i
            }
            Image::Texture { index, w, h } => {
                let i = self.plane(w, h, Format::Bgra);
                self.planes[i].input = Some(index);
                i
            }
        }
    }
    pub(super) fn blank(w: u32, h: u32) -> Self {
        Self {
            w,
            h,
            planes: vec![],
            passes: vec![],
            opaque: false,
        }
    }
}
use crate::{
    paint::{color, shapes},
    scene::{Clip, Layer},
};
use glam::{Affine2, Vec2};
use serde_json::json;
pub(crate) struct Fragment<'a> {
    pub file: &'a str,
    pub uniforms: &'a Json,
    pub channels: &'a Json,
}

pub(crate) struct World {
    pub w: u32,
    pub h: u32,
    pub uniforms: Vec<u8>,
    pub tables: [Vec<u32>; 5],
}
#[repr(C)]
#[derive(Default, Clone, Copy, bytemuck::Pod, bytemuck::Zeroable)]
pub(crate) struct Brush {
    x: [f32; 4],
    y: [f32; 4],
    style: [f32; 4],
    fill: [f32; 4],
    stroke: [f32; 4],
    shadow: [f32; 4],
    shadow_style: [f32; 4],
    gradient: [f32; 4],
    // Four stop positions per std140 vec4 in paint.glsl.
    stops: [[f32; 4]; 4],
    palette: [[f32; 4]; 16],
    ramp: [f32; 4],
    clips: [[f32; 4]; 32],
}
fn inverse(m: Affine2, size: Vec2) -> ([f32; 4], [f32; 4]) {
    let [a, b, c, d, x, y] = m.inverse().to_cols_array();
    ([a, c, x, size.x], [b, d, y, size.y])
}
impl Brush {
    pub fn texture(m: Affine2, size: Vec2, opacity: f64) -> Self {
        let (x, y) = inverse(m, size);
        Self {
            x,
            y,
            style: [0., 0., opacity as f32, 0.],
            ..Default::default()
        }
    }
    pub fn rectangle(m: Affine2, p: &Layer, rect: crate::geometry::Rect) -> Option<Self> {
        if p.stroke_width > 0.
            || !p.gradient.string().is_empty()
            || shapes::vector(&p.shadow_color)[3] != 0
        {
            return None;
        }
        let size = Vec2::new(rect.width as f32, rect.height as f32);
        let origin = Vec2::new(rect.x as f32, rect.y as f32);
        let mut brush = Self::texture(m * Affine2::from_translation(origin), size, p.opacity);
        brush.style[0] = 1.;
        brush.fill = color::floats(shapes::vector(&p.colors.fill));
        Some(brush)
    }
    pub fn shape(m: Affine2, p: &Layer) -> Option<Self> {
        if p.trim_start != 0.
            || p.trim_end != 1.
            || !p.stroke_dash_array.is_empty()
            || !matches!(p.kind.as_ref(), "Rectangle" | "Ellipse")
        {
            return None;
        }
        let size = Vec2::new(p.shape.width as f32, p.shape.height as f32);
        let mut brush = Self::paint(m, p, size)?;
        brush.style[0] = if p.kind.as_ref() == "Rectangle" {
            1.
        } else {
            2.
        };
        brush.style[1] = p.shape.radius as f32;
        brush.style[3] = p.stroke_width as f32;
        Some(brush)
    }
    fn paint(m: Affine2, p: &Layer, size: Vec2) -> Option<Self> {
        let mut brush = Self::texture(m, size, p.opacity);
        brush.fill = color::floats(shapes::vector(&p.colors.fill));
        brush.stroke = color::floats(shapes::vector(&p.colors.stroke));
        if brush.stroke[3] == 0. {
            brush.stroke = color::floats(shapes::vector(&p.border_color))
        }
        brush.shadow = color::floats(shapes::vector(&p.shadow_color));
        brush.shadow_style = [
            p.shadow_offset_x as f32,
            p.shadow_offset_y as f32,
            p.shadow_blur as f32 * 0.4,
            0.,
        ];
        if let Some((gradient, stops)) = shapes::gradient(p) {
            if stops.len() > brush.palette.len() {
                return None;
            }
            brush.ramp[0] = stops.len() as f32;
            for (i, (position, rgba)) in stops.into_iter().enumerate() {
                brush.stops[i / 4][i % 4] = position;
                brush.palette[i] = color::floats(rgba);
            }
            brush.gradient = match gradient {
                shapes::Gradient::Linear([x, y], [a, b]) => [x, y, a, b],
                shapes::Gradient::Radial([x, y], r) => {
                    brush.ramp[1] = 1.;
                    [x, y, r, 0.]
                }
            }
        }
        Some(brush)
    }
    pub fn vector(m: Affine2, p: &Layer) -> Option<Self> {
        let size = Vec2::new(p.shape.width as f32, p.shape.height as f32);
        Self::paint(m, p, size)
    }
    pub fn clips(&mut self, base: Affine2, clips: &[Clip]) -> bool {
        if clips.len() > 8 {
            return false;
        }
        for (i, c) in clips.iter().enumerate() {
            let p = &c.mask;
            let local = base * c.matrix;
            if p.data.object().is_some()
                || !p.data.string().is_empty()
                || local.matrix2.determinant() == 0.
            {
                return false;
            }
            let shape = match p.shape.string() {
                "Rectangle" | "rectangle" | "rect" => 1.,
                "Ellipse" | "ellipse" | "circle" => 2.,
                _ => return false,
            };
            let mode = match p.mode.string() {
                "add" => 1.,
                "subtract" => 2.,
                "exclude" => 3.,
                _ => 0.,
            };
            let (x, y) = inverse(local, Vec2::new(p.width as f32, p.height as f32));
            self.clips[4 * i] = x;
            self.clips[4 * i + 1] = y;
            self.clips[4 * i + 2] = [p.radius as f32, p.opacity as f32, shape, p.expansion as f32];
            self.clips[4 * i + 3] = [mode, p.feather as f32, 0., 0.];
        }
        self.shadow_style[3] = clips.len() as f32;
        true
    }
    fn scissor(&self, w: u32, h: u32) -> Option<[u32; 4]> {
        let inverse = Affine2::from_cols_array(&[
            self.x[0], self.y[0], self.x[1], self.y[1], self.x[2], self.y[2],
        ]);
        if !inverse.is_finite() || self.x[3] <= 0. || self.y[3] <= 0. {
            return None;
        }
        let at = inverse.inverse();
        let half = Vec2::new(self.x[3], self.y[3]) * 0.5;
        let center = at.transform_point2(half);
        let mut margin = Vec2::splat(self.style[3].max(0.) * 0.5);
        if self.shadow[3] > 0. {
            margin = margin
                .max(Vec2::from_slice(&self.shadow_style).abs() + Vec2::splat(self.shadow_style[2]))
        }
        let x = at.matrix2.x_axis.abs();
        let y = at.matrix2.y_axis.abs();
        let ext = x * (half.x + margin.x) + y * (half.y + margin.y) + Vec2::ONE;
        let [ax, ay] = (center - ext).floor().to_array().map(|v| v as u32);
        let bx = ((center.x + ext.x).ceil() as u32).min(w);
        let by = ((center.y + ext.y).ceil() as u32).min(h);
        if bx <= ax || by <= ay {
            return None;
        }
        Some([ax, ay, bx - ax, by - ay])
    }
}
pub(crate) struct Canvas {
    job: Job,
    blank: Option<usize>,
}
impl Canvas {
    pub fn new(w: u32, h: u32, opaque: bool) -> Self {
        let mut job = Job::blank(w, h);
        job.opaque = opaque;
        Self { job, blank: None }
    }
    pub fn empty(&self) -> bool {
        self.job.passes.is_empty()
    }
    pub fn push(
        &mut self,
        programs: &mut Programs,
        brush: Brush,
        input: Option<Image>,
    ) -> Result<()> {
        let Some(clip) = brush.scissor(self.job.w, self.job.h) else {
            return Ok(());
        };
        let slot = if let Some(image) = input {
            self.job.image(image)
        } else {
            *self
                .blank
                .get_or_insert_with(|| self.job.upload(transparent()))
        };
        let shader = programs.load("layercake://render/layer.frag")?;
        self.job.pass(
            shader,
            bytemuck::bytes_of(&brush).to_vec(),
            BTreeMap::from([(1, slot)]),
            [0, 0],
        )?;
        self.job.passes.last_mut().unwrap().scissor = Some(clip);
        Ok(())
    }
    pub fn vector(
        &mut self,
        programs: &mut Programs,
        brush: Brush,
        shape: crate::geometry::Coverage,
    ) -> Result<()> {
        let Some(clip) = shape.scissor(self.job.w, self.job.h) else {
            return Ok(());
        };
        let slot = self.job.storage(shape.data());
        let shader = programs.load("layercake://render/vector.frag")?;
        self.job.pass(
            shader,
            bytemuck::bytes_of(&brush).to_vec(),
            BTreeMap::from([(1, slot)]),
            [0, 0],
        )?;
        self.job.passes.last_mut().unwrap().scissor = Some(clip);
        Ok(())
    }
    pub fn place(&mut self, programs: &mut Programs, image: Image) -> Result<()> {
        let size = Vec2::new(self.job.w as f32, self.job.h as f32);
        self.push(
            programs,
            Brush::texture(Affine2::IDENTITY, size, 1.),
            Some(image),
        )
    }
    pub fn finish(mut self, programs: &mut Programs, batch: &mut Batch) -> Result<Image> {
        if self.empty() {
            self.push(
                programs,
                Brush::texture(Affine2::IDENTITY, Vec2::ONE, 0.),
                None,
            )?
        }
        Ok(batch.finish(self.job))
    }
}
impl Programs {
    pub fn copy(&mut self, image: Raster) -> Result<Batch> {
        let mut batch = Batch::default();
        let mut canvas = Canvas::new(image.w, image.h, false);
        canvas.place(self, Image::Cpu(image))?;
        canvas.finish(self, &mut batch)?;
        Ok(batch)
    }
    pub(super) fn world(&mut self, scene: World) -> Result<Job> {
        let mut job = Job::blank(scene.w, scene.h);
        let shader = self.load("layercake://world/trace.frag")?;
        let bindings = scene
            .tables
            .into_iter()
            .enumerate()
            .map(|(i, data)| ((i + 1) as u32, job.storage(data)))
            .collect();
        job.pass(shader, scene.uniforms, bindings, [0, 0])?;
        Ok(job)
    }
    pub fn scene(&mut self, batch: &mut Batch, world: World) -> Result<Image> {
        Ok(batch.finish(self.world(world)?))
    }
    pub fn shade(
        &mut self,
        batch: &mut Batch,
        size: (u32, u32),
        source: Option<Image>,
        shader: Fragment<'_>,
        frame: Frame<'_>,
    ) -> Result<Image> {
        let mut job = Job::blank(size.0, size.1);
        job.image(source.unwrap_or_else(|| Image::Cpu(transparent())));
        self.fragment(
            &mut job,
            &canonical(shader.file),
            shader.uniforms,
            shader.channels,
            frame,
        )?;
        Ok(batch.finish(job))
    }
    fn filter(
        &mut self,
        batch: &mut Batch,
        name: &str,
        images: [Image; 3],
        params: &Json,
    ) -> Result<Image> {
        let (w, h) = images[0].size();
        let mut job = Job::blank(w, h);
        let mut bindings = BTreeMap::new();
        for (i, image) in images.into_iter().enumerate() {
            bindings.insert(i as u32 + 1, job.image(image));
        }
        let shader = self.load(name)?;
        let frame = uniforms::Frame {
            matrix: glam::Mat4::IDENTITY.to_cols_array(),
            opacity: 1.,
            frame: 0.,
            fps: 1.,
            width: w as f64,
            height: h as f64,
            ratio: 1.,
            channels: [[0.; 2]; 4],
        };
        let mut bytes = vec![0; shader.layout.bytes];
        uniforms::pack(&shader.layout.members, &frame, params, &mut bytes);
        job.pass(shader, bytes, bindings, [0, 0])?;
        Ok(batch.finish(job))
    }
    pub fn effect(&mut self, batch: &mut Batch, image: Image, mut params: Json) -> Result<Image> {
        let (w, h) = image.size();
        params["resolution"] = json!([w, h]);
        params["canvasSize"] = json!([w, h]);
        let chain = "layercake://effects/chain.frag";
        if params["radius"].as_f64().is_some_and(|n| n > 0.) {
            params["blurPass"] = 1.into();
            let first = self.filter(
                batch,
                chain,
                [image.clone(), image.clone(), image.clone()],
                &params,
            )?;
            params["blurPass"] = 2.into();
            self.filter(batch, chain, [first, image.clone(), image], &params)
        } else {
            self.filter(batch, chain, [image.clone(), image.clone(), image], &params)
        }
    }
    pub fn blend(
        &mut self,
        batch: &mut Batch,
        bottom: Image,
        top: Image,
        matte: Option<Image>,
        params: &Json,
    ) -> Result<Image> {
        self.filter(
            batch,
            "layercake://effects/blend.frag",
            [top.clone(), bottom, matte.unwrap_or(top)],
            params,
        )
    }
}
impl Programs {
    /// The accumulation attachment is RGBA16F and uses additive blending.
    /// A single shader converts the covered linear-light sum back to sRGB.
    pub fn accumulate(&mut self, batch: &mut Batch, images: Vec<Image>) -> Result<()> {
        let n = images.len();
        let (w, h) = images.first().ok_or("No motion blur samples")?.size();
        let add = self.load("layercake://temporal/accumulate.frag")?;
        let mut job = Job::blank(w, h);
        for image in images {
            let handle = job.image(image);
            job.pass(add.clone(), vec![], BTreeMap::from([(0, handle)]), [0, 0])?;
        }
        let sum = batch.finish(job);
        let mut job = Job::blank(w, h);
        let handle = job.image(sum);
        let resolve = self.load("layercake://temporal/resolve.frag")?;
        job.pass(
            resolve,
            bytemuck::cast_slice(&[n as f32, 0., 0., 0.]).to_vec(),
            BTreeMap::from([(1, handle)]),
            [0, 0],
        )?;
        batch.finish(job);
        Ok(())
    }
}
