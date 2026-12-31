//! Camera-space scene snapshots, imported models and material resources.
//! Geometry stays in local coordinates. Parent transforms and animation are
//! evaluated explicitly at the requested sample, never from a playback clock.
mod animation;
mod draw;
mod material;
mod mesh;
mod model;
mod retention;
use crate::{
    gpu::World,
    paint::{Frame, Raster, color},
};
use bytemuck::{Pod, Zeroable};
use glam::{EulerRot, Mat4, Quat, Vec2, Vec3, Vec4};
use material::{Image, Material};
use mesh::Mesh;
pub(crate) use retention::Cache;
use serde_json::Value as Json;
use std::{
    collections::HashMap,
    path::{Path, PathBuf},
    rc::Rc,
};
type Result<T> = std::result::Result<T, String>;

fn get<'a>(props: &'a Json, key: &str) -> &'a Json {
    props
        .get(key)
        .or_else(|| props.get(key.replace('-', "_")))
        .unwrap_or(&Json::Null)
}
fn number(props: &Json, key: &str, default: f32) -> Result<f32> {
    let value = get(props, key);
    if value.is_null() {
        return Ok(default);
    }
    let n = value.as_f64().unwrap_or(f64::NAN) as f32;
    if n.is_finite() {
        Ok(n)
    } else {
        Err(format!("Property '{key}' must be a finite number"))
    }
}
fn limited(props: &Json, key: &str, default: f32, min: f32, max: f32) -> Result<f32> {
    let n = number(props, key, default)?;
    if !(min..=max).contains(&n) {
        return Err(format!("Property '{key}' must be between {min} and {max}"));
    }
    Ok(n)
}
fn switch(props: &Json, key: &str, default: bool) -> Result<bool> {
    let value = get(props, key);
    if value.is_null() {
        Ok(default)
    } else {
        value
            .as_bool()
            .ok_or_else(|| format!("Property '{key}' must be boolean"))
    }
}
fn triple(props: &Json, key: &str, default: Vec3) -> Result<Vec3> {
    let v = get(props, key);
    if v.is_null() {
        return Ok(default);
    }
    if key == "scale" && v.is_number() {
        return Ok(Vec3::splat(number(props, key, 1.)?));
    }
    let xyz = if v.as_array().is_some_and(|a| a.len() == 3) {
        [&v[0], &v[1], &v[2]]
    } else {
        [&v["x"], &v["y"], &v["z"]]
    };
    let out = Vec3::from_array(xyz.map(|n| n.as_f64().unwrap_or(f64::NAN) as f32));
    if out.is_finite() {
        Ok(out)
    } else {
        Err(format!(
            "Property '{key}' must contain three finite coordinates"
        ))
    }
}
fn color_value(props: &Json, key: &str, default: &str) -> Result<Vec4> {
    let value = get(props, key);
    let text = if value.is_null() {
        default
    } else {
        value.as_str().unwrap_or_default()
    };
    color::parse(text)
        .map(|c| Vec4::from_array(color::floats(c)))
        .ok_or_else(|| format!("Property '{key}' must be a valid color"))
}
fn linear(c: Vec4) -> Vec4 {
    let [r, g, b, a] = c.to_array();
    let f = |v: f32| {
        if v <= 0.04045 {
            v / 12.92
        } else {
            ((v + 0.055) / 1.055).powf(2.4)
        }
    };
    Vec4::new(f(r), f(g), f(b), a)
}
fn rotation(v: Vec3) -> Quat {
    Quat::from_euler(
        EulerRot::YXZ,
        v.y.to_radians(),
        v.x.to_radians(),
        v.z.to_radians(),
    )
}
fn transform(p: &Json, camera: bool) -> Result<Mat4> {
    let pos = triple(p, "position", Vec3::ZERO)?;
    let scale = triple(p, "scale", Vec3::ONE)?;
    let mut orientation = rotation(triple(p, "rotation", Vec3::ZERO)?);
    if camera && !get(p, "look-at").is_null() {
        let delta = triple(p, "look-at", Vec3::ZERO)? - pos;
        orientation = Quat::from_euler(
            EulerRot::YXZ,
            (-delta.x).atan2(-delta.z),
            delta.y.atan2(delta.x.hypot(delta.z)),
            0.,
        );
    }
    Ok(Mat4::from_scale_rotation_translation(
        scale,
        orientation,
        pos,
    ))
}

