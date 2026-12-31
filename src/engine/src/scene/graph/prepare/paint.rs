//! Decode local paint separately from inherited transforms and masks. Text
//! recoloring can then reuse all the geometry and font information.
use super::{Node, Primitive, Properties, Rect, Value};
use crate::scene::value::Key;

#[derive(Clone, Copy)]
pub(super) struct Props<'a>(pub &'a Properties);
impl<'a> Props<'a> {
    pub fn get(self, name: &str, key: &str) -> Option<&'a Value> {
        self.0
            .get(name)
            .or_else(|| if name != key { self.0.get(key) } else { None })
    }
    pub fn num(self, name: &str, key: &str, default: f64) -> f64 {
        match self.get(name, key) {
            Some(Value::Number(n)) => *n,
            Some(Value::Bool(b)) => f64::from(*b),
            Some(Value::String(s)) => s.trim().parse::<f64>().unwrap_or(default),
            _ => default,
        }
    }
    fn optional(self, name: &str, key: &str) -> f64 {
        if self.get(name, key).is_none() {
            f64::NAN
        } else {
            self.num(name, key, 0.)
        }
    }
    pub fn string(self, name: &str, key: &str, default: &'a str) -> &'a str {
        self.get(name, key).and_then(Value::text).unwrap_or(default)
    }
    pub fn value(self, name: &str, key: &str, default: &'a str) -> Value {
        self.get(name, key)
            .cloned()
            .unwrap_or_else(|| Value::String(default.into()))
    }
    pub fn raw(self, key: &str) -> Value {
        self.0.get(key).cloned().unwrap_or_default()
    }
    pub fn int(self, key: &str, default: i32) -> i32 {
        self.0
            .get(key)
            .and_then(Value::number)
            .filter(|v| *v == *v as i32 as f64)
            .map_or(default, |v| v as i32)
    }
    pub fn rect(self, width: f64, height: f64) -> Rect {
        Rect {
            x: self.num("x", "x", 0.),
            y: self.num("y", "y", 0.),
            width: self.num("width", "width", width),
            height: self.num("height", "height", height),
        }
    }

    pub fn dashes(self) -> Vec<f64> {
        match self.get("strokeDashArray", "stroke-dash-array") {
            Some(Value::Array(items)) => items.iter().map(|v| v.number().unwrap_or(0.)).collect(),
            Some(Value::String(s)) => s
                .split(|c: char| c == ',' || c.is_whitespace())
                .filter_map(|s| s.parse::<f64>().ok())
                .filter(|&n| n >= 0.)
                .collect(),
            Some(Value::Number(n)) if *n >= 0. => vec![*n],
            _ => vec![],
        }
    }
}

#[derive(Debug, Clone, Copy)]
pub(crate) struct Transform {
    pub x: f64,
    pub y: f64,
    pub anchor_x: f64,
    pub anchor_y: f64,
    pub scale: f64,
    pub scale_x: f64,
    pub scale_y: f64,
    pub rotation: f64,
    pub skew_x: f64,
    pub skew_y: f64,
    pub opacity: f64,
    pub z_index: f64,
}
impl Transform {
    pub fn identity() -> Self {
        Self {
            x: 0.,
            y: 0.,
            anchor_x: 0.,
            anchor_y: 0.,
            scale: 1.,
            scale_x: 1.,
            scale_y: 1.,
            rotation: 0.,
            skew_x: 0.,
            skew_y: 0.,
            opacity: 1.,
            z_index: 0.,
        }
    }
    pub(super) fn new(p: Props<'_>) -> Self {
        Self {
            x: p.num("x", "x", 0.),
            y: p.num("y", "y", 0.),
            anchor_x: p.num("anchorX", "anchor-x", 0.),
            anchor_y: p.num("anchorY", "anchor-y", 0.),
            scale: p.num("scale", "scale", 1.),
            scale_x: p.num("scaleX", "scale-x", 1.),
            scale_y: p.num("scaleY", "scale-y", 1.),
            rotation: p.num("rotation", "rotation", 0.),
            skew_x: p.num("skewX", "skew-x", 0.),
            skew_y: p.num("skewY", "skew-y", 0.),
            opacity: p.num("opacity", "opacity", 1.),
            z_index: p.num("zIndex", "z-index", 0.),
        }
    }
}

