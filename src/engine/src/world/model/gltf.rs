use super::*;
use ::gltf::{
    Document, Gltf, buffer, image as gl_image,
    mesh::{Mode, Primitive},
    scene::Transform,
    texture,
};
use base64::Engine;
use std::fs;

fn local(root: &Path, uri: &str) -> Result<PathBuf> {
    let base = url::Url::from_directory_path(root).map_err(|_| "Invalid glTF directory")?;
    let path = base.join(uri).map_err(|e| e.to_string())?;
    path.to_file_path()
        .map_err(|_| format!("glTF resources must use local files: {uri}"))
}
fn data(uri: &str) -> Result<Vec<u8>> {
    let (format, contents) = uri.split_once(',').ok_or("Invalid data URI")?;
    if !format.ends_with(";base64") {
        return Err("Expected a base64 resource".into());
    }
    base64::engine::general_purpose::STANDARD
        .decode(contents)
        .map_err(|e| e.to_string())
}
fn buffers(
    cache: &Cache,
    doc: &Document,
    root: &Path,
    mut blob: Option<Vec<u8>>,
) -> Result<Vec<Vec<u8>>> {
    let mut buffers = Vec::new();
    for b in doc.buffers() {
        let bytes = match b.source() {
            buffer::Source::Bin => blob.take().ok_or("Missing binary glTF data")?,
            buffer::Source::Uri(uri) if uri.starts_with("data:") => data(uri)?,
            buffer::Source::Uri(uri) => {
                let path = local(root, uri)?;
                cache.dependency(&path);
                fs::read(path).map_err(|e| format!("Cannot read glTF buffer {uri}: {e}"))?
            }
        };
        if bytes.len() < b.length() {
            return Err("Truncated glTF buffer".into());
        }
        buffers.push(bytes);
    }
    // Validate lengths before handing slices to the typed accessor readers.
    for view in doc.views() {
        if view.offset().saturating_add(view.length()) > view.buffer().length() {
            return Err("glTF buffer view exceeds input".into());
        }
    }
    let fits = |view: buffer::View<'_>, start: usize, size: usize, n: usize| {
        let stride = view.stride().unwrap_or(size);
        if n == 0
            || n > 16_000_000
            || stride < size
            || start
                .saturating_add(stride.saturating_mul(n - 1))
                .saturating_add(size)
                > view.length()
        {
            Err("glTF accessor exceeds buffer view".to_owned())
        } else {
            Ok(())
        }
    };
    for a in doc.accessors() {
        if let Some(view) = a.view() {
            fits(view, a.offset(), a.size(), a.count())?
        }
        if a.count() == 0 || a.count() > 16_000_000 {
            return Err("Invalid or oversized glTF accessor".into());
        }
        if let Some(s) = a.sparse() {
            if s.count() > a.count() {
                return Err("Too many sparse values".into());
            }
            let indices = s.indices();
            let width = indices.index_type().size();
            let view = indices.view();
            fits(view.clone(), indices.offset(), width, s.count())?;
            let mut prior = None;
            let buf = &buffers[view.buffer().index()];
            for i in 0..s.count() {
                let at = view.offset() + indices.offset() + i * view.stride().unwrap_or(width);
                let mut bytes = [0; 4];
                bytes[..width].copy_from_slice(&buf[at..at + width]);
                let value = u32::from_le_bytes(bytes) as usize;
                if value >= a.count() || prior.is_some_and(|prev| prev >= value) {
                    return Err("Invalid sparse index order".into());
                }
                prior = Some(value)
            }
            fits(s.values().view(), s.values().offset(), a.size(), s.count())?;
        }
    }
    Ok(buffers)
}
fn images(
    doc: &Document,
    root: &Path,
    cache: &mut Cache,
    buffers: &[Vec<u8>],
) -> Result<Vec<Rc<Image>>> {
    let decode = |bytes: &[u8]| -> Result<Rc<Image>> {
        let pixels = image::load_from_memory(bytes)
            .map_err(|e| format!("Invalid embedded texture: {e}"))?
            .into_rgba8();
        Image::rgba(&pixels)
    };
    doc.images()
        .map(|image| match image.source() {
            gl_image::Source::View { view, .. } => {
                let bytes = &buffers[view.buffer().index()];
                decode(&bytes[view.offset()..view.offset() + view.length()])
            }
            gl_image::Source::Uri { uri, .. } if uri.starts_with("data:") => decode(&data(uri)?),
            gl_image::Source::Uri { uri, .. } => cache.file(&local(root, uri)?),
        })
        .collect()
}
fn material(p: &Primitive<'_>, images: &[Rc<Image>]) -> Material {
    let m = p.material();
    let props = m.pbr_metallic_roughness();
    let get = |v: texture::Texture<'_>| images[v.source().index()].clone();
    let mut color = Vec4::from_array(props.base_color_factor());
    let cutoff = match m.alpha_mode() {
        ::gltf::material::AlphaMode::Mask => m.alpha_cutoff().unwrap_or(0.5),
        ::gltf::material::AlphaMode::Opaque => {
            color.w = 1.;
            0.
        }
        _ => 0.,
    };
    let mut mat = Material {
        color,
        cutoff,
        emissive: Vec3::from_array(m.emissive_factor()) * m.emissive_strength().unwrap_or(1.),
        rough: props.roughness_factor(),
        metal: props.metallic_factor(),
        unlit: m.unlit(),
        double: m.double_sided(),
        texture: props.base_color_texture().map(|v| get(v.texture())),
        normal_map: m.normal_texture().map(|v| get(v.texture())),
        rough_map: props.metallic_roughness_texture().map(|v| get(v.texture())),
        metal_map: props.metallic_roughness_texture().map(|v| get(v.texture())),
        packed: true,
        ..Default::default()
    };
    if let Some(info) = props.base_color_texture()
        && let Some(t) = info.texture_transform()
    {
        mat.scale = Vec2::from_array(t.scale());
        mat.angle = t.rotation();
        mat.offset = Vec2::from_array(t.offset());
    }
    mat
}
fn triangles(mode: Mode, indices: Vec<u32>) -> Result<Vec<u32>> {
    match mode {
        Mode::Triangles => Ok(indices),
        Mode::TriangleStrip => Ok(indices
            .windows(3)
            .enumerate()
            .flat_map(|(i, v)| {
                if i % 2 == 0 {
                    [v[0], v[1], v[2]]
                } else {
                    [v[1], v[0], v[2]]
                }
            })
            .collect()),
        Mode::TriangleFan if indices.len() >= 3 => Ok(indices[1..]
            .windows(2)
            .flat_map(|v| [indices[0], v[0], v[1]])
            .collect()),
        _ => Err("Unsupported glTF primitive. Use a triangle mesh.".into()),
    }
}
fn part(p: Primitive<'_>, buffers: &[Vec<u8>], images: &[Rc<Image>]) -> Result<Part> {
    let reader = p.reader(|b| buffers.get(b.index()).map(Vec::as_slice));
    let mut points = reader
        .read_positions()
        .ok_or("Missing glTF positions")?
        .map(|v| Vertex::new(Vec3::from_array(v), Vec3::ZERO, Vec2::ZERO))
        .collect::<Vec<_>>();
    if p.attributes().any(|(_, a)| a.count() != points.len()) {
        return Err("Inconsistent vertex counts".into());
    }
    if let Some(normals) = reader.read_normals() {
        for (v, n) in points.iter_mut().zip(normals) {
            v.n = Vec3::from_array(n)
        }
    }
    if let Some(uv) = reader.read_tex_coords(0) {
        for (v, uv) in points.iter_mut().zip(uv.into_f32()) {
            v.uv = Vec2::from_array(uv)
        }
    }
    if let Some(colors) = reader.read_colors(0) {
        for (v, c) in points.iter_mut().zip(colors.into_rgba_f32()) {
            v.color = Vec4::from_array(c)
        }
    }
    let indices = reader.read_indices().map_or_else(
        || (0..points.len() as u32).collect(),
        |v| v.into_u32().collect(),
    );
    let indices = triangles(p.mode(), indices)?;
    let mesh = Mesh::build(&points, &indices)?;
    let mut morphs = vec![];
    for (pos, normals, _) in reader.read_morph_targets() {
        let positions: Vec<_> = pos.into_iter().flatten().map(Vec3::from_array).collect();
        let normals: Vec<_> = normals
            .into_iter()
            .flatten()
            .map(Vec3::from_array)
            .collect();
        if [positions.len(), normals.len()]
            .iter()
            .any(|&n| n > 0 && n != points.len())
        {
            return Err("Inconsistent morph target lengths".into());
        }
        morphs.push(Morph { positions, normals })
    }
    let weights: Vec<_> = reader
        .read_weights(0)
        .map(|w| w.into_f32().collect())
        .unwrap_or_default();
    let joints: Vec<_> = reader
        .read_joints(0)
        .map(|j| j.into_u16().collect())
        .unwrap_or_default();
    let deform = if morphs.is_empty() && weights.is_empty() && joints.is_empty() {
        None
    } else {
        Some(Deformation {
            vertices: points,
            indices,
            weights,
            joints,
            morphs,
        })
    };
    Ok(Part {
        mesh,
        material: material(&p, images),
        deform,
    })
}
fn rest(node: &::gltf::Node<'_>) -> Result<Pose> {
    let mut pose = match node.transform() {
        Transform::Matrix { matrix } => Pose {
            matrix: Some(Mat4::from_cols_array_2d(&matrix)),
            ..Default::default()
        },
        Transform::Decomposed {
            translation,
            rotation,
            scale,
        } => Pose {
            translation: Vec3::from_array(translation),
            rotation: animation::orientation(&rotation)?,
            scale: Vec3::from_array(scale),
            ..Default::default()
        },
    };
    if let Some(mesh) = node.mesh() {
        let count = mesh
            .primitives()
            .next()
            .map_or(0, |p| p.morph_targets().len());
        pose.weights = node
            .weights()
            .or_else(|| mesh.weights())
            .map_or_else(|| vec![0.; count], |v| v.to_vec());
        if count != pose.weights.len()
            || mesh.primitives().any(|p| p.morph_targets().len() != count)
        {
            return Err("Inconsistent morph target counts".into());
        }
    }
    if !pose.matrix().is_finite() {
        return Err("Non-finite glTF node transform".into());
    }
    Ok(pose)
}
pub(super) fn load(cache: &mut Cache, path: &Path) -> Result<Model> {
    let Gltf {
        document: doc,
        blob,
    } = Gltf::from_reader(std::io::BufReader::new(
        fs::File::open(path).map_err(|e| e.to_string())?,
    ))
    .map_err(|e| format!("Invalid glTF: {e}"))?;
    let root = path
        .parent()
        .unwrap_or(Path::new("."))
        .canonicalize()
        .map_err(|e| e.to_string())?;
    let buffers = buffers(cache, &doc, &root, blob)?;
    let images = images(&doc, &root, cache, &buffers)?;
    let mut meshes = vec![];
    for m in doc.meshes() {
        meshes.push(
            m.primitives()
                .map(|p| part(p, &buffers, &images))
                .collect::<Result<Vec<_>>>()?,
        )
    }
    if meshes.is_empty() {
        return Err("glTF contains no meshes".into());
    }
    let mut skins = vec![];
    for skin in doc.skins() {
        let reader = skin.reader(|b| buffers.get(b.index()).map(Vec::as_slice));
        let joints: Vec<_> = skin.joints().map(|j| j.index()).collect();
        let inverse: Vec<_> = reader
            .read_inverse_bind_matrices()
            .map(|values| values.map(|v| Mat4::from_cols_array_2d(&v)).collect())
            .unwrap_or_else(|| vec![Mat4::IDENTITY; joints.len()]);
        if inverse.len() != joints.len() || inverse.iter().any(|m| !m.is_finite()) {
            return Err("Invalid skin inverse bind matrices".into());
        }
        skins.push(Skin { joints, inverse });
    }
    let mut poses = vec![];
    let mut nodes = vec![];
    let mut children = vec![];
    for node in doc.nodes() {
        let mesh = node.mesh().map(|m| m.index());
        nodes.push(Node {
            mesh,
            skin: node.skin().map(|s| s.index()),
            parent: None,
            visible: false,
        });
        poses.push(rest(&node)?);
        children.push(node.children().map(|n| n.index()).collect::<Vec<_>>())
    }
    for (i, list) in children.iter().enumerate() {
        for &j in list {
            if nodes[j].parent.replace(i).is_some() {
                return Err("glTF node has multiple parents".into());
            }
        }
    }
    let mut order = Vec::with_capacity(nodes.len());
    let mut todo: Vec<_> = nodes
        .iter()
        .enumerate()
        .filter(|(_, n)| n.parent.is_none())
        .map(|(i, _)| i)
        .collect();
    let mut active = doc
        .default_scene()
        .or_else(|| doc.scenes().next())
        .map_or_else(
            || todo.clone(),
            |scene| scene.nodes().map(|n| n.index()).collect(),
        );
    while let Some(i) = todo.pop() {
        order.push(i);
        todo.extend(children[i].iter().copied())
    }
    if order.len() != nodes.len() {
        return Err("glTF node cycle".into());
    }
    while let Some(i) = active.pop() {
        if !nodes[i].visible {
            nodes[i].visible = true;
            active.extend(children[i].iter().copied())
        }
    }
    let clips = animation::clips(&doc, &buffers, &poses)?;
    Ok(Model {
        meshes,
        nodes,
        rest: poses,
        order,
        skins,
        clips,
    })
}
