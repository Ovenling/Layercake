//! Read descriptor bindings and std140 member offsets from modules emitted by
//! our GLSL compiler. A shader manifest is never used to guess byte offsets.
use super::{Kind, Result};
use crate::effects::gpu::uniforms::Member;
use std::collections::{BTreeMap, HashMap, HashSet};

#[derive(Default)]
pub(super) struct Layout {
    pub bindings: BTreeMap<u32, Kind>,
    pub members: Vec<Member>,
    pub bytes: usize,
}
fn string(words: &[u32]) -> String {
    let bytes: Vec<_> = words
        .iter()
        .flat_map(|x| x.to_le_bytes())
        .take_while(|b| *b != 0)
        .collect();
    String::from_utf8_lossy(&bytes).into_owned()
}
/// Operands refer only to compiler-generated IDs. Preserve the offsets and
/// array strides even when the block contains unused fields or padding.
pub(super) fn layout(spirv: &[u32]) -> Result<Layout> {
    if spirv.first() != Some(&0x07230203) || spirv.len() < 5 {
        return Err("Invalid compiled shader header".into());
    }
    let mut instructions = &spirv[5..];
    let mut names = HashMap::new();
    let mut offsets = HashMap::new();
    let mut strides = HashMap::new();
    let mut types = HashMap::new();
    let mut constants = HashMap::new();
    let mut pointers = HashMap::new();
    let mut variables = HashMap::new();
    let mut buffers = HashSet::new();
    let mut bindings = BTreeMap::new();
    while !instructions.is_empty() {
        let size = (instructions[0] >> 16) as usize;
        if size < 1 || size > instructions.len() {
            return Err("Invalid shader instruction".into());
        }
        let op = instructions[0] & 65535;
        let args = &instructions[1..size];
        match (op, args) {
            (6, [ty, index, words @ ..]) => {
                names.insert((*ty, *index), string(words));
            }
            (20..=30, [id, rest @ ..]) => {
                types.insert(*id, (op, rest));
            }
            (32, [id, _, ty]) => {
                pointers.insert(*id, *ty);
            }
            (43, [_, id, value]) => {
                constants.insert(*id, *value);
            }
            (59, [pointer, id, storage, ..]) => {
                variables.insert(*id, (*pointer, *storage));
            }
            (71, [ty, 3]) => {
                buffers.insert(*ty);
            }
            (71, [ty, 6, step]) => {
                strides.insert(*ty, *step);
            }
            (71, [var, 33, id]) => {
                if *id >= 64 || bindings.insert(*id, *var).is_some() {
                    return Err(format!("Invalid or duplicate shader binding {id}"));
                }
            }
            (71, [_, 34, set]) if *set != 0 => {
                return Err("All shader resources must use descriptor set 0".into());
            }
            (72, [ty, index, 35, offset]) => {
                offsets.insert((*ty, *index), *offset);
            }
            _ => {}
        }
        instructions = &instructions[size..]
    }
    let mut result = Layout::default();
    for (binding, id) in bindings {
        let &(pointer, storage) = variables.get(&id).ok_or("Unknown shader resource")?;
        let &ty = pointers
            .get(&pointer)
            .ok_or("Missing shader resource type")?;
        let &(op, args) = types.get(&ty).ok_or("Missing resource declaration")?;
        let kind = match (op, storage) {
            (26, 0) if binding >= 32 => continue,
            (25, 0) if args.get(5) == Some(&1) => Kind::Sampled,
            (25, 0) => Kind::Image,
            (30, 12) => Kind::Storage,
            (30, 2) if buffers.contains(&ty) => Kind::Storage,
            (30, 2) if binding == 0 => Kind::Uniform,
            _ => return Err(format!("Unsupported shader resource at binding {binding}")),
        };
        if binding >= 32 {
            return Err(format!("Invalid shader binding {binding}"));
        }
        result.bindings.insert(binding, kind);
        if kind != Kind::Uniform {
            continue;
        }
        // Naga wraps a uniform struct in a single-member Block.
        let (ty, args) = match args {
            [inner] if matches!(types.get(inner), Some((30, _))) => (*inner, types[inner].1),
            _ => (ty, args),
        };
        for (i, &index) in args.iter().enumerate() {
            let key = (ty, i as u32);
            let name = names.remove(&key).unwrap_or_default();
            let &offset = offsets.get(&key).ok_or("Missing block member offset")?;
            let mut field = index;
            let mut count = 0;
            let mut stride = 0;
            if let Some(&(28, [element, length])) = types.get(&index) {
                count = *constants
                    .get(length)
                    .ok_or("Shader arrays require a constant size")?;
                stride = *strides.get(&index).ok_or("Missing std140 array stride")?;
                field = *element;
            }
            let mut lanes = 1;
            let mut columns = 1;
            if let Some(&(24, [vector, n])) = types.get(&field) {
                columns = *n;
                field = *vector
            }
            if let Some(&(23, [element, n])) = types.get(&field) {
                lanes = *n;
                field = *element
            }
            let scalar = match types.get(&field) {
                Some((20 | 21, _)) => 1,
                Some((22, [64])) => 2,
                Some((22, [32])) => 0,
                _ => return Err(format!("Unsupported uniform field {name}")),
            };
            let size = if count != 0 {
                stride.saturating_mul(count)
            } else if columns != 1 {
                columns * 16
            } else if scalar == 2 {
                lanes * 8
            } else {
                lanes * 4
            };
            if size == 0 || offset.saturating_add(size) > 65536 {
                return Err("Shader uniform block exceeds 64 KiB".into());
            }
            result.bytes = result.bytes.max((offset + size) as usize);
            result.members.push(Member {
                name,
                offset: offset as i32,
                scalar,
                lanes: lanes as i32,
                size: size as i32,
                count: count as i32,
                stride: stride as i32,
            });
        }
    }
    result.bytes = result.bytes.next_multiple_of(16);
    Ok(result)
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn block_offsets_come_from_the_compiled_program() {
        let words=super::super::spirv("packing.frag",r#"#version 450
layout(std140,binding=0) uniform Params {mat4 matrix; float clock; vec3 rgb; float opacity; vec4 points[7]; int count;} u;
layout(location=0) out vec4 pixel;
layout(binding=3) uniform sampler2D image;
void main(){pixel=texture(image,u.points[0].xy)*u.opacity;}"#).unwrap();
        let l = layout(&words).unwrap();
        assert_eq!(
            l.members.iter().map(|m| m.offset).collect::<Vec<_>>(),
            vec![0, 64, 80, 92, 96, 208]
        );
        assert_eq!(l.members[4].name, "points");
        assert_eq!(l.members[4].stride, 16);
        assert_eq!(l.members[4].count, 7);
        assert_eq!(l.bytes, 224);
        assert_eq!(l.bindings[&3], Kind::Sampled);
    }
}
