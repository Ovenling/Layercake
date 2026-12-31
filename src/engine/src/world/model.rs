//! OBJ, glTF and GLB import. Model files are read once. Embedded clips are
//! sampled against immutable local rest poses, including per-node weights.
mod gltf;
use super::*;
use animation::{Clip, Pose};
use mesh::Vertex;

struct Skin {
    joints: Vec<usize>,
    inverse: Vec<Mat4>,
}
struct Node {
    mesh: Option<usize>,
    skin: Option<usize>,
    parent: Option<usize>,
    visible: bool,
}
struct Morph {
    positions: Vec<Vec3>,
    normals: Vec<Vec3>,
}
struct Deformation {
    vertices: Vec<Vertex>,
    indices: Vec<u32>,
    weights: Vec<[f32; 4]>,
    joints: Vec<[u16; 4]>,
    morphs: Vec<Morph>,
}
struct Part {
    mesh: Rc<Mesh>,
    material: Material,
    deform: Option<Deformation>,
}
pub(super) struct Model {
    meshes: Vec<Vec<Part>>,
    nodes: Vec<Node>,
    order: Vec<usize>,
    rest: Vec<Pose>,
    skins: Vec<Skin>,
    clips: Vec<Clip>,
}
impl Deformation {
    fn build(&self, weights: &[f32], skin: Option<&[Mat4]>) -> Result<Rc<Mesh>> {
        let mut vertices = self.vertices.clone();
        for (morph, &amount) in self.morphs.iter().zip(weights) {
            if amount == 0. {
                continue;
            }
            for (v, p) in vertices.iter_mut().zip(&morph.positions) {
                v.p += *p * amount
            }
            for (v, n) in vertices.iter_mut().zip(&morph.normals) {
                v.n += *n * amount
            }
        }
        if let Some(matrices) = skin {
            if self.weights.len() != vertices.len() || self.joints.len() != vertices.len() {
                return Err("Missing skin weights or joints".into());
            }
            for ((v, channels), weights) in vertices.iter_mut().zip(&self.joints).zip(&self.weights)
            {
                let mut matrix = Mat4::ZERO;
                let mut total = 0.;
                for (&joint, &weight) in channels.iter().zip(weights) {
                    if weight == 0. {
                        continue;
                    }
                    if !weight.is_finite() || weight < 0. {
                        return Err("Invalid skin weight".into());
                    }
                    let bone = matrices
                        .get(joint as usize)
                        .ok_or("Skin index out of bounds")?;
                    matrix += *bone * weight;
                    total += weight;
                }
                if total > 0. {
                    matrix *= 1. / total;
                    v.p = matrix.transform_point3(v.p);
                    if v.n != Vec3::ZERO {
                        v.n = matrix
                            .inverse()
                            .transpose()
                            .transform_vector3(v.n)
                            .normalize_or_zero()
                    }
                }
            }
        }
        Mesh::build(&vertices, &self.indices)
    }
}
impl Model {
    pub fn load(cache: &mut Cache, path: &Path) -> Result<Self> {
        if !path.is_file() {
            return Err(format!("3D resource not found: {}", path.display()));
        }
        match path
            .extension()
            .unwrap_or_default()
            .to_string_lossy()
            .to_ascii_lowercase()
            .as_str()
        {
            "obj" => Self::obj(cache, path),
            "glb" | "gltf" => gltf::load(cache, path),
            _ => Err("3D models must be glTF, GLB or OBJ".into()),
        }
    }
    fn obj(cache: &mut Cache, path: &Path) -> Result<Self> {
        let options = tobj::LoadOptions {
            triangulate: true,
            single_index: true,
            ignore_lines: true,
            ignore_points: true,
        };
        let base = path.parent().unwrap_or(Path::new(""));
        let file = std::fs::File::open(path).map_err(|e| e.to_string())?;
        let (items, materials) =
            tobj::load_obj_buf(&mut std::io::BufReader::new(file), &options, |name| {
                let file = base.join(name);
                cache.dependency(&file);
                tobj::load_mtl(&file)
            })
            .map_err(|e| e.to_string())?;
        let materials = materials.map_err(|e| e.to_string())?;
        let mut shapes = vec![];
        for model in items {
            let mesh = model.mesh;
            if mesh.indices.is_empty() {
                continue;
            }
            let vertices = mesh
                .positions
                .chunks_exact(3)
                .enumerate()
                .map(|(i, p)| {
                    let normal = mesh
                        .normals
                        .get(i * 3..i * 3 + 3)
                        .map(Vec3::from_slice)
                        .unwrap_or_default();
                    let uv = mesh
                        .texcoords
                        .get(i * 2..i * 2 + 2)
                        .map(|t| Vec2::new(t[0], 1. - t[1]))
                        .unwrap_or_default();
                    let mut v = Vertex::new(Vec3::from_slice(p), normal, uv);
                    if let Some(c) = mesh.vertex_color.get(i * 3..i * 3 + 3) {
                        v.color = Vec3::from_slice(c).extend(1.)
                    }
                    v
                })
                .collect::<Vec<_>>();
            // Authored OBJ diffuse colors are in display space. Unpainted
            // models use a neutral 60% gray, with Lambertian shading.
            let mut material = Material {
                color: linear(Vec3::splat(0.6).extend(1.)),
                specular: 0.,
                double: true,
                ..Default::default()
            };
            if let Some(m) = mesh.material_id.and_then(|n| materials.get(n)) {
                material.color = linear(
                    Vec3::from_array(m.diffuse.unwrap_or([0.6; 3]))
                        .extend(m.dissolve.unwrap_or(1.)),
                );
                if m.illumination_model.is_some_and(|i| i >= 2) {
                    material.specular = Vec3::from_array(m.specular.unwrap_or([0.; 3]))
                        .max_element()
                        .clamp(0., 1.);
                }
                material.emissive = Vec3::from_array(m.emissive.unwrap_or_default());
                material.unlit = m.illumination_model == Some(0);
                if let Some(s) = m.shininess {
                    material.rough = (2. / (s + 2.).max(2.)).sqrt()
                }
                if let Some(path) = &m.diffuse_texture {
                    material.texture = Some(cache.file(&base.join(path))?)
                }
                if let Some(path) = &m.normal_texture {
                    material.normal_map = Some(cache.file(&base.join(path))?)
                }
            }
            shapes.push(Part {
                mesh: Mesh::build(&vertices, &mesh.indices)?,
                material,
                deform: None,
            })
        }
        if shapes.is_empty() {
            return Err("OBJ contains no triangles".into());
        }
        Ok(Self {
            meshes: vec![shapes],
            nodes: vec![Node {
                mesh: Some(0),
                skin: None,
                parent: None,
                visible: true,
            }],
            order: vec![0],
            rest: vec![Pose::default()],
            skins: vec![],
            clips: vec![],
        })
    }
    pub fn append(
        &self,
        place: Placement,
        settings: &Json,
        objects: &mut Vec<Object>,
    ) -> Result<()> {
        let mut poses = self.rest.clone();
        animation::sample(&self.clips, &mut poses, settings)?;
        if place.opacity <= 0. {
            return Ok(());
        }
        let mut global = vec![Mat4::IDENTITY; poses.len()];
        for &i in &self.order {
            let local = poses[i].matrix();
            global[i] = self.nodes[i]
                .parent
                .map_or(local, |parent| global[parent] * local)
        }
        for (i, node) in self.nodes.iter().enumerate() {
            let Some(index) = node.mesh else { continue };
            if !node.visible {
                continue;
            }
            let skin = node.skin.map(|n| {
                let s = &self.skins[n];
                s.joints
                    .iter()
                    .zip(&s.inverse)
                    .map(|(&index, bind)| global[index] * *bind)
                    .collect::<Vec<_>>()
            });
            for part in &self.meshes[index] {
                let (mesh, local) = if let Some(deform) = &part.deform
                    && (skin.is_some() || poses[i].weights.iter().any(|v| *v != 0.))
                {
                    (
                        deform.build(&poses[i].weights, skin.as_deref())?,
                        if skin.is_some() {
                            Mat4::IDENTITY
                        } else {
                            global[i]
                        },
                    )
                } else {
                    (part.mesh.clone(), global[i])
                };
                objects.push(Object {
                    mesh,
                    material: part.material.clone(),
                    place: Placement {
                        matrix: place.matrix * local,
                        ..place
                    },
                })
            }
        }
        Ok(())
    }
}