#[derive(Clone, Copy)]
struct Placement {
    matrix: Mat4,
    opacity: f32,
    cast: bool,
    receive: bool,
}
impl Default for Placement {
    fn default() -> Self {
        Self {
            matrix: Mat4::IDENTITY,
            opacity: 1.,
            cast: true,
            receive: true,
        }
    }
}
struct Object {
    mesh: Rc<Mesh>,
    material: Material,
    place: Placement,
}
struct Camera {
    pose: Mat4,
    view: [f32; 4],
    ortho: bool,
}
impl Camera {
    fn new(p: &Json, pose: Mat4, w: f32, h: f32) -> Result<Self> {
        let near = number(p, "near", 1.)?;
        let far = number(p, "far", 10000.)?;
        if near <= 0. || far <= near {
            return Err("Camera requires 0 < near < far".into());
        }
        let zoom = number(p, "zoom", 1.)?;
        if zoom <= 0. {
            return Err("Camera zoom must be positive".into());
        }
        let fov = limited(p, "fov", 45., 1., 179.)?;
        let ortho = match p["projection"].as_str().unwrap_or("perspective") {
            "perspective" => false,
            "orthographic" => true,
            _ => return Err("Camera projection must be perspective or orthographic".into()),
        };
        let y = if ortho {
            h * 0.5 / zoom
        } else {
            (fov.to_radians() * 0.5).tan()
        };
        Ok(Self {
            pose,
            view: [y * w / h, y, near, far],
            ortho,
        })
    }
}
#[repr(C)]
#[derive(Clone, Copy, Pod, Zeroable)]
struct Light {
    position: [f32; 4],
    direction: [f32; 4],
    color: [f32; 4],
    ambient: [f32; 4],
    settings: [f32; 4],
}
impl Light {
    fn new(p: &Json, pose: Mat4) -> Result<Self> {
        let kind = match p["kind"].as_str().unwrap_or("directional") {
            "directional" => 0.,
            "point" => 1.,
            "spot" => 2.,
            _ => return Err("Light kind must be directional, point or spot".into()),
        };
        let intensity = number(p, "intensity", 1.)?;
        if intensity < 0. {
            return Err("Light intensity cannot be negative".into());
        }
        let angle = limited(p, "angle", 45., 1., 179.)?;
        let inner = limited(p, "inner-angle", 30., 0., 179.)?;
        if kind == 2. && inner > angle {
            return Err("Spotlight inner_angle cannot exceed angle".into());
        }
        let shadow = limited(p, "shadow-strength", 75., 0., 100.)?;
        let shadow = if switch(p, "shadows", false)? {
            shadow * 0.01
        } else {
            0.
        };
        let direction = pose.transform_vector3(Vec3::NEG_Z).normalize_or_zero();
        Ok(Self {
            position: pose.w_axis.truncate().extend(kind).to_array(),
            direction: direction.extend(shadow).to_array(),
            color: (linear(color_value(p, "color", "#ffffff")?) * intensity).to_array(),
            ambient: linear(color_value(p, "ambient", "#000000")?).to_array(),
            settings: [
                (angle * 0.5).to_radians().cos(),
                (inner * 0.5).to_radians().cos(),
                0.,
                0.,
            ],
        })
    }
}

