//! Compose the same local outlines as the scene primitives before sampling
//! them for the fireworks and confetti shaders.
use super::{Path, Point, Properties, Rect, Value, pt, shapes::Shape};

impl Path {
    fn outline(node: &Properties, depth: usize) -> Self {
        if depth > 64 {
            return Self::default();
        }
        let kind = node.get("type").and_then(Value::text).unwrap_or("");
        let empty = Properties::default();
        let props = node.get("props").and_then(Value::object).unwrap_or(&empty);
        let mut result = match kind {
            "Group" => {
                let mut path = Self::default();
                if let Some(children) = node.get("children").and_then(Value::array) {
                    for child in children.iter().filter_map(Value::object) {
                        path.append(&Self::outline(child, depth + 1));
                    }
                }
                path
            }
            "Path" | "Rectangle" | "Ellipse" | "Polygon" | "Star" => {
                let data = props.get("data").unwrap_or(&Value::Null);
                if data.object().is_some() {
                    Self::decode(data).unwrap_or_default()
                } else {
                    let number = |key: &str| props.get(key).and_then(Value::number).unwrap_or(0.);
                    let points = props.get("points").and_then(Value::number).unwrap_or(5.);
                    let shape = Shape {
                        bounds: Rect {
                            width: number("width"),
                            height: number("height"),
                            ..Rect::default()
                        },
                        radius: number("radius"),
                        points: points.round().clamp(2., 256.) as i32,
                        inner_radius: number("inner-radius"),
                        outer_radius: if kind == "Polygon" {
                            number("radius")
                        } else {
                            number("outer-radius")
                        },
                        roundness: number("roundness"),
                        inner_roundness: number("inner-roundness"),
                        outer_roundness: number("outer-roundness"),
                        rotation: number("shape-rotation"),
                    };
                    shape.path(kind, data.text().unwrap_or(""))
                }
            }
            _ => return Self::default(),
        };
        result.local_transform(props);
        result
    }

    pub fn particle_shape(value: &Value) -> Option<Self> {
        let fields = value.object()?;
        if fields.get("__layercake_type").and_then(Value::text) == Some("primitive-outline") {
            Some(Self::outline(fields, 1))
        } else {
            Self::decode(value)
        }
    }

    pub fn particle_points(&self, output: &mut [Point]) -> bool {
        let bounds = self.bounds();
        let extent = bounds.width.max(bounds.height);
        let length = self.length();
        if extent <= 0. || !extent.is_finite() || length <= 0. || !length.is_finite() {
            return false;
        }
        // Midpoints avoid counting a contour seam twice.
        let count = output.len() as f64;
        for (i, p) in output.iter_mut().enumerate() {
            let point = self.sample((i as f64 + 0.5) / count, true).point - bounds.center();
            *p = pt(point.x / extent, point.y / extent);
            if !p.finite() {
                return false;
            }
        }
        true
    }
}
