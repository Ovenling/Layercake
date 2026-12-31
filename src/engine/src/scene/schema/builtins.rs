//! Ordered property groups define alias precedence and inspector metadata.
use super::{Impact, Kind, Spec};
use Impact::*;
use Kind::*;

const fn property(
    id: u16,
    name: &'static str,
    key: &'static str,
    kind: Kind,
    impact: Impact,
) -> Spec {
    Spec {
        id,
        name,
        key,
        kind,
        impact,
    }
}

macro_rules! primitives {
    ($($name:ident => [$($group:ident),*]),+ $(,)?) => {
        #[derive(Debug, Copy, Clone, PartialEq, Eq)]
        pub(in crate::scene) enum Primitive { $($name,)+ }

        impl Primitive {
            pub(in crate::scene) fn named(name:&str)->Option<Self>{
                match name { $(stringify!($name)=>Some(Self::$name),)+ _=>Option::None }
            }
            #[cfg(test)]
            pub(super) const ALL: &'static [(Self, &'static str)] = &[$((Self::$name, stringify!($name)),)+];
            pub(super) fn groups(self)->&'static [&'static [Spec]]{
                match self { $(Self::$name=>&[$($group),*],)+ }
            }
        }
    }
}

primitives! {
    Scene => [],
    Group => [GROUP, GEOMETRY, TRANSFORMS],
    Rectangle => [RECTANGLE, GEOMETRY, SHAPE_PAINT, TRANSFORMS],
    Text => [TEXT, GEOMETRY, TYPOGRAPHY, TRANSFORMS],
    Image => [IMAGE, GEOMETRY, TRANSFORMS],
    Video => [VIDEO, GEOMETRY, TRANSFORMS],
    Audio => [AUDIO],
    Ellipse => [GEOMETRY, SHAPE_PAINT, TRANSFORMS],
    Path => [PATH, GEOMETRY, SHAPE_PAINT, TRANSFORMS],
    Clip => [GEOMETRY, TRANSFORMS],
    Mask => [MASK, GEOMETRY, TRANSFORMS],
    Shader => [SHADER, GEOMETRY, TRANSFORMS],
    RichText => [GEOMETRY, TYPOGRAPHY, TRANSFORMS],
    Polygon => [POLYGON, GEOMETRY, SHAPE_PAINT, TRANSFORMS],
    Star => [STAR, GEOMETRY, SHAPE_PAINT, TRANSFORMS],
    Boolean => [BOOLEAN, GEOMETRY, SHAPE_PAINT, TRANSFORMS],
    TextPath => [TEXT_PATH, GEOMETRY, TYPOGRAPHY, TRANSFORMS],
    Scene3D => [GEOMETRY, TRANSFORMS],
}

const GEOMETRY: &[Spec] = &[
    property(1, "x", "x", Number, Layout),
    property(2, "y", "y", Number, Layout),
    property(3, "width", "width", Number, Layout),
    property(4, "height", "height", Number, Layout),
];

const TRANSFORMS: &[Spec] = &[
    property(9, "opacity", "opacity", Number, Paint),
    property(31, "anchorX", "anchor-x", Number, Paint),
    property(32, "anchorY", "anchor-y", Number, Paint),
    property(33, "scale", "scale", Number, Paint),
    property(34, "scaleX", "scale-x", Number, Paint),
    property(35, "scaleY", "scale-y", Number, Paint),
    property(36, "rotation", "rotation", Number, Paint),
    property(37, "skewX", "skew-x", Number, Paint),
    property(38, "skewY", "skew-y", Number, Paint),
    property(39, "zIndex", "z-index", Number, Paint),
    property(62, "layerId", "layer-id", String, Paint),
    property(40, "blendMode", "blend-mode", String, Paint),
    property(41, "trackMatte", "track-matte", String, Paint),
    property(42, "matteMode", "matte-mode", String, Paint),
    property(43, "matteVisible", "matte-visible", Number, Paint),
];

const SHAPE_PAINT: &[Spec] = &[
    property(6, "fill", "fill", Color, Paint),
    property(24, "gradient", "gradient", String, Paint),
    property(63, "stroke", "stroke", Color, Paint),
    property(64, "strokeWidth", "stroke-width", Number, Paint),
    property(65, "strokeCap", "stroke-cap", String, Paint),
    property(66, "strokeJoin", "stroke-join", String, Paint),
    property(67, "strokeDashArray", "stroke-dash-array", String, Paint),
    property(68, "strokeDashOffset", "stroke-dash-offset", Number, Paint),
    property(69, "trimStart", "trim-start", Number, Paint),
    property(70, "trimEnd", "trim-end", Number, Paint),
    property(71, "trimOffset", "trim-offset", Number, Paint),
    property(72, "gradientStartX", "gradient-start-x", Number, Paint),
    property(73, "gradientStartY", "gradient-start-y", Number, Paint),
    property(74, "gradientEndX", "gradient-end-x", Number, Paint),
    property(75, "gradientEndY", "gradient-end-y", Number, Paint),
    property(76, "gradientCenterX", "gradient-center-x", Number, Paint),
    property(77, "gradientCenterY", "gradient-center-y", Number, Paint),
    property(78, "gradientRadius", "gradient-radius", Number, Paint),
    property(25, "shadowColor", "shadow-color", Color, Paint),
    property(26, "shadowBlur", "shadow-blur", Number, Paint),
    property(27, "shadowOffsetX", "shadow-offset-x", Number, Paint),
    property(28, "shadowOffsetY", "shadow-offset-y", Number, Paint),
];

