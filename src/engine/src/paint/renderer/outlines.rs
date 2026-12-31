//! A closed silhouette has two edges around an open line. Paint isolated
//! strokes along their original centreline so animation follows its direction.
//! Intersecting paths stay in the silhouette and share one continuous outline.
use super::*;
use tiny_skia::{LineCap, LineJoin, Stroke, StrokeDash, Transform};

struct Leaf {
    lo: Vec2,
    hi: Vec2,
    open: Option<geometry::Path>,
}
impl Leaf {
    fn bounds(layer: &Layer, art: &Art) -> Self {
        let mut lo = Vec2::splat(f32::INFINITY);
        let mut hi = -lo;
        let mut add = |path: &geometry::Path, transform: Affine2| {
            let b = shapes::mapped(path, transform).bounds();
            lo = lo.min(Vec2::new(b.x as f32, b.y as f32));
            hi = hi.max(Vec2::new((b.x + b.width) as f32, (b.y + b.height) as f32));
        };
        let mut open = None;
        match art {
            Art::Shape(path) => {
                add(path, layer.matrix);
                if layer.kind.as_ref() == "Path"
                    && layer.stroke_width > 0.
                    && shapes::vector(&layer.colors.stroke)[3] != 0
                    && shapes::vector(&layer.colors.fill)[3] == 0
                    && layer.gradient.string().is_empty()
                    && layer.stroke_dash_array.is_empty()
                    && path.elements().len() > 1
                    && path.contours().count() == 1
                    && path.current() != path.elements()[0].point
                {
                    open = Some(path.clone());
                }
            }
            Art::Text(ink) => {
                for item in ink {
                    if item.opacity > 0. && item.color[3] > 0 {
                        add(&item.path, layer.matrix * item.transform)
                    }
                }
            }
        }
        let m = layer.matrix.matrix2;
        let width = layer.stroke_width.max(0.) as f32;
        let margin = Vec2::splat(2. + width * 0.5 * m.x_axis.length().max(m.y_axis.length()));
        Self {
            lo: lo - margin,
            hi: hi + margin,
            open,
        }
    }
    fn intersects(&self, other: &Self, margin: f32) -> bool {
        let pad = Vec2::splat(margin);
        (self.lo - pad).cmplt(other.hi).all() && (self.hi + pad).cmpgt(other.lo).all()
    }
}

pub(super) struct Outlined {
    pub children: Layers,
    pub tracks: Raster,
}
impl Renderer {
    pub(super) fn outlines(
        &mut self,
        p: &Layer,
        params: &Json,
        frame: Frame<'_>,
    ) -> Result<Option<Outlined>> {
        let Some(brush) = effects::Outline::stroke(params, frame.seconds()) else {
            return Ok(None);
        };
        if !p.children.iter().any(|l| l.kind.as_ref() == "Path") {
            return Ok(None);
        }
        let mut leaves = Vec::with_capacity(p.children.len());
        for child in &p.children {
            if child.opacity <= 0. {
                leaves.push(Leaf {
                    lo: Vec2::splat(f32::INFINITY),
                    hi: Vec2::splat(f32::NEG_INFINITY),
                    open: None,
                });
                continue;
            }
            if !child.effects.is_empty()
                || child.blend.as_ref() != "normal"
                || !child.track_matte.string().is_empty()
                || shapes::vector(&child.shadow_color)[3] != 0
                || matches!(
                    child.kind.as_ref(),
                    "Scene3D" | "Image" | "Video" | "Shader" | "Composite"
                )
            {
                return Ok(None);
            }
            leaves.push(Leaf::bounds(child, &self.art(child)?.art))
        }
        let (w, h) = size(p)?;
        let mut tracks = None;
        let mut children = Vec::new();
        for (i, child) in p.children.iter().enumerate() {
            let leaf = &leaves[i];
            let margin = brush.dashes.width as f32 * 0.5 + 1.;
            if let Some(path) = &leaf.open
                && !leaves
                    .iter()
                    .enumerate()
                    .any(|(j, other)| i != j && leaf.intersects(other, margin))
            {
                let dest = tracks.get_or_insert_with(|| Raster::new(w, h));
                paint_track(dest, child, path, &brush);
            } else {
                children.push(child.clone())
            }
        }
        Ok(tracks.map(|tracks| Outlined { children, tracks }))
    }
}

fn paint_track(
    canvas: &mut Raster,
    layer: &Layer,
    path: &geometry::Path,
    brush: &effects::Outline,
) {
    let Some(world) = shapes::mapped(path, layer.matrix).to_skia() else {
        return;
    };
    let d = brush.dashes;
    let (stroke, original) = shapes::pen(layer);
    let mut base = canvas.like();
    shapes::draw(&mut base, layer, layer.matrix, path);
    let mut band = canvas.like();
    let mut marks = canvas.like();
    let style = Stroke {
        width: d.width as f32,
        line_join: LineJoin::Round,
        line_cap: original.line_cap,
        ..Default::default()
    };
    band.surface().stroke_path(
        &world,
        &shapes::solid(brush.color, 1.),
        &style,
        Transform::identity(),
        None,
    );
    let dash = if d.gap > 0. {
        StrokeDash::new(
            vec![d.dash as f32, d.gap as f32],
            (-d.shift).rem_euclid(d.dash + d.gap) as f32,
        )
    } else {
        None
    };
    let style = Stroke {
        width: d.dash_width as f32,
        line_cap: LineCap::Round,
        dash,
        ..style
    };
    marks.surface().stroke_path(
        &world,
        &shapes::solid(brush.mark, 1.),
        &style,
        Transform::identity(),
        None,
    );
    marks.matte(&band, 0);
    band.composite(&marks, 0);
    // Fade the completed band once. Cap pixels may overlap marks.
    let opacity = layer.opacity * d.amount * stroke[3] as f64 / 255.;
    base.composite(&band.faded(opacity), 0);
    shapes::masks(&mut base, &layer.masks, Affine2::IDENTITY);
    canvas.composite(&base, 0)
}
