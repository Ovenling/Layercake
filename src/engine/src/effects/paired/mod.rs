//! Two-scene transitions operate on premultiplied pixels. Keep f32
//! arithmetic, sampling and style numbers in sync with paired_transition.glsl.
mod graphic;
mod kernel;
mod material;
mod math;
mod optics;
mod spatial;

use super::{Image, Options, Rgba as Color, Target, clamp, fract, hash, mix, smooth};
use crate::scene::value::Value;
use math::*;
use std::f32::consts::PI;

#[expect(
    clippy::approx_constant,
    reason = "match the six decimal places in both transition shaders"
)]
const HALF_DIAGONAL: f32 = 0.707107;

// Declaration order is the shader ABI. Keep the Lua spelling next to the tag.
macro_rules! styles {
    ($($variant:ident => $name:literal),+ $(,)?) => {
        #[derive(Clone,Copy,PartialEq,Eq,PartialOrd,Ord,Debug)]
        #[repr(i32)]
        enum Style { $($variant),+ }
        fn style(name:&str)->Option<Style> {
            match name { $($name=>Some(Style::$variant),)+ _=>None }
        }
        #[cfg(test)]
        const ALL:&[&str]=&[$($name),+];
    };
}
styles! {
    Ink => "ink",
    Ripple => "ripple",
    Aperture => "aperture",
    Voronoi => "voronoi",
    Contour => "contour",
    Dots => "dots",
    Noise => "noise",
    Luma => "luma",
    Wind => "wind",
    GridFlip => "grid_flip",
    PageCurl => "page_curl",
    Glitch => "glitch",
    Shatter => "shatter",
    Sand => "sand",
    Ribbons => "ribbons",
    Weave => "weave",
    Zipper => "zipper",
    Brush => "brush",
    Cube => "cube",
    Tear => "tear",
    Curtain => "curtain",
    Frost => "frost",
    Waterline => "waterline",
    Crt => "crt",
    Shuffle => "shuffle",
    FilmStrip => "film_strip",
    Jigsaw => "jigsaw",
    Pinwheel => "pinwheel",
    Accordion => "accordion",
    Raindrop => "raindrop",
    Smoke => "smoke",
    CrossZoom => "cross_zoom",
    Scanline => "scanline",
    HexFlip => "hex_flip",
    Roller => "roller",
    BurnAway => "burn_away",
    Lightning => "lightning",
    Radar => "radar",
    Shred => "shred",
    Chevron => "chevron",
    Liquid => "liquid",
    Halftone => "halftone",
    Petals => "petals",
    ShutterDive => "shutter_dive",
    FramePullback => "frame_pullback",
    WhipPan => "whip_pan",
    LensFocus => "lens_focus",
    ChromeSweep => "chrome_sweep",
    PrismPanels => "prism_panels",
    SatinCurtain => "satin_curtain",
    MirrorShards => "mirror_shards",
    TriangleTunnel => "triangle_tunnel",
    BlinkCut => "blink_cut",
    RibbonThread => "ribbon_thread",
    SlashSplit => "slash_split",
    PaperBloom => "paper_bloom",
    FlutedWipe => "fluted_wipe",
    PanelCascade => "panel_cascade",
    CrossPush => "cross_push",
    StepWipe => "step_wipe",
    TailLightWipe => "tail_light_wipe",
    TunnelRush => "tunnel_rush",
    MagentaFlame => "magenta_flame",
}

pub(super) struct Paired {
    style: Style,
    pub(super) progress: f32,
    edge_smoothness: f32,
    direction: i32,
    center_x: f32,
    center_y: f32,
    cell_size: f32,
    angle: f32,
    seed: i32,
    frequency: f32,
    intensity: f32,
    reverse: bool,
    columns: i32,
    rows: i32,
    blade_count: i32,
    curl_radius: f32,
    paper: bool,
    paper_color: Color,
    paper_shadow: f32,
    paper_thickness: f32,
    paper_translucency: f32,
    stagger: f32,
    perspective: f32,
    roughness: f32,
    glow: f32,
    border_width: f32,
    tab_size: f32,
    material_color: Color,
}