impl Cache {
    pub fn prepare(
        &mut self,
        data: &Json,
        frame: Frame<'_>,
        size: Vec2,
        scale: f32,
    ) -> Result<World> {
        let p = &data["props"];
        if size.min_element() <= 0. || !size.is_finite() {
            return Err("Viewport width and height must be positive".into());
        }
        let background = color_value(p, "background", "#101827")?;
        let clear = if switch(p, "transparent", false)? {
            Vec4::ZERO
        } else {
            background
        };
        let ssaa = match get(p, "antialiasing") {
            Json::Null => false,
            v if v == "msaa" => false,
            v if v == "ssaa" => true,
            _ => return Err("antialiasing must be msaa or ssaa".into()),
        };
        let specular = switch(p, "specular-aa", false)?;
        let quality = limited(p, "supersampling", 1., 1., 4.)?;
        let limit = if ssaa { 4096. } else { 8192. };
        let scale = (scale * quality).min(limit / size.max_element());
        let [w, h] = size.to_array().map(|v| ((v * scale).ceil() as u32).max(1));
        Raster::validate(w, h)?;
        let exposure = limited(p, "probe-exposure", 1., 0., 100.)?;
        let probe = self.texture(frame.root, get(p, "light-probe"))?;
        let mut world = Scene {
            root: frame.root,
            size,
            objects: vec![],
            lights: vec![],
            camera: None,
            active: false,
            nodes: 0,
        };
        for item in data["children"].as_array().into_iter().flatten() {
            world.visit(self, item, Placement::default(), 0)?;
        }
        if world.lights.is_empty() {
            world.lights.push(Light::new(
                &serde_json::json!({"ambient":"#303030"}),
                Mat4::from_quat(rotation(Vec3::new(-35., -30., 0.))),
            )?)
        }
        let camera = world.camera.take().map_or_else(
            || {
                Camera::new(
                    &Json::Null,
                    Mat4::from_translation(Vec3::Z * 600.),
                    size.x,
                    size.y,
                )
            },
            Ok,
        )?;
        let view = draw::View {
            camera,
            clear,
            ssaa,
            specular,
            probe,
            exposure,
        };
        draw::prepare((w, h), view, world)
    }
}

struct Scene<'a> {
    root: &'a Path,
    size: Vec2,
    objects: Vec<Object>,
    lights: Vec<Light>,
    camera: Option<Camera>,
    active: bool,
    nodes: usize,
}
impl Scene<'_> {
    fn visit(
        &mut self,
        cache: &mut Cache,
        node: &Json,
        parent: Placement,
        depth: usize,
    ) -> Result<()> {
        self.nodes += 1;
        if self.nodes > 4096 || depth > 64 {
            return Err("Scene exceeds node or nesting limit".into());
        }
        let p = &node["props"];
        let kind = node["type"].as_str().unwrap_or("");
        let matrix = parent.matrix * transform(p, kind == "Camera3D")?;
        let opacity = parent.opacity
            * limited(p, "opacity", 1., 0., 1.)?
            * if switch(p, "visible", true)? { 1. } else { 0. };
        let place = Placement {
            matrix,
            opacity,
            cast: switch(p, "cast-shadow", true)?,
            receive: switch(p, "receive-shadow", true)?,
        };
        match kind {
            "Camera3D" => {
                let camera = Camera::new(p, matrix, self.size.x, self.size.y)?;
                let active = switch(p, "active", false)?;
                if active && self.active {
                    return Err("A scene may have only one active camera".into());
                }
                if active || self.camera.is_none() {
                    self.camera = Some(camera)
                }
                self.active |= active
            }
            "Group3D" => {}
            "Light3D" => {
                let light = Light::new(p, matrix)?;
                if opacity > 0. {
                    self.lights.push(light)
                }
            }
            "Mesh3D" => {
                let mesh = cache.primitive(p["geometry"].as_str().unwrap_or("box"))?;
                let material = cache.material(self.root, &p["material"])?;
                if opacity > 0. {
                    self.objects.push(Object {
                        mesh,
                        material,
                        place,
                    })
                }
            }
            "Model3D" => {
                let file = p["src"]
                    .as_str()
                    .filter(|v| !v.is_empty())
                    .ok_or("Model requires src")?;
                let model = cache.model(&self.root.join(file))?;
                model.append(place, &p["animation"], &mut self.objects)?;
            }
            _ => return Err(format!("Unsupported node in 3D scene: {kind}")),
        }
        for child in node["children"].as_array().into_iter().flatten() {
            self.visit(cache, child, place, depth + 1)?
        }
        Ok(())
    }
}
