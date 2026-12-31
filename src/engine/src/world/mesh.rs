//! Local-space geometry. Meshes share their acceleration structures across
//! instances and frames. Only a deformed mesh needs a new local tree.
use super::*;
use std::f32::consts::{PI, TAU};

#[derive(Clone, Copy, Debug)]
pub(super) struct Vertex {
    pub p: Vec3,
    pub n: Vec3,
    pub uv: Vec2,
    pub color: Vec4,
}
impl Vertex {
    pub fn new(p: Vec3, n: Vec3, uv: Vec2) -> Self {
        Self {
            p,
            n,
            uv,
            color: Vec4::ONE,
        }
    }
}
#[repr(C)]
#[derive(Clone, Copy, Pod, Zeroable)]
pub(super) struct Triangle {
    p: [f32; 4],
    ab: [f32; 4],
    ac: [f32; 4],
    na: [f32; 4],
    nb: [f32; 4],
    nc: [f32; 4],
    colors: [[f32; 4]; 3],
}
#[derive(Clone, Copy)]
pub(super) struct Bounds {
    pub min: Vec3,
    pub max: Vec3,
}
impl Bounds {
    fn empty() -> Self {
        Self {
            min: Vec3::splat(f32::INFINITY),
            max: Vec3::splat(f32::NEG_INFINITY),
        }
    }
    fn add(&mut self, p: Vec3) {
        self.min = self.min.min(p);
        self.max = self.max.max(p)
    }
    fn center(self) -> Vec3 {
        0.5 * (self.min + self.max)
    }
    pub fn transformed(self, matrix: Mat4) -> Self {
        let center = matrix.transform_point3(self.center());
        let half = 0.5 * (self.max - self.min);
        let extents = matrix.x_axis.truncate().abs() * half.x
            + matrix.y_axis.truncate().abs() * half.y
            + matrix.z_axis.truncate().abs() * half.z;
        Self {
            min: center - extents,
            max: center + extents,
        }
    }
}
#[repr(C)]
#[derive(Clone, Copy, Pod, Zeroable)]
pub(super) struct Node {
    lo: [f32; 4],
    hi: [f32; 4],
    data: [u32; 4],
}
impl Node {
    pub fn bounds(self) -> Bounds {
        Bounds {
            min: Vec3::from_slice(&self.lo),
            max: Vec3::from_slice(&self.hi),
        }
    }
}

