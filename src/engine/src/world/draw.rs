//! Pack a two-level scene hierarchy into read-only storage blocks. The
//! layout is identical for Vulkan and OpenGL, including the empty scene.
use super::*;
use mesh::{Node, Triangle};
pub(super) struct View {
    pub camera: Camera,
    pub clear: Vec4,
    pub ssaa: bool,
    pub specular: bool,
    pub probe: Option<Rc<Image>>,
    pub exposure: f32,
}
#[repr(C)]
#[derive(Clone, Copy, Pod, Zeroable)]
struct Instance {
    inverse: [f32; 16],
    offsets: [u32; 4],
    color: [f32; 4],
    emissive: [f32; 4],
    surface: [f32; 4],
    maps: [u32; 4],
    uv: [f32; 4],
}
#[repr(C)]
#[derive(Clone, Copy, Pod, Zeroable)]
struct Viewport {
    camera: [f32; 16],
    view: [f32; 4],
    screen: [f32; 4],
    background: [f32; 4],
    light: [f32; 4],
    counts: [u32; 4],
}
#[derive(Default)]
struct Pixels {
    used: HashMap<*const Image, u32>,
    entries: Vec<u32>,
}
impl Pixels {
    fn store(&mut self, image: Option<&Rc<Image>>) -> Result<u32> {
        let Some(image) = image else { return Ok(0) };
        let key = Rc::as_ptr(image);
        if let Some(&index) = self.used.get(&key) {
            return Ok(index);
        }
        if self.entries.is_empty() {
            self.entries.push(0)
        }
        let index = self.entries.len() as u32;
        if image.pixels.len() + self.entries.len() + 4 > 128 * 1024 * 1024 {
            return Err("3D texture table exceeds 512 MiB".into());
        }
        self.entries
            .extend([image.width, image.height, u32::from(image.hdr), 0]);
        self.entries.extend_from_slice(&image.pixels);
        self.used.insert(key, index);
        Ok(index)
    }
}
fn buffer<T: Pod>(items: &[T]) -> Vec<u32> {
    if items.is_empty() {
        vec![0; 4]
    } else {
        bytemuck::cast_slice(items).to_vec()
    }
}
pub(super) fn prepare((w, h): (u32, u32), view: View, scene: Scene<'_>) -> Result<World> {
    let mut pixels = Pixels::default();
    let mut shapes = HashMap::new();
    let mut nodes: Vec<Node> = vec![];
    let mut geometry: Vec<Triangle> = vec![];
    let mut objects = vec![];
    for obj in &scene.objects {
        let m = &obj.material;
        let place = obj.place;
        if obj.mesh.nodes.is_empty()
            || place.opacity <= 0.
            || place.matrix.determinant().abs() < 1e-18
        {
            continue;
        }
        let inverse = place.matrix.inverse();
        if !inverse.is_finite() {
            return Err("Invalid 3D transform".into());
        }
        let (start, triangles) = *shapes.entry(Rc::as_ptr(&obj.mesh)).or_insert_with(|| {
            let base = (nodes.len() as u32, geometry.len() as u32);
            nodes.extend_from_slice(&obj.mesh.nodes);
            geometry.extend_from_slice(&obj.mesh.triangles);
            base
        });
        let flags = u32::from(place.cast)
            | (u32::from(place.receive) << 1)
            | (u32::from(m.double) << 2)
            | (u32::from(m.unlit) << 3)
            | (u32::from(m.packed) << 4);
        let instance = Instance {
            inverse: inverse.to_cols_array(),
            offsets: [start, triangles, flags, 0],
            color: (m.color * Vec4::new(1., 1., 1., place.opacity)).to_array(),
            emissive: m.emissive.extend(m.cutoff).to_array(),
            surface: [m.rough, m.metal, m.angle, m.specular],
            maps: [
                pixels.store(m.texture.as_ref())?,
                pixels.store(m.normal_map.as_ref())?,
                pixels.store(m.rough_map.as_ref())?,
                pixels.store(m.metal_map.as_ref())?,
            ],
            uv: [m.offset.x, m.offset.y, m.scale.x, m.scale.y],
        };
        objects.push((
            obj.mesh.nodes[0].bounds().transformed(place.matrix),
            instance,
        ))
    }
    let root = nodes.len() as u32;
    nodes.extend(mesh::hierarchy(&mut objects, 2));
    let instances = objects.into_iter().map(|(_, v)| v).collect::<Vec<_>>();
    let params = Viewport {
        camera: view.camera.pose.to_cols_array(),
        view: view.camera.view,
        screen: [
            w as f32,
            h as f32,
            if view.camera.ortho { 1. } else { 0. },
            if view.ssaa { 1. } else { 0. },
        ],
        background: view.clear.to_array(),
        light: [view.exposure, if view.specular { 1. } else { 0. }, 0., 0.],
        counts: [
            root,
            instances.len() as u32,
            scene.lights.len() as u32,
            pixels.store(view.probe.as_ref())?,
        ],
    };
    Ok(World {
        w,
        h,
        uniforms: bytemuck::bytes_of(&params).to_vec(),
        tables: [
            buffer(&nodes),
            buffer(&geometry),
            buffer(&instances),
            buffer(&scene.lights),
            buffer(&pixels.entries),
        ],
    })
}