impl Props<'_> {
    fn path(self) -> Value {
        self.get("data", "path-data").cloned().unwrap_or_default()
    }
}

#[derive(Clone, Debug)]
pub(crate) struct Shape {
    pub width: f64,
    pub height: f64,
    pub radius: f64,
    pub inner_radius: f64,
    pub outer_radius: f64,
    pub inner_roundness: f64,
    pub outer_roundness: f64,
    pub roundness: f64,
    pub shape_rotation: f64,
    pub points: i32,
    pub data: Value,
}
impl Shape {
    pub(super) fn new(p: Props<'_>, polygon: bool) -> Self {
        Self {
            width: p.num("width", "width", 0.),
            height: p.num("height", "height", 0.),
            radius: p.num("radius", "radius", 0.),
            inner_radius: p.num("innerRadius", "inner-radius", 0.),
            outer_radius: if polygon {
                p.num("radius", "radius", 0.)
            } else {
                p.num("outerRadius", "outer-radius", 0.)
            },
            inner_roundness: p.num("innerRoundness", "inner-roundness", 0.),
            outer_roundness: p.num("outerRoundness", "outer-roundness", 0.),
            roundness: p.num("roundness", "roundness", 0.),
            shape_rotation: p.num("shapeRotation", "shape-rotation", 0.),
            points: (p.num("points", "points", 5.).round() as i32).max(2),
            data: p.path(),
        }
    }
}

#[derive(Clone, Debug)]
pub(crate) struct Colors {
    pub color: Value,
    pub fill: Value,
    pub stroke: Value,
    pub background_color: Value,
    pub caption_word_spans: Value,
}
impl Colors {
    pub(super) fn new(p: Props<'_>) -> Self {
        Self {
            color: p.value("color", "color", "#ffffff"),
            fill: p.value("fill", "fill", "#00000000"),
            stroke: p.value("stroke", "stroke", "#00000000"),
            background_color: p.value("backgroundColor", "background-color", "#00000000"),
            caption_word_spans: p.raw("caption-word-spans"),
        }
    }
}