impl Paired {
    pub fn parse(o: Options) -> Option<Self> {
        use Style::*;
        let style = style(o.text("style", ""))?;
        let paper = o.boolean("paper")?;
        if paper && style != PageCurl {
            return None;
        }
        let direction = match style {
            PageCurl => match o.text("corner", "bottom_right") {
                "top_left" => 0,
                "top_right" => 1,
                "bottom_left" => 2,
                "bottom_right" => 3,
                _ => return None,
            },
            Waterline | FilmStrip | Roller => o.direction("up")?,
            Scanline | Shred | SatinCurtain | PanelCascade => o.direction("down")?,
            _ => o.direction("right")?,
        };
        let columns = if style == MirrorShards {
            o.integer("columns", 8, 3, 24)?
        } else {
            o.integer("columns", 8, 1, 64)?
        };
        let material_color = match (style, o.get("color")) {
            (
                SatinCurtain | PaperBloom | TailLightWipe | TunnelRush | MagentaFlame,
                Some(value),
            ) => Color::parse(value.text()?)?,
            (PaperBloom, _) => Color::rgb(0xff, 0xe7, 0xcb),
            (TailLightWipe, _) => Color::rgb(0xff, 0x55, 0x9e),
            (TunnelRush, _) => Color::rgb(0xff, 0x72, 0xd0),
            (MagentaFlame, _) => Color::rgb(0xf5, 0x2b, 0x85),
            _ => Color::rgb(0xe7, 0x35, 0x78),
        };
        // Both spellings are in existing compositions. Canonical keys win.
        let paper_value = |key: &str, alias: &str| o.get(key).or_else(|| o.get(alias));
        let paper_color = match paper_value("paper-color", "paper_color") {
            Some(v) => Color::parse(v.text()?)?,
            None => Color::rgb(255, 255, 255),
        };
        let paper_number = |key, alias, default, limit| {
            let n = match paper_value(key, alias) {
                Some(Value::Number(v)) => *v,
                None => default,
                _ => return None,
            };
            (0.0..=limit).contains(&n).then_some(n as f32)
        };
        Some(Self {
            style,
            direction,
            columns,
            paper,
            paper_color,
            material_color,
            progress: o.scalar("progress", 0., 0., 1.)?,
            edge_smoothness: o.scalar("edge-smoothness", 0.3, 0., 1.)?,
            center_x: o.scalar("center-x", 0.5, 0., 1.)?,
            center_y: o.scalar("center-y", 0.5, 0., 1.)?,
            cell_size: o.scalar("cell-size", 0.12, 0.01, 1.)?,
            angle: o.angle()?,
            seed: o.integer("seed", 1, 0, 65535)?,
            frequency: o.scalar("frequency", 8., 1., 80.)?,
            intensity: o.scalar("intensity", 1., 0., 2.)?,
            reverse: o.boolean("reverse")?,
            rows: o.integer("rows", 6, 1, 64)?,
            blade_count: o.integer("blade-count", 6, 3, 12)?,
            curl_radius: o.scalar("curl-radius", 0.12, 0.01, 0.5)?,
            paper_shadow: paper_number("paper-shadow", "paper_shadow", 0.35, 1.)?,
            paper_thickness: paper_number("paper-thickness", "paper_thickness", 0.002, 0.02)?,
            paper_translucency: paper_number(
                "paper-translucency",
                "paper_translucency",
                0.025,
                1.,
            )?,
            stagger: o.scalar("stagger", 0.35, 0., 0.8)?,
            perspective: o.scalar("perspective", 0.6, 0., 1.)?,
            roughness: o.scalar("roughness", 0.5, 0., 1.)?,
            glow: o.scalar("glow", 1., 0., 2.)?,
            border_width: o.scalar("border-width", 0.06, 0., 0.2)?,
            tab_size: o.scalar("tab-size", 0.18, 0., 0.3)?,
        })
    }

