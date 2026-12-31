//! Pass and uniform layout used by the GPU filter chain. Validation
//! and packing share this decoder so a supported effect always has a recipe.
use super::super::{Options, Rgba, normalize, transition::Transition};
use crate::scene::value::Value;
use serde_json::{Value as Json, json};

#[derive(Clone, Copy, Debug, PartialEq)]
#[repr(i32)]
enum Kind {
    Blur = 2,
    Glow = 3,
    Color = 4,
    Motion = 5,
    Displacement = 6,
    Grain = 7,
    Pixelate = 10,
    Fisheye = 11,
    Anaglyph = 12,
    Vignette = 15,
    Sharpen = 16,
    Glitch = 18,
    RadialBlur = 19,
    ZoomBlur = 20,
    Ripple = 21,
    Swirl = 22,
    Flare = 25,
    Crt = 27,
    Edges = 29,
    Invert = 33,
    DropShadow = 37,
    Emboss = 47,
    Dilate = 49,
    Erode = 50,
    InnerShadow = 51,
    Diagonal = 60,
    Iris = 61,
    Radial = 62,
    Blinds = 63,
    Gradient = 64,
    Transition = 70,
}

struct Effect<'a> {
    kind: Kind,
    options: Options<'a>,
    transition: Option<Transition>,
}

fn within(o: Options, keys: &[&str], limit: f64) -> bool {
    keys.iter().all(|k| {
        o.get(k)
            .and_then(Value::number)
            .is_none_or(|v| v.abs() <= limit)
    })
}
impl<'a> Effect<'a> {
    fn parse(o: Options<'a>) -> Option<Self> {
        use Kind::*;
        let mut transition = None;
        let kind = match normalize(o.text("type", "")).as_ref() {
            "blur" => Blur,
            "glow" => Glow,
            "color" | "color-adjust" => Color,
            "motion-blur" | "motionblur" => Motion,
            "displacement" => Displacement,
            "grain" => Grain,
            "pixelate" => Pixelate,
            "fisheye" => Fisheye,
            "anaglyph" => Anaglyph,
            "vignette" => Vignette,
            "sharpen" => Sharpen,
            "glitch" => Glitch,
            "radial-blur" => RadialBlur,
            "zoom-blur" => ZoomBlur,
            "ripple" => Ripple,
            "swirl" => Swirl,
            "lens-flare" => Flare,
            "crt" => Crt,
            "edge-detect" => Edges,
            "invert" => Invert,
            "drop-shadow" => DropShadow,
            "emboss" => Emboss,
            "alpha-dilate" => Dilate,
            "alpha-erode" => Erode,
            "inner-shadow" => InnerShadow,
            "clip-diagonal" => Diagonal,
            "clip-iris" => Iris,
            "clip-radial" => Radial,
            "clip-blinds" => Blinds,
            "clip-gradient" => Gradient,
            "scene-transition" => {
                transition = Some(super::super::transition::Transition::parse(o)?);
                Transition
            }
            // The native sketch preset has historically used the blur
            // fallback when it reaches the general effect chain.
            "sketch" if extended(o) => Blur,
            _ => return None,
        };
        let valid = match kind {
            Blur => within(o, &["radius"], f64::MAX),
            Glow => {
                within(o, &["radius", "strength"], f64::MAX)
                    && (0.0..=1.).contains(&o.number("strength", 1.))
                    && Rgba::parse(o.text("color", "#ffffff")).is_some()
            }
            Color => {
                within(o,&["brightness","contrast","saturation","hue"],1e6)
                // More negative hues rely on the software path's wrapping.
                && o.number("hue",0.) >= -360.
            }
            Motion | Displacement | Grain => {
                within(o, &["x", "y", "frequency", "phase", "amount"], 1e4)
            }
            Diagonal | Iris | Radial | Blinds | Gradient => {
                within(o, &["progress", "count", "softness"], f64::MAX)
            }
            Transition => true,
            _ => extended(o),
        };
        valid.then_some(Self {
            kind,
            options: o,
            transition,
        })
    }