#[derive(Clone, Debug)]
pub(crate) struct Paint {
    pub shape: Shape,
    pub colors: Colors,
    pub gradient: Value,
    pub border_color: Value,
    pub stroke_width: f64,
    pub stroke_cap: Value,
    pub stroke_join: Value,
    pub stroke_dash_array: Vec<f64>,
    pub stroke_dash_offset: f64,
    pub trim_start: f64,
    pub trim_end: f64,
    pub trim_offset: f64,
    pub gradient_start_x: f64,
    pub gradient_start_y: f64,
    pub gradient_end_x: f64,
    pub gradient_end_y: f64,
    pub gradient_center_x: f64,
    pub gradient_center_y: f64,
    pub gradient_radius: f64,
    pub shadow_color: Value,
    pub shadow_blur: f64,
    pub shadow_offset_x: f64,
    pub shadow_offset_y: f64,
    pub operation: Value,
    pub text: Value,
    pub background_padding_x: f64,
    pub background_padding_y: f64,
    pub background_radius: f64,
    pub font_family: Value,
    pub font_size: f64,
    pub font_weight: i32,
    pub font_style: Value,
    pub font_ligatures: bool,
    pub letter_spacing: f64,
    pub line_height: f64,
    pub wrap: Value,
    pub text_align: Value,
    pub vertical_align: Value,
    pub max_lines: i32,
    pub path_offset: f64,
    pub path_side: Value,
    pub path_align: Value,
    pub selector_unit: Value,
    pub selector: f64,
    pub selector_cycle: bool,
    pub selector_start: f64,
    pub selector_end: f64,
    pub selector_offset: f64,
    pub selector_smoothness: f64,
    pub animate_x: f64,
    pub animate_y: f64,
    pub animate_rotation: f64,
    pub animate_scale: f64,
    pub animate_opacity: f64,
    pub animate_tracking: f64,
    pub animate_color: Value,
    pub animate_background_color: Value,
    pub animate_background_radius: f64,
    pub animate_background_padding_x: f64,
    pub animate_background_padding_y: f64,
    pub selector_background_transition: Value,
    pub selector_background_samples: Value,
    pub source: Value,
    pub source_time: f64,
    pub animated_format: Value,
    pub shader_toy_channels: Value,
    pub temporal_policy: i32,
    pub temporal_order: i32,
    pub layer_id: Value,
    pub track_matte: Value,
    pub matte_mode: Value,
    pub matte_visible: bool,
}
impl Paint {
    pub(super) fn new(p: Props<'_>, node: &Node, dashes: Vec<f64>) -> Self {
        let selector = p.num("selector", "selector", -1.);
        let stroke_width = p.num("strokeWidth", "stroke-width", 0.);
        Self {
            shape: Shape::new(p, node.primitive == Some(Primitive::Polygon)),
            colors: Colors::new(p),
            gradient: p.value("gradient", "gradient", ""),
            border_color: p.value("borderColor", "border-color", "#00000000"),
            stroke_width: if stroke_width.abs() <= 1.0e-12 {
                p.num("borderWidth", "border-width", 0.)
            } else {
                stroke_width
            },
            stroke_cap: p.value("strokeCap", "stroke-cap", "butt"),
            stroke_join: p.value("strokeJoin", "stroke-join", "miter"),
            stroke_dash_array: dashes,
            stroke_dash_offset: p.num("strokeDashOffset", "stroke-dash-offset", 0.),
            trim_start: p.num("trimStart", "trim-start", 0.),
            trim_end: p.num("trimEnd", "trim-end", 1.),
            trim_offset: p.num("trimOffset", "trim-offset", 0.),
            gradient_start_x: p.optional("gradientStartX", "gradient-start-x"),
            gradient_start_y: p.optional("gradientStartY", "gradient-start-y"),
            gradient_end_x: p.optional("gradientEndX", "gradient-end-x"),
            gradient_end_y: p.optional("gradientEndY", "gradient-end-y"),
            gradient_center_x: p.optional("gradientCenterX", "gradient-center-x"),
            gradient_center_y: p.optional("gradientCenterY", "gradient-center-y"),
            gradient_radius: p.optional("gradientRadius", "gradient-radius"),
            shadow_color: p.value("shadowColor", "shadow-color", "#00000000"),
            shadow_blur: p.num("shadowBlur", "shadow-blur", 0.),
            shadow_offset_x: p.num("shadowOffsetX", "shadow-offset-x", 0.),
            shadow_offset_y: p.num("shadowOffsetY", "shadow-offset-y", 0.),
            operation: p.value("operation", "operation", "union"),
            text: p.value("text", "text", ""),
            background_padding_x: p.num("backgroundPaddingX", "background-padding-x", 16.),
            background_padding_y: p.num("backgroundPaddingY", "background-padding-y", 8.),
            background_radius: p.num("backgroundRadius", "background-radius", 12.),
            font_family: p.value("fontFamily", "font-family", "Sans Serif"),
            font_size: p.num("fontSize", "font-size", 72.),
            font_weight: (p.num("fontWeight", "font-weight", 400.).round() as i32).clamp(1, 1000),
            font_style: p.value("fontStyle", "font-style", "normal"),
            font_ligatures: p.num("fontLigatures", "font-ligatures", 0.) > 0.5,
            letter_spacing: p.num("letterSpacing", "letter-spacing", 0.),
            line_height: p.num("lineHeight", "line-height", 0.),
            wrap: p.value("wrap", "wrap", "word"),
            text_align: p.value("textAlign", "text-align", "left"),
            vertical_align: p.value("verticalAlign", "vertical-align", "top"),
            max_lines: (p.num("maxLines", "max-lines", 0.).round() as i32).max(0),
            path_offset: p.num("pathOffset", "path-offset", 0.),
            path_side: p.value("pathSide", "path-side", "forward"),
            path_align: p.value("pathAlign", "path-align", "start"),
            selector_unit: if selector != -1.
                && p.string("selectorUnit", "selector-unit", "").is_empty()
            {
                Value::String("word".into())
            } else {
                p.value("selectorUnit", "selector-unit", "")
            },
            selector,
            selector_cycle: p.0.get("selector-cycle") == Some(&Value::Bool(true)),
            selector_start: p.num("selectorStart", "selector-start", 0.),
            selector_end: p.num("selectorEnd", "selector-end", f64::INFINITY),
            selector_offset: p.num("selectorOffset", "selector-offset", 0.),
            selector_smoothness: p.num("selectorSmoothness", "selector-smoothness", 0.),
            animate_x: p.num("animateX", "animate-x", 0.),
            animate_y: p.num("animateY", "animate-y", 0.),
            animate_rotation: p.num("animateRotation", "animate-rotation", 0.),
            animate_scale: p.num("animateScale", "animate-scale", 1.),
            animate_opacity: p.num("animateOpacity", "animate-opacity", 1.),
            animate_tracking: p.num("animateTracking", "animate-tracking", 0.),
            animate_color: p.value("animateColor", "animate-color", ""),
            animate_background_color: p.value(
                "animateBackgroundColor",
                "animate-background-color",
                "#00000000",
            ),
            animate_background_radius: p.num(
                "animateBackgroundRadius",
                "animate-background-radius",
                8.,
            ),
            animate_background_padding_x: p.num(
                "animateBackgroundPaddingX",
                "animate-background-padding-x",
                8.,
            ),
            animate_background_padding_y: p.num(
                "animateBackgroundPaddingY",
                "animate-background-padding-y",
                4.,
            ),
            selector_background_transition: p.value(
                "selectorBackgroundTransition",
                "selector-background-transition",
                "fade",
            ),
            selector_background_samples: p.raw("selector-background-samples"),
            source: if node.primitive == Some(Primitive::Shader) {
                p.value("source", "shader-source", "")
            } else {
                p.value("src", "src", "")
            },
            source_time: p.num("sourceTime", "source-time", -1.),
            animated_format: p.raw("animated-format"),
            shader_toy_channels: p.raw("shadertoy-channels"),
            temporal_policy: p.int("__temporal-policy", -1),
            temporal_order: p.int("__temporal-order", 0),
            layer_id: p.value("layerId", "layer-id", ""),
            track_matte: p.value("trackMatte", "track-matte", ""),
            matte_mode: p.value("matteMode", "matte-mode", "alpha"),
            matte_visible: p.num("matteVisible", "matte-visible", 0.) > 0.5,
        }
    }
}