    // The farthest point of each clipped Voronoi cell lies on a vertex.
    // Intersect bisectors in f64 while preserving the f32 sites seen by GLSL.
    fn ink_radius(&self, aspect: f32) -> f32 {
        let sites: [(f64, f64); 5] = std::array::from_fn(|i| {
            if i == 0 {
                ((self.center_x * aspect) as f64, self.center_y as f64)
            } else {
                (
                    (hash(i as f32, 7., self.seed) * aspect) as f64,
                    hash(i as f32, 19., self.seed) as f64,
                )
            }
        });
        let width = aspect as f64;
        let mut maximum = 0_f64;
        let mut consider = |x: f64, y: f64| {
            if !(0.0..=width).contains(&x) || !(0.0..=1.).contains(&y) {
                return;
            }
            let nearest = sites
                .iter()
                .map(|&(u, v)| (x - u) * (x - u) + (y - v) * (y - v))
                .fold(f64::INFINITY, f64::min);
            maximum = maximum.max(nearest);
        };
        for x in [0., width] {
            for y in [0., 1.] {
                consider(x, y);
            }
        }
        for (i, &(x, y)) in sites.iter().enumerate() {
            let bisector =
                |(u, v): (f64, f64)| (u - x, v - y, (u * u + v * v - x * x - y * y) * 0.5);
            for (j, &second) in sites.iter().enumerate().skip(i + 1) {
                let (dx, dy, c) = bisector(second);
                if dy.abs() > 1e-12 {
                    consider(0., c / dy);
                    consider(width, (c - dx * width) / dy);
                }
                if dx.abs() > 1e-12 {
                    consider(c / dx, 0.);
                    consider((c - dy) / dx, 1.);
                }
                for &third in &sites[j + 1..] {
                    let (ex, ey, d) = bisector(third);
                    let det = dx * ey - dy * ex;
                    if det.abs() > 1e-12 {
                        consider((c * ey - dy * d) / det, (dx * d - c * ex) / det);
                    }
                }
            }
        }
        // Round the coverage radius outward by one positive f32 unit.
        f32::from_bits((maximum.sqrt() as f32).to_bits() + 1)
    }
}

struct Kernel<'a> {
    from: Image<'a>,
    to: Image<'a>,
    options: &'a Paired,
    aspect: f32,
    farthest: f32,
    feather: f32,
    ink_radius: f32,
    center: Point,
}

impl<'a> Kernel<'a> {
    fn new(from: Image<'a>, to: Image<'a>, o: &'a Paired) -> Self {
        let aspect = from.width() as f32 / from.height() as f32;
        let center = pt(o.center_x * aspect, o.center_y);
        let farthest = length(pt(
            center.x.max(aspect - center.x),
            center.y.max(1. - center.y),
        ));
        let feather = mix(0.001, 0.18, o.edge_smoothness * o.edge_smoothness);
        let ink_radius = if o.style == Style::Ink {
            o.ink_radius(aspect)
        } else {
            1.
        };
        Self {
            from,
            to,
            options: o,
            aspect,
            center,
            farthest,
            feather,
            ink_radius,
        }
    }
}

pub(in crate::effects) fn paired_transition(
    a: Image,
    b: Image,
    mut out: Target,
    options: &Paired,
) -> bool {
    if !out.accepts(a)
        || !b.valid()
        || !a.same_size(b)
        || !(0..4).contains(&options.direction)
        || options.columns < 1
    {
        return false;
    }
    let kernel = Kernel::new(a, b, options);
    let (w, h) = (a.width() as f32, a.height() as f32);
    out.draw(|x, y| {
        kernel
            .pixel(pt((x as f32 + 0.5) / w, (y as f32 + 0.5) / h))
            .premultiplied()
    });
    true
}

// Shared layout for the paired composition pass. Both the shader
// and the CPU loop derive ink coverage from the same unclipped sites.
#[derive(Default)]
struct CaptureUniforms {
    transition: [[f32; 4]; 5],
    border: [f32; 2],
    material: Color,
    paper: [f32; 4],
}

impl Paired {
    fn capture_uniforms(&self, width: u32, height: u32) -> CaptureUniforms {
        let first = if self.style == Style::Ink {
            self.ink_radius(width as f32 / height.max(1) as f32)
        } else {
            self.columns as f32
        };
        let transition = [
            [
                self.style as i32 as f32,
                self.progress,
                self.edge_smoothness,
                self.direction as f32,
            ],
            [self.center_x, self.center_y, self.cell_size, self.angle],
            [
                self.seed as f32,
                self.frequency,
                self.intensity,
                f32::from(self.reverse),
            ],
            [
                first,
                self.rows as f32,
                self.blade_count as f32,
                self.curl_radius,
            ],
            [self.stagger, self.perspective, self.roughness, self.glow],
        ];
        let material = if self.style == Style::PageCurl {
            self.paper_color
        } else {
            self.material_color
        };
        let paper = [
            f32::from(self.paper),
            self.paper_shadow,
            self.paper_thickness,
            self.paper_translucency,
        ];
        CaptureUniforms {
            transition,
            border: [self.border_width, self.tab_size],
            material,
            paper,
        }
    }
}

