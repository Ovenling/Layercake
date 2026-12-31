//! Affine transforms for authored paths, QR cells and nested particle shapes.
use super::{Path, Point, Properties, Value, pt};

#[derive(Clone, Copy, Debug)]
pub(crate) struct Transform {
    pub position: Point,
    pub anchor: Point,
    pub scale: Point,
    pub degrees: f64,
}

fn rotation(degrees: f64) -> (f64, f64) {
    match degrees % 360. {
        0. => (0., 1.),
        90. | -270. => (1., 0.),
        180. | -180. => (0., -1.),
        270. | -90. => (-1., 0.),
        _ => degrees.to_radians().sin_cos(),
    }
}

impl Path {
    fn map(&mut self, x: Point, y: Point, translate: Point) {
        for e in &mut self.edit().elements {
            e.point = x * e.point.x + y * e.point.y + translate;
        }
    }

    pub fn transformed(&self, transform: Transform) -> Self {
        let Transform {
            position,
            anchor,
            scale,
            degrees,
        } = transform;
        let (s, c) = rotation(degrees);
        let x = pt(c, s) * scale.x;
        let y = pt(-s, c) * scale.y;
        let mut out = self.clone();
        out.map(x, y, position + anchor - (x * anchor.x + y * anchor.y));
        out
    }

    pub(super) fn local_transform(&mut self, props: &Properties) {
        let number =
            |key: &str, fallback| props.get(key).and_then(Value::number).unwrap_or(fallback);
        let (ax, ay) = (number("anchor-x", 0.) as f32, number("anchor-y", 0.) as f32);
        let scale = number("scale", 1.);
        let sx = (scale * number("scale-x", 1.)) as f32;
        let sy = (scale * number("scale-y", 1.)) as f32;
        let kx = number("skew-x", 0.).to_radians().tan() as f32;
        let ky = number("skew-y", 0.).to_radians().tan() as f32;
        // Match the single-precision scene matrix. Shear follows scaling,
        // and a child's local transform is applied before its parent's.
        let (s, c) = rotation(number("rotation", 0.) as f32 as f64);
        let (s, c) = (s as f32, c as f32);
        let (xx, xy) = ((c - s * ky) * sx, (s + c * ky) * sx);
        let (yx, yy) = ((c * kx - s) * sy, (s * kx + c) * sy);
        let dx = (number("x", 0.) as f32 + ax) - (xx * ax + yx * ay);
        let dy = (number("y", 0.) as f32 + ay) - (xy * ax + yy * ay);
        self.map(
            pt(xx.into(), xy.into()),
            pt(yx.into(), yy.into()),
            pt(dx.into(), dy.into()),
        );
    }
}