#[derive(Clone, Debug)]
pub(crate) struct Mask {
    pub shape: Value,
    pub mode: Value,
    pub data: Value,
    pub width: f64,
    pub height: f64,
    pub radius: f64,
    pub opacity: f64,
    pub feather: f64,
    pub expansion: f64,
}
impl Mask {
    pub(super) fn new(p: Props<'_>, clip: bool) -> Self {
        Self {
            shape: p.value("shape", "shape", "Rectangle"),
            mode: if clip {
                Value::String("intersect".into())
            } else {
                p.value("mode", "mask-mode", "intersect")
            },
            data: p.path(),
            width: p.num("width", "width", 0.),
            height: p.num("height", "height", 0.),
            radius: p.num("radius", "radius", 0.),
            opacity: if clip {
                1.
            } else {
                p.num("maskOpacity", "mask-opacity", 1.)
            },
            feather: if clip {
                0.
            } else {
                p.num("feather", "mask-feather", 0.)
            },
            expansion: if clip {
                0.
            } else {
                p.num("expansion", "mask-expansion", 0.)
            },
        }
    }
}

#[derive(Clone, Copy)]
pub(super) struct MotionClip {
    pub rect: Rect,
    pub feather: f64,
}
#[derive(Clone, Debug)]
pub(crate) struct Operand {
    pub name: Key,
    pub transform: Transform,
    pub shape: Shape,
}