    fn stage(self) -> Json {
        use Kind::*;
        let o = self.options;
        let n = |key, default| o.number(key, default) as f32;
        let mut s = json!({"mode": self.kind as i32, "radius": 0.});
        let tint = |default| {
            let c = o.named("color", default);
            json!([c.r, c.g, c.b, c.a])
        };
        let parameters = match self.kind {
            Transition => {
                if let Some(t) = self.transition {
                    let [params, adjustment, detail] = t.uniforms();
                    s["parameters"] = json!(params);
                    s["adjustment"] = json!(adjustment);
                    s["params0"] = json!(detail);
                }
                return s;
            }
            Diagonal | Iris | Radial | Blinds | Gradient => {
                let (secondary, tertiary) = match self.kind {
                    Diagonal => (
                        match o.text("corner", "top_left") {
                            "top_right" => 1.,
                            "bottom_left" => 2.,
                            "bottom_right" => 3.,
                            _ => 0.,
                        },
                        0.,
                    ),
                    Blinds => (
                        o.int("count", 8) as f32,
                        f32::from(o.text("axis", "") == "horizontal"),
                    ),
                    Gradient => (
                        n("softness", 0.18),
                        o.direction("right").unwrap_or_default() as f32,
                    ),
                    _ => (0., 0.),
                };
                [n("progress", 0.), secondary, tertiary, 0.]
            }
            Color => {
                s["adjustment"] = json!([
                    n("brightness", 0.),
                    n("contrast", 1.),
                    n("saturation", 1.),
                    n("hue", 0.),
                ]);
                return s;
            }
            Motion | Displacement => {
                let third = if self.kind == Motion {
                    o.int("samples", 8).max(1) as f32
                } else {
                    n("frequency", 0.025)
                };
                [n("x", 0.), n("y", 0.), third, n("phase", 0.)]
            }
            Grain => {
                // Every signed 32-bit seed survives transport as two exact
                // 16-bit integers even on the float-only shader path.
                let seed = o.int("seed", 0) as u32;
                [
                    o.unit("amount", 0.) as f32,
                    (seed & 0xffff) as f32,
                    (seed >> 16) as f32,
                    0.,
                ]
            }
            Pixelate => [
                n("pixelSize", o.number("pixel-size", 8.)).clamp(1., 4096.),
                0.,
                0.,
                0.,
            ],
            Fisheye => [n("strength", 0.5), 0., 0., 0.],
            Anaglyph => [n("eyeSeparation", o.number("separation", 0.01)), 0., 0., 0.],
            Vignette => [n("radius", 0.65), n("softness", 0.35), n("opacity", 1.), 0.],
            Sharpen => [o.unit("amount", 0.5) as f32, 0., 0., 0.],
            Glitch => [
                n("amount", 0.02),
                n("blockSize", 16.).max(1.),
                n("seed", 0.),
                n("rgbSplit", 0.005),
            ],
            RadialBlur | ZoomBlur => [
                n("amount", 0.08),
                o.int("samples", 16).clamp(2, 32) as f32,
                0.,
                0.,
            ],
            Ripple => [n("amount", 0.02), n("frequency", 24.), n("phase", 0.), 0.],
            Swirl => [n("amount", 0.5), 0., 0., n("radius", 0.5).max(0.001)],
            Flare => [
                n("radius", 16.).clamp(0., 256.),
                n("strength", 0.5),
                n("threshold", 0.7),
                n("angle", 0.),
            ],
            Invert => [n("amount", 1.), 0., 0., 0.],
            DropShadow => [n("x", 4.), n("y", 4.), n("radius", 6.), n("opacity", 0.7)],
            Emboss => [12., n("amount", 0.7), n("angle", 0.7), 0.],
            Crt => [
                n("curvature", 0.12),
                n("scanlines", 0.6),
                n("vignette", 0.35),
                0.,
            ],
            Edges => [n("amount", 1.), n("threshold", 0.2), 0., 0.],
            Dilate | Erode | InnerShadow => {
                [n("radius", 2.), n("x", 2.), n("y", 2.), n("opacity", 0.7)]
            }
            Blur | Glow => {
                s["radius"] = o
                    .number("radius", if self.kind == Glow { 12. } else { 0. })
                    .max(0.)
                    .into();
                s["strength"] = o.number("strength", 1.).into();
                s["tint"] = tint("#ffffff");
                return s;
            }
        };
        s["parameters"] = json!(parameters);
        if matches!(self.kind, RadialBlur | ZoomBlur | Ripple | Swirl | Flare) {
            s["adjustment"] = json!([n("center-x", 0.5), n("center-y", 0.5), 0., 0.]);
        }
        if matches!(
            self.kind,
            Vignette | DropShadow | Dilate | Erode | InnerShadow
        ) {
            s["tint"] = tint("#000000");
        }
        s
    }
}