const TYPOGRAPHY: &[Spec] = &[
    property(10, "text", "text", String, Paint),
    property(11, "color", "color", Color, Paint),
    property(91, "fontFamily", "font-family", String, Paint),
    property(30, "fontSize", "font-size", Number, Paint),
    property(92, "fontWeight", "font-weight", Number, Paint),
    property(93, "fontStyle", "font-style", String, Paint),
    property(116, "fontLigatures", "font-ligatures", Number, Paint),
    property(94, "letterSpacing", "letter-spacing", Number, Paint),
    property(95, "lineHeight", "line-height", Number, Paint),
    property(96, "wrap", "wrap", String, Paint),
    property(97, "textAlign", "text-align", String, Paint),
    property(98, "verticalAlign", "vertical-align", String, Paint),
    property(114, "maxLines", "max-lines", Number, Paint),
    property(102, "selectorUnit", "selector-unit", String, Paint),
    property(122, "selector", "selector", Number, Paint),
    property(103, "selectorStart", "selector-start", Number, Paint),
    property(104, "selectorEnd", "selector-end", Number, Paint),
    property(105, "selectorOffset", "selector-offset", Number, Paint),
    property(
        106,
        "selectorSmoothness",
        "selector-smoothness",
        Number,
        Paint,
    ),
    property(107, "animateX", "animate-x", Number, Paint),
    property(108, "animateY", "animate-y", Number, Paint),
    property(109, "animateRotation", "animate-rotation", Number, Paint),
    property(110, "animateScale", "animate-scale", Number, Paint),
    property(111, "animateOpacity", "animate-opacity", Number, Paint),
    property(112, "animateTracking", "animate-tracking", Number, Paint),
    property(113, "animateColor", "animate-color", Color, Paint),
    property(
        123,
        "animateBackgroundColor",
        "animate-background-color",
        Color,
        Paint,
    ),
    property(
        124,
        "animateBackgroundRadius",
        "animate-background-radius",
        Number,
        Paint,
    ),
    property(
        125,
        "animateBackgroundPaddingX",
        "animate-background-padding-x",
        Number,
        Paint,
    ),
    property(
        126,
        "animateBackgroundPaddingY",
        "animate-background-padding-y",
        Number,
        Paint,
    ),
    property(
        127,
        "selectorBackgroundTransition",
        "selector-background-transition",
        String,
        Paint,
    ),
    property(
        128,
        "selectorBackgroundDuration",
        "selector-background-duration",
        Number,
        Paint,
    ),
];

const GROUP: &[Spec] = &[
    property(16, "layout", "layout", String, Layout),
    property(17, "flexDirection", "flex-direction", String, Layout),
    property(18, "justifyContent", "justify-content", String, Layout),
    property(19, "alignItems", "align-items", String, Layout),
    property(20, "gap", "gap", Number, Layout),
    property(21, "padding", "padding", Number, Layout),
    property(22, "gridColumns", "grid-columns", Number, Layout),
];

const RECTANGLE: &[Spec] = &[
    property(5, "radius", "radius", Number, Paint),
    property(7, "borderColor", "border-color", Color, Paint),
    property(8, "borderWidth", "border-width", Number, Paint),
];

const TEXT: &[Spec] = &[
    property(118, "backgroundColor", "background-color", Color, Paint),
    property(
        119,
        "backgroundPaddingX",
        "background-padding-x",
        Number,
        Paint,
    ),
    property(
        120,
        "backgroundPaddingY",
        "background-padding-y",
        Number,
        Paint,
    ),
    property(121, "backgroundRadius", "background-radius", Number, Paint),
];

const IMAGE: &[Spec] = &[property(12, "src", "src", String, Paint)];

const VIDEO: &[Spec] = &[
    property(117, "sourceTime", "source-time", Number, Paint),
    property(12, "src", "src", String, Paint),
    property(13, "startFrame", "start-frame", Number, Paint),
    property(14, "endFrame", "end-frame", Number, Paint),
];

const AUDIO: &[Spec] = &[
    property(12, "src", "src", String, None),
    property(13, "startFrame", "start-frame", Number, None),
    property(14, "endFrame", "end-frame", Number, None),
    property(15, "volume", "volume", Number, None),
];

const PATH: &[Spec] = &[property(23, "data", "path-data", String, Paint)];

const MASK: &[Spec] = &[
    property(115, "shape", "shape", String, Paint),
    property(23, "data", "path-data", String, Paint),
    property(5, "radius", "radius", Number, Paint),
    property(87, "mode", "mask-mode", String, Paint),
    property(88, "maskOpacity", "mask-opacity", Number, Paint),
    property(89, "feather", "mask-feather", Number, Paint),
    property(90, "expansion", "mask-expansion", Number, Paint),
];

const SHADER: &[Spec] = &[property(29, "source", "shader-source", String, Paint)];

const POLYGON: &[Spec] = &[
    property(79, "points", "points", Number, Paint),
    property(82, "radius", "radius", Number, Paint),
    property(80, "roundness", "roundness", Number, Paint),
    property(85, "shapeRotation", "shape-rotation", Number, Paint),
];

const STAR: &[Spec] = &[
    property(79, "points", "points", Number, Paint),
    property(81, "innerRadius", "inner-radius", Number, Paint),
    property(82, "outerRadius", "outer-radius", Number, Paint),
    property(83, "innerRoundness", "inner-roundness", Number, Paint),
    property(84, "outerRoundness", "outer-roundness", Number, Paint),
    property(85, "shapeRotation", "shape-rotation", Number, Paint),
];

const BOOLEAN: &[Spec] = &[property(86, "operation", "operation", String, Paint)];

const TEXT_PATH: &[Spec] = &[
    property(23, "data", "path-data", String, Paint),
    property(99, "pathOffset", "path-offset", Number, Paint),
    property(100, "pathSide", "path-side", String, Paint),
    property(101, "pathAlign", "path-align", String, Paint),
];
