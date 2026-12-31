//! Render Velato draw calls into premultiplied CPU surfaces.
use super::*;
use kurbo::{PathEl, Shape};
use peniko::{Brush, GradientKind};
use velato::RenderSink;

pub(super) fn draw(
    animation: &Lottie,
    c: &Composition,
    frame: f64,
    transform: Affine,
    w: u32,
    h: u32,
) -> Result<RgbaImage, String> {
    let mut sink = Canvas {
        pix: sk::Pixmap::new(w, h).ok_or("Invalid Lottie raster")?,
        layers: vec![],
        images: &animation.images,
        styles: &animation.styles,
        timeline: animation
            .composition
            .layers
            .iter()
            .chain(animation.composition.assets.values().flatten())
            .map(|l| (l.name.as_str(), l))
            .collect(),
        frame,
        fps: c.frame_rate,
        groups: vec![],
    };
    Renderer::new().append(c, frame, transform, 1., &mut sink);
    let mut bytes = sink.pix.take();
    crate::media::assets::demultiply(&mut bytes);
    RgbaImage::from_raw(w, h, bytes).ok_or_else(|| "Invalid Lottie raster".into())
}

struct Group<'a> {
    layer: &'a model::Layer,
    style: &'a LayerStyle,
    frame: f64,
    next_mask: usize,
}
struct Surface {
    parent: sk::Pixmap,
    mask: sk::Mask,
    paint: sk::PixmapPaint,
    clips: usize,
}
struct Canvas<'a> {
    styles: &'a HashMap<String, LayerStyle>,
    timeline: HashMap<&'a str, &'a model::Layer>,
    frame: f64,
    fps: f64,
    groups: Vec<Group<'a>>,
    pix: sk::Pixmap,
    layers: Vec<Surface>,
    images: &'a HashMap<String, sk::Pixmap>,
}
fn transform(a: Affine) -> sk::Transform {
    let [a, b, c, d, e, f] = a.as_coeffs().map(|v| v as f32);
    sk::Transform::from_row(a, b, c, d, e, f)
}
fn path(elements: impl Iterator<Item = PathEl>) -> Option<sk::Path> {
    let mut p = sk::PathBuilder::new();
    for el in elements {
        match el {
            PathEl::MoveTo(a) => p.move_to(a.x as _, a.y as _),
            PathEl::LineTo(a) => p.line_to(a.x as _, a.y as _),
            PathEl::QuadTo(a, b) => p.quad_to(a.x as _, a.y as _, b.x as _, b.y as _),
            PathEl::CurveTo(a, b, c) => {
                p.cubic_to(a.x as _, a.y as _, b.x as _, b.y as _, c.x as _, c.y as _)
            }
            PathEl::ClosePath => p.close(),
        }
    }
    p.finish()
}
fn blend(b: BlendMode) -> sk::BlendMode {
    use sk::BlendMode as B;
    match b.compose {
        Compose::SrcIn => B::SourceIn,
        Compose::SrcOut => B::SourceOut,
        Compose::DestIn => B::DestinationIn,
        Compose::DestOut => B::DestinationOut,
        Compose::Plus | Compose::PlusLighter => B::Plus,
        _ => match b.mix {
            Mix::Multiply => B::Multiply,
            Mix::Screen => B::Screen,
            Mix::Overlay => B::Overlay,
            Mix::Darken => B::Darken,
            Mix::Lighten => B::Lighten,
            Mix::ColorDodge => B::ColorDodge,
            Mix::ColorBurn => B::ColorBurn,
            Mix::HardLight => B::HardLight,
            Mix::SoftLight => B::SoftLight,
            Mix::Difference => B::Difference,
            Mix::Exclusion => B::Exclusion,
            Mix::Hue => B::Hue,
            Mix::Saturation => B::Saturation,
            Mix::Color => B::Color,
            Mix::Luminosity => B::Luminosity,
            _ => B::SourceOver,
        },
    }
}
fn shader(brush: &Brush) -> Option<sk::Shader<'static>> {
    fn color(c: peniko::Color) -> sk::Color {
        let p = c.to_rgba8();
        sk::Color::from_rgba8(p.r, p.g, p.b, p.a)
    }
    let point = |p: kurbo::Point| sk::Point::from_xy(p.x as _, p.y as _);
    match brush {
        Brush::Solid(c) => Some(sk::Shader::SolidColor(color(*c))),
        Brush::Gradient(g) => {
            let stops = g
                .stops
                .iter()
                .map(|s| sk::GradientStop::new(s.offset, color(s.color.to_alpha_color())))
                .collect();
            match g.kind {
                GradientKind::Linear(l) => sk::LinearGradient::new(
                    point(l.start),
                    point(l.end),
                    stops,
                    sk::SpreadMode::Pad,
                    sk::Transform::identity(),
                ),
                GradientKind::Radial(l) => sk::RadialGradient::new(
                    point(l.start_center),
                    l.start_radius,
                    point(l.end_center),
                    l.end_radius,
                    stops,
                    sk::SpreadMode::Pad,
                    sk::Transform::identity(),
                ),
                _ => None,
            }
        }
        _ => None,
    }
}
impl RenderSink for Canvas<'_> {
    fn begin_layer_group(&mut self, name: &str, _index: usize) {
        let layer = self.timeline[name];
        let style = &self.styles[name];
        let frame = self.groups.last().map_or(self.frame, |g| {
            if layer.is_mask {
                g.frame
            } else {
                local_frame(g.layer, g.frame, self.fps)
            }
        });
        let mode = style.blend;
        self.groups.push(Group {
            style,
            layer,
            frame,
            next_mask: 0,
        });
        if let Some(mode) = mode {
            let bounds = kurbo::Rect::new(0., 0., self.pix.width() as _, self.pix.height() as _);
            self.push_layer(mode, 1., Affine::IDENTITY, &bounds);
        }
    }
    fn end_layer_group(&mut self) {
        let Some(g) = self.groups.pop() else { return };
        if g.style.hard_mix {
            // Threshold the sum of straight channels where both layers
            // contribute. The rest is ordinary premultiplied source-over.
            let mut dst = self.layers.pop().unwrap().parent;
            for (d, s) in dst
                .data_mut()
                .chunks_exact_mut(4)
                .zip(self.pix.data().chunks_exact(4))
            {
                let (a, b) = (u32::from(s[3]), u32::from(d[3]));
                for i in 0..3 {
                    let (x, y) = (u32::from(s[i]), u32::from(d[i]));
                    let mix = if x * b + y * a >= a * b { a * b } else { 0 };
                    d[i] = ((x * (255 - b) + y * (255 - a) + mix + 127) / 255) as u8;
                }
                d[3] = (a + b - (a * b + 127) / 255) as u8;
            }
            self.pix = dst;
        } else if g.style.blend.is_some() {
            self.pop_layer()
        }
    }
    fn push_layer(
        &mut self,
        mode: impl Into<BlendMode>,
        alpha: f32,
        a: Affine,
        shape: &impl Shape,
    ) {
        let (w, h) = (self.pix.width(), self.pix.height());
        let mut mask = sk::Mask::new(w, h).unwrap();
        if let Some(p) = path(shape.path_elements(0.1)) {
            mask.fill_path(&p, sk::FillRule::Winding, true, transform(a))
        }
        let mode = mode.into();
        if matches!(mode.compose, Compose::SrcIn | Compose::SrcOut)
            && self.groups.last().is_some_and(|g| g.style.luma)
        {
            // Weight premultiplied channels to preserve matte opacity.
            for px in self.pix.data_mut().chunks_exact_mut(4) {
                let luma =
                    (54 * u32::from(px[0]) + 183 * u32::from(px[1]) + 19 * u32::from(px[2]) + 128)
                        / 256;
                px.fill(luma as u8);
            }
        }
        let paint = sk::PixmapPaint {
            opacity: alpha,
            blend_mode: blend(mode),
            ..Default::default()
        };
        let previous = std::mem::replace(&mut self.pix, sk::Pixmap::new(w, h).unwrap());
        self.layers.push(Surface {
            parent: previous,
            mask,
            paint,
            clips: 1,
        })
    }
    fn push_clip_layer(&mut self, a: Affine, shape: &impl Shape) {
        let Some(group) = self
            .groups
            .last_mut()
            .filter(|g| g.next_mask < g.layer.masks.len())
        else {
            return self.push_layer(Mix::Normal, 1., a, shape);
        };
        let index = group.next_mask;
        group.next_mask += 1;
        let (mode, inverted) = &group.style.masks[index];
        let opacity = (group.layer.masks[index].opacity.evaluate(group.frame) / 100.).clamp(0., 1.);
        let mut mask = sk::Mask::new(self.pix.width(), self.pix.height()).unwrap();
        if let Some(p) = path(shape.path_elements(0.1)) {
            mask.fill_path(&p, sk::FillRule::Winding, true, transform(a))
        }
        if index == 0 {
            let (w, h) = (self.pix.width(), self.pix.height());
            let parent = std::mem::replace(&mut self.pix, sk::Pixmap::new(w, h).unwrap());
            let mut combined = sk::Mask::new(w, h).unwrap();
            if matches!(mode.as_str(), "s" | "i" | "d") {
                combined.data_mut().fill(255);
            }
            self.layers.push(Surface {
                parent,
                mask: combined,
                paint: Default::default(),
                clips: group.layer.masks.len(),
            });
        }
        // Multiple mask paths describe one coverage map. Intersecting a
        // stack of independent clips would erase disjoint additive shapes.
        let target = &mut self.layers.last_mut().unwrap().mask;
        for (out, &v) in target.data_mut().iter_mut().zip(mask.data()) {
            let val = if *inverted { 255 - v } else { v };
            let src = (f64::from(val) * opacity).round() as u32;
            let dst = u32::from(*out);
            let both = (src * dst + 127) / 255;
            *out = match mode.as_str() {
                "s" => dst - both,
                "i" => both,
                "l" => src.max(dst),
                "d" => src.min(dst),
                "f" => src + dst - 2 * both,
                _ => src + dst - both,
            } as u8;
        }
    }
    fn pop_layer(&mut self) {
        if let Some(top) = self.layers.last_mut()
            && top.clips > 1
        {
            top.clips -= 1;
            return;
        }
        if let Some(Surface {
            mut parent,
            mask,
            paint,
            ..
        }) = self.layers.pop()
        {
            parent.draw_pixmap(
                0,
                0,
                self.pix.as_ref(),
                &paint,
                sk::Transform::identity(),
                Some(&mask),
            );
            self.pix = parent;
        }
    }
    fn draw(
        &mut self,
        stroke: Option<&kurbo::Stroke>,
        a: Affine,
        brush: &Brush,
        shape: &impl Shape,
    ) {
        let Some(shader) = shader(brush) else { return };
        let paint = sk::Paint {
            shader,
            anti_alias: true,
            ..Default::default()
        };
        let elements = shape.path_elements(0.1);
        let p = if let Some(style) = stroke {
            let outline = kurbo::stroke(elements, style, &Default::default(), 0.1);
            path(outline.path_elements(0.1))
        } else {
            path(elements)
        };
        if let Some(p) = p {
            self.pix
                .fill_path(&p, &paint, sk::FillRule::Winding, transform(a), None)
        }
    }
    fn draw_image(&mut self, image: &model::ImageAsset, a: Affine, alpha: f64) {
        if let Some(pix) = self.images.get(&image.id) {
            let a = match image.width.zip(image.height) {
                Some((w, h)) if w > 0. && h > 0. => {
                    a * fit(pix.width() as f64, pix.height() as f64, w, h)
                }
                _ => a,
            };
            let paint = sk::PixmapPaint {
                opacity: alpha as _,
                quality: sk::FilterQuality::Bilinear,
                ..Default::default()
            };
            self.pix
                .draw_pixmap(0, 0, pix.as_ref(), &paint, transform(a), None)
        }
    }
}