fn extended(o: Options) -> bool {
    within(
        o,
        &[
            "amount",
            "strength",
            "radius",
            "pixelSize",
            "pixel-size",
            "depth",
            "zoom",
            "twist",
            "eyeSeparation",
            "separation",
            "angle",
            "softness",
            "opacity",
            "levels",
            "blockSize",
            "rgbSplit",
        ],
        f64::MAX,
    )
}

/// Turn a validated effect into a shader pass. The same limits and aliases
/// apply to a filter on a leaf or a nested capture.
pub(crate) fn filter(item: &Json) -> Option<Json> {
    let options = Value::from_json(item);
    Effect::parse(Options(options.object()?)).map(Effect::stage)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::scene::value::Properties;

    fn stage(name: &str, key: &str, value: Value) -> Option<Json> {
        let fields = Properties::from([
            ("type".into(), Value::String(name.into())),
            (key.into(), value),
        ]);
        Effect::parse(Options(&fields)).map(Effect::stage)
    }

    #[test]
    fn glow_emits_an_argb_tint_as_rgba_channels() {
        let glow = filter(&json!({"type":"glow", "color":"#8000ff00", "radius":-1})).unwrap();
        assert_eq!(glow["tint"], json!([0., 1., 0., 128.0_f32 / 255.]));
        assert_eq!(glow["radius"], 0.);
        assert_eq!(glow["strength"], 1.);
        assert_eq!(glow["mode"], 3);
    }

    #[test]
    fn unsupported_inputs_retain_the_software_route() {
        for (name, key, num) in [
            ("color_adjust", "hue", -360.01),
            ("grain", "amount", f64::NAN),
            ("motionblur", "x", 10_001.),
            ("zoom_blur", "strength", f64::INFINITY),
            ("clip-iris", "progress", f64::NEG_INFINITY),
            ("glow", "strength", 1.01),
        ] {
            assert!(stage(name, key, Value::Number(num)).is_none(), "{name}");
        }
        assert!(stage("glow", "color", Value::String("invalid".into())).is_none());
        assert!(stage("scene-transition", "style", Value::String("unknown".into())).is_none());
        assert_eq!(
            stage("COLOR_ADJUST", "hue", Value::Number(-360.)).unwrap()["mode"],
            4
        );
    }

    #[test]
    fn alternate_names_and_bounds_are_applied_before_packing() {
        let parameter = |effect, key, value| {
            let stage = stage(effect, key, Value::Number(value)).unwrap();
            let vector: [f32; 4] = serde_json::from_value(stage["parameters"].clone()).unwrap();
            (stage["mode"].as_i64().unwrap(), vector)
        };
        assert_eq!(
            parameter("pixelate", "pixel-size", 5000.),
            (10, [4096., 0., 0., 0.])
        );
        assert_eq!(
            parameter("Zoom_Blur", "samples", 99.),
            (20, [0.08, 32., 0., 0.])
        );
        assert_eq!(
            parameter("motionblur", "samples", 0.),
            (5, [0., 0., 1., 0.])
        );
        assert_eq!(
            parameter("grain", "seed", -1.),
            (7, [0., 65535., 65535., 0.])
        );
    }
}