impl<'a> Props<'a> {
    pub fn clips(self) -> Vec<MotionClip> {
        self.0
            .get("motion-clips")
            .and_then(Value::array)
            .unwrap_or_default()
            .iter()
            .map(|item| {
                let n = |key: &str| {
                    item.object()
                        .and_then(|o| o.get(key))
                        .and_then(Value::number)
                        .unwrap_or_default()
                };
                MotionClip {
                    rect: Rect {
                        x: n("x"),
                        y: n("y"),
                        width: n("width"),
                        height: n("height"),
                    },
                    feather: n("feather"),
                }
            })
            .collect()
    }
    pub fn effects(self) -> impl Iterator<Item = &'a Properties> {
        self.0
            .get("effects")
            .and_then(Value::array)
            .unwrap_or_default()
            .iter()
            .filter_map(Value::object)
            .filter(|o| {
                o.get("type")
                    .and_then(Value::text)
                    .is_some_and(|s| !s.is_empty())
            })
    }
}

pub(super) fn normalize_effect(props: &Properties) -> Value {
    let mut effect = props.clone();
    let name = effect["type"]
        .text()
        .unwrap_or_default()
        .trim()
        .to_lowercase()
        .replace('_', "-");
    let kind = match name.as_str() {
        "pixelation" => "pixelate",
        "motionblur" => "motion-blur",
        "color-adjust" | "coloradjust" => "color",
        "film-grain" | "noise" => "grain",
        "displace" => "displacement",
        "fish-eye" => "fisheye",
        "3d-glasses" | "stereo" => "anaglyph",
        "glitching" => "glitch",
        "posterise" => "posterize",
        other => other,
    };
    effect.insert("type".into(), Value::String(kind.into()));
    for (alias, key) in [
        ("pixel-size", "pixelSize"),
        ("block-size", "blockSize"),
        ("rgb-split", "rgbSplit"),
        ("eye-separation", "eyeSeparation"),
        ("color-adjustment", "adjustment"),
    ] {
        if !effect.contains_key(key)
            && let Some(v) = effect.get(alias)
        {
            effect.insert(key.into(), v.clone());
        }
    }
    for (key, lo, hi) in [
        ("amount", 0., 1.),
        ("strength", 0., 1.),
        ("radius", 0., 10000.),
        ("pixelSize", 1., 4096.),
        ("pixel-size", 1., 4096.),
        ("eyeSeparation", -1., 1.),
        ("separation", -1., 1.),
    ] {
        if let Some(value) = effect.get_mut(key) {
            *value = Value::Number(value.number().unwrap_or_default().clamp(lo, hi));
        }
    }
    Value::Object(effect.into())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn numeric_alias_precedence_and_color_effect_ranges() {
        let props = Properties::from([
            ("anchorX".into(), Value::String(" 1.5 ".into())),
            ("anchor-x".into(), Value::Number(2.)),
            ("opacity".into(), Value::Bool(false)),
            ("strokeDashArray".into(), Value::String("2 -3, 4.5".into())),
            (
                "effects".into(),
                Value::Array(
                    [Value::Object(
                        Properties::from([
                            ("type".into(), Value::String(" Photo_Effect ".into())),
                            ("amount".into(), Value::Number(2.)),
                            ("pixel-size".into(), Value::Number(-1.)),
                        ])
                        .into(),
                    )]
                    .into(),
                ),
            ),
        ]);
        let p = Props(&props);
        let transform = Transform::new(p);
        assert_eq!(
            (transform.anchor_x, transform.opacity, transform.scale),
            (1.5, 0., 1.)
        );
        assert_eq!(p.dashes(), [2., 4.5]);
        let e = normalize_effect(p.effects().next().unwrap());
        let effect = e.object().unwrap();
        assert_eq!(effect["type"].text(), Some("photo-effect"));
        assert_eq!(effect["amount"], Value::Number(1.));
        assert_eq!(effect["pixelSize"], Value::Number(1.));
    }
}