/// Depth-first nodes carry a skip index. The GPU can traverse a large scene
/// without allocating a fixed-depth stack for every shaded sample.
pub(super) fn hierarchy<T>(items: &mut [(Bounds, T)], leaf: usize) -> Vec<Node> {
    fn visit<T>(items: &mut [(Bounds, T)], leaf: usize, first: u32, nodes: &mut Vec<Node>) {
        let mut bounds = Bounds::empty();
        let mut centers = Bounds::empty();
        for (b, _) in items.iter() {
            bounds.add(b.min);
            bounds.add(b.max);
            centers.add(b.center())
        }
        let index = nodes.len();
        nodes.push(Node::zeroed());
        let mut count = items.len() as u32;
        if items.len() > leaf {
            let axis = (centers.max - centers.min).max_position();
            let mid = items.len() / 2;
            items.select_nth_unstable_by(mid, |a, b| {
                a.0.center()[axis].total_cmp(&b.0.center()[axis])
            });
            let (left, right) = items.split_at_mut(mid);
            visit(left, leaf, first, nodes);
            visit(right, leaf, first + mid as u32, nodes);
            count = 0;
        }
        let grow = (bounds.max.abs().max(bounds.min.abs()) * 1e-6).max(Vec3::splat(1e-5));
        nodes[index] = Node {
            lo: (bounds.min - grow).extend(0.).to_array(),
            hi: (bounds.max + grow).extend(0.).to_array(),
            data: [nodes.len() as u32, first, count, 0],
        };
    }
    let mut nodes = vec![];
    if !items.is_empty() {
        visit(items, leaf, 0, &mut nodes)
    }
    nodes
}
pub(super) struct Mesh {
    pub nodes: Vec<Node>,
    pub triangles: Vec<Triangle>,
}
impl Mesh {
    pub fn build(vertices: &[Vertex], indices: &[u32]) -> Result<Rc<Self>> {
        if !indices.len().is_multiple_of(3) || indices.len() > 12_000_000 {
            return Err("Invalid triangle count".into());
        }
        let mut work = Vec::with_capacity(indices.len() / 3);
        for tri in indices.chunks_exact(3) {
            let get = |i: usize| {
                vertices
                    .get(tri[i] as usize)
                    .copied()
                    .ok_or("Triangle index out of range")
            };
            let (a, b, c) = (get(0)?, get(1)?, get(2)?);
            let ab = b.p - a.p;
            let ac = c.p - a.p;
            let face = ab.cross(ac);
            if face.length_squared() <= 1e-24 {
                continue;
            }
            let face = face.normalize();
            let normal = |v: Vertex| {
                v.n.try_normalize()
                    .unwrap_or(face)
                    .extend(v.uv.y)
                    .to_array()
            };
            let mut bounds = Bounds::empty();
            for v in [a, b, c] {
                if !v.p.is_finite() || !v.n.is_finite() || !v.uv.is_finite() || !v.color.is_finite()
                {
                    return Err("Non-finite vertex".into());
                }
                bounds.add(v.p)
            }
            work.push((
                bounds,
                Triangle {
                    p: a.p.extend(a.uv.x).to_array(),
                    ab: ab.extend(b.uv.x).to_array(),
                    ac: ac.extend(c.uv.x).to_array(),
                    na: normal(a),
                    nb: normal(b),
                    nc: normal(c),
                    colors: [a.color.to_array(), b.color.to_array(), c.color.to_array()],
                },
            ))
        }
        let nodes = hierarchy(&mut work, 5);
        Ok(Rc::new(Self {
            nodes,
            triangles: work.into_iter().map(|(_, v)| v).collect(),
        }))
    }
}
#[derive(Default)]
struct Shape {
    points: Vec<Vertex>,
    indices: Vec<u32>,
}
impl Shape {
    fn quad(&mut self, a: Vertex, b: Vertex, c: Vertex, d: Vertex) {
        let i = self.points.len() as u32;
        self.points.extend([a, b, c, d]);
        self.indices.extend([i, i + 1, i + 2, i, i + 2, i + 3]);
    }
    fn face(&mut self, center: Vec3, right: Vec3, up: Vec3) {
        let normal = right.cross(up).normalize();
        let v = |x: f32, y: f32| {
            Vertex::new(
                center + (x * right + y * up) * 50.,
                normal,
                Vec2::new(0.5 + 0.5 * x, 0.5 - 0.5 * y),
            )
        };
        self.quad(v(-1., -1.), v(1., -1.), v(1., 1.), v(-1., 1.))
    }
    fn sphere(&mut self) {
        let point = |i: u32, j: u32| {
            let u = i as f32 / 64.;
            let v = j as f32 / 32.;
            let (x, z) = ((u - 0.5) * TAU).sin_cos();
            let (r, y) = (v * PI).sin_cos();
            let n = Vec3::new(x * r, y, z * r);
            Vertex::new(n * 50., n, Vec2::new(u, v))
        };
        for i in 0..64 {
            for j in 0..32 {
                self.quad(
                    point(i, j + 1),
                    point(i + 1, j + 1),
                    point(i + 1, j),
                    point(i, j),
                )
            }
        }
    }
    fn sides(&mut self, cone: bool) {
        let radial = |i: u32| {
            let (x, z) = (i as f32 * TAU / 64.).sin_cos();
            Vec3::new(x, 0., z)
        };
        let edge = |i: u32, top: bool| {
            let r = radial(i);
            let p = if top && cone {
                Vec3::Y
            } else {
                r + Vec3::Y * if top { 1. } else { -1. }
            };
            let n = if cone {
                (r + Vec3::Y * 0.5).normalize()
            } else {
                r
            };
            Vertex::new(
                p * 50.,
                n,
                Vec2::new(i as f32 / 64., if top { 0. } else { 1. }),
            )
        };
        for i in 0..64 {
            self.quad(
                edge(i, false),
                edge(i + 1, false),
                edge(i + 1, true),
                edge(i, true),
            );
            for sign in [-1., 1.] {
                if cone && sign > 0. {
                    continue;
                }
                let n = Vec3::Y * sign;
                let cap = |r: Vec3| {
                    Vertex::new(
                        (n + r) * 50.,
                        n,
                        Vec2::new(0.5 + 0.5 * r.x, 0.5 + 0.5 * r.z),
                    )
                };
                let j = self.points.len() as u32;
                self.points
                    .extend([cap(Vec3::ZERO), cap(radial(i)), cap(radial(i + 1))]);
                self.indices.extend(if sign > 0. {
                    [j, j + 1, j + 2]
                } else {
                    [j, j + 2, j + 1]
                })
            }
        }
    }
}
pub(super) fn primitive(kind: &str) -> Result<Rc<Mesh>> {
    let mut out = Shape::default();
    match kind {
        "plane" => out.face(Vec3::ZERO, Vec3::X, Vec3::Y),
        "box" => {
            for (right, up) in [(Vec3::X, Vec3::Y), (Vec3::Z, Vec3::X), (Vec3::Y, Vec3::Z)] {
                let center = right.cross(up) * 50.;
                out.face(center, right, up);
                out.face(-center, -right, up);
            }
        }
        "sphere" => out.sphere(),
        "cone" | "cylinder" => out.sides(kind == "cone"),
        _ => return Err(format!("Unknown 3D mesh geometry: {kind}")),
    }
    Mesh::build(&out.points, &out.indices)
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn standard_geometry_has_outward_faces() {
        for kind in ["box", "plane", "cylinder", "cone", "sphere"] {
            let mesh = primitive(kind).unwrap();
            assert_eq!(mesh.nodes[0].data[0] as usize, mesh.nodes.len());
            for t in &mesh.triangles {
                let face = Vec3::from_slice(&t.ab).cross(Vec3::from_slice(&t.ac));
                assert!(face.dot(Vec3::from_slice(&t.na)) >= -0.0001, "{kind}");
            }
        }
    }
}