pub(crate) fn blend_params(
    blend: i32,
    matte: bool,
    mode: i32,
    pair: Option<&serde_json::Value>,
    w: u32,
    h: u32,
) -> serde_json::Value {
    let blend_parameters = [blend as f32, mode as f32, 0., f32::from(matte)];
    let u = pair
        .filter(|_| blend == 15)
        .map(Value::from_json)
        .as_ref()
        .and_then(Value::object)
        .and_then(|fields| Paired::parse(Options(fields)))
        .map(|p| p.capture_uniforms(w, h))
        .unwrap_or_default();
    let [a, b, c, d, e] = u.transition;
    let color = u.material;
    serde_json::json!({"parameters":blend_parameters,"transitionA":a,"transitionB":b,"transitionC":c,"transitionD":d,
        "transitionE":e,"transitionF":u.border,"materialColor":[color.r,color.g,color.b,color.a],
        "paperParameters":u.paper,"canvasSize":[w,h]})
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::scene::value::Properties;
    fn options(name: &str, extra: &[(&str, Value)]) -> Option<Paired> {
        let mut values = Properties::from([("style".into(), Value::String(name.into()))]);
        values.extend(extra.iter().map(|(k, v)| ((*k).into(), v.clone())));
        Paired::parse(Options(&values))
    }

    #[test]
    fn all_styles_render_partial_alpha_and_preserve_padding() {
        let a = [0xff00c080, 0x807f0066, 0, 42, 0, 0x30201000, 0xff00ff00, 43];
        let b = [
            0xff102030, 0x70703010, 0xffffffff, 44, 0x30303030, 0, 0xff507080, 45,
        ];
        let source = Image::pixels(&a, 3, 2, 4);
        let next = Image::pixels(&b, 3, 2, 4);
        assert!(source.same_size(next));
        assert_eq!(ALL.len(), 63);
        for (index, name) in ALL.iter().enumerate() {
            let o = options(name, &[("progress", Value::Number(0.438))]).unwrap();
            let pair = serde_json::json!({"style":name, "progress":0.438});
            let settings = blend_params(15, true, 2, Some(&pair), 3, 2);
            assert_eq!(settings["transitionA"][0], index as f32);
            assert_eq!(settings["parameters"], serde_json::json!([15., 2., 0., 1.]));
            let mut dst = [0x12345678; 8];
            assert!(paired_transition(
                source,
                next,
                Target::pixels(&mut dst, 3, 2, 4),
                &o
            ));
            for row in dst.chunks_exact(4) {
                assert_eq!(row[3], 0x12345678);
                for &pixel in &row[..3] {
                    let [a, r, g, b] = pixel.to_be_bytes();
                    assert!(r <= a && g <= a && b <= a, "{name}");
                }
            }
        }
    }

    #[test]
    fn invalid_pairs_and_paper_aliases() {
        assert!(options("bad", &[]).is_none());
        assert!(options("ink", &[("paper", Value::Bool(true))]).is_none());
        assert!(options("mirror_shards", &[("columns", Value::Number(2.))]).is_none());
        assert!(options("page_curl", &[("paper_color", Value::String("bad".into()))]).is_none());
        let page = options(
            "page_curl",
            &[
                ("paper_thickness", Value::Number(0.01)),
                ("paper_shadow", Value::Number(0.1)),
                ("paper-shadow", Value::Number(0.8)),
                ("angle", Value::Number(540.)),
            ],
        )
        .unwrap();
        assert_eq!(page.paper_thickness, 0.01);
        assert_eq!(page.paper_shadow, 0.8);
        assert_eq!(page.angle, -180.);
        assert_eq!(page.direction, 3);
    }

    #[test]
    fn whip_pan_averages_subpixel_coverage() {
        let o = options(
            "whip_pan",
            &[
                ("progress", Value::Number(0.5)),
                ("direction", Value::String("up".into())),
                ("intensity", Value::Number(0.725)),
            ],
        )
        .unwrap();
        let a = [0; 79];
        let b: [u32; 79] = std::array::from_fn(|x| {
            let alpha = (4 * x + 31) % 256;
            let mul = |v: usize| (((v % 256) * alpha + 127) / 255) as u8;
            u32::from_be_bytes([alpha as u8, mul(255 - x * 3), 0, mul(73 * x)])
        });
        let mut out = [0; 79];
        assert!(paired_transition(
            Image::pixels(&a, 79, 1, 79),
            Image::pixels(&b, 79, 1, 79),
            Target::pixels(&mut out, 79, 1, 79),
            &o
        ));
        #[cfg(target_arch = "x86_64")]
        assert_eq!(out[57] & 255, 1);
    }
}