impl Model {
    /// Count allocations referenced by the model even if an external texture
    /// has its own cache entry. Evicting either entry can leave the other live.
    pub(super) fn byte_cost(&self) -> usize {
        use retention::storage;
        use std::collections::HashSet;

        let mut total = size_of::<Self>()
            + storage(&self.meshes)
            + storage(&self.nodes)
            + storage(&self.order)
            + storage(&self.rest)
            + storage(&self.skins)
            + storage(&self.clips);
        for pose in &self.rest {
            total += storage(&pose.weights);
        }
        for skin in &self.skins {
            total += storage(&skin.joints) + storage(&skin.inverse);
        }
        for clip in &self.clips {
            total += clip.heap_bytes();
        }

        let mut textures = HashSet::new();
        for parts in &self.meshes {
            total += storage(parts);
            for part in parts {
                total += part.mesh.byte_cost();
                let m = &part.material;
                for image in [&m.texture, &m.normal_map, &m.rough_map, &m.metal_map]
                    .into_iter()
                    .flatten()
                {
                    if textures.insert(Rc::as_ptr(image)) {
                        total += image.byte_cost();
                    }
                }
                if let Some(d) = &part.deform {
                    total += storage(&d.vertices)
                        + storage(&d.indices)
                        + storage(&d.weights)
                        + storage(&d.joints)
                        + storage(&d.morphs);
                    for morph in &d.morphs {
                        total += storage(&morph.positions) + storage(&morph.normals);
                    }
                }
            }
        }
        total
    }
}

#[cfg(test)]
mod tests;
