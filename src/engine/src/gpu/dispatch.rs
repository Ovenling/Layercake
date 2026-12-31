//! Build the ordered compute passes for source-aware shaders. The contour
//! maps use pointer doubling to rank every segment of every closed boundary.
use super::*;
use crate::{effects::gpu::shader::Resources, geometry, media::assets};
use serde_json::json;
use std::borrow::Cow;

fn parameters(params: &Json, particles: bool) -> Cow<'_, Json> {
    if particles && let Some(shape) = params.get("shape") {
        let mut p = params.clone();
        let mut outline = [geometry::pt(0., 0.); 72];
        if geometry::Path::particle_shape(&Value::from_json(shape))
            .is_some_and(|v| v.particle_points(&mut outline))
        {
            p["shape_point_count"] = 72.into();
            p["shape_points"] = Json::Array(
                outline
                    .chunks_exact(2)
                    .map(|v| json!([v[0].x, v[0].y, v[1].x, v[1].y]))
                    .collect(),
            );
        } else {
            p["shape_point_count"] = 0.into()
        }
        return Cow::Owned(p);
    }
    Cow::Borrowed(params)
}
impl Programs {
    fn compute(
        &mut self,
        job: &mut Job,
        name: &str,
        data: &[[f32; 4]],
        bindings: &[(u32, usize)],
        groups: [u32; 2],
    ) -> Result<()> {
        let program = self.load(&format!("layercake://direct/{name}.comp"))?;
        job.pass(
            program,
            bytemuck::cast_slice(data).to_vec(),
            bindings.iter().copied().collect(),
            groups,
        )
    }
    fn alpha(&mut self, job: &mut Job) -> Result<usize> {
        let (w, h) = (job.w, job.h);
        let data = [[w as f32, h as f32, w as f32, h as f32]];
        let bounds = job.storage(vec![w, h, 0, 0]);
        let texture = job.plane(1, 1, Format::Float);
        self.compute(
            job,
            "alpha-bounds",
            &data,
            &[(1, 0), (2, bounds)],
            [w.div_ceil(8), h.div_ceil(8)],
        )?;
        self.compute(
            job,
            "alpha-bounds-finish",
            &data,
            &[(2, bounds), (3, texture)],
            [1, 1],
        )?;
        Ok(texture)
    }
    fn contour(
        &mut self,
        job: &mut Job,
        flags: &Resources,
        atlas: &shader::Atlas,
    ) -> Result<BTreeMap<u32, usize>> {
        let (w, h) = (2 * (job.w + 1), job.h + 1);
        let groups = [w.div_ceil(8), h.div_ceil(8)];
        let mut geometry = job.plane(w, h, Format::Float);
        let mut links = job.plane(w, h, Format::Uint);
        let ranks = [job.plane(w, h, Format::Uint), job.plane(w, h, Format::Uint)];
        let dims = [
            [job.w as f32, job.h as f32, w as f32, h as f32],
            [if flags.dashed { 1. } else { 0. }, 0., 0., 0.],
        ];
        self.compute(
            job,
            "contour-init",
            &dims,
            &[(1, 0), (2, geometry), (3, links), (4, ranks[0])],
            groups,
        )?;
        if flags.dashed {
            let next = job.plane(w, h, Format::Float);
            let updated = job.plane(w, h, Format::Uint);
            self.compute(
                job,
                "contour-smooth",
                &dims,
                &[
                    (1, geometry),
                    (2, links),
                    (3, next),
                    (4, updated),
                    (5, ranks[0]),
                ],
                groups,
            )?;
            geometry = next;
            links = updated;
        }
        let mut current = 0;
        for _ in 0..(u64::from(w) * u64::from(h)).next_power_of_two().ilog2() {
            self.compute(
                job,
                "contour-rank",
                &dims[..1],
                &[(1, ranks[current]), (2, ranks[1 - current])],
                groups,
            )?;
            current ^= 1;
        }
        let mut bindings = BTreeMap::from([(2, geometry), (3, links), (4, ranks[current])]);
        if flags.money || flags.border {
            let (cols, rows) = (job.w.div_ceil(32), job.h.div_ceil(32));
            let heads = job.plane(cols, rows, Format::Head);
            let poses = job.plane(w, h, Format::Float);
            let list = job.plane(w, h, Format::Uint);
            let bins = job.storage(vec![u32::MAX; (cols * rows) as usize]);
            let params = [
                [w as f32, h as f32, cols as f32, rows as f32],
                atlas.timing,
                atlas.style,
            ];
            let mut inputs = vec![
                (2, geometry),
                (3, links),
                (4, ranks[current]),
                (5, poses),
                (6, list),
                (7, bins),
            ];
            if flags.border {
                let meta = job.plane(w, h, Format::Float);
                inputs.push((1, meta));
                bindings.extend([(5, heads), (6, poses), (7, list), (8, meta)]);
            } else {
                bindings = BTreeMap::from([(2, heads), (3, poses), (4, list)])
            }
            self.compute(
                job,
                if flags.border {
                    "border-objects"
                } else {
                    "money-poses"
                },
                &params,
                &inputs,
                groups,
            )?;
            self.compute(
                job,
                "money-sort",
                &params,
                &[(1, list), (2, bins), (3, heads)],
                [(cols * rows).div_ceil(64), 1],
            )?;
        }
        Ok(bindings)
    }
    pub(super) fn fragment(
        &mut self,
        job: &mut Job,
        name: &str,
        params: &Json,
        channels: &Json,
        frame: Frame<'_>,
    ) -> Result<()> {
        let path;
        let name = if name.starts_with("layercake://") {
            name
        } else {
            path = frame.path(name)?;
            path.to_str().ok_or("Invalid shader path")?
        };
        let program = self.load(name)?;
        if program.compute
            || program
                .layout
                .bindings
                .values()
                .any(|&v| !matches!(v, Kind::Uniform | Kind::Sampled))
        {
            return Err("Fragment shaders accept uniform blocks and sampled images only".into());
        }
        let flags = shader::resources(name);
        let uniforms = parameters(params, flags.particles);
        let mut bindings = BTreeMap::from([(1, 0)]);
        let mut channel_sizes = [[0.; 2]; 4];
        if flags.alpha {
            bindings.insert(2, self.alpha(job)?);
        } else if flags.contour {
            let atlas = shader::atlas(name, &uniforms, frame.frame, frame.fps);
            bindings.extend(self.contour(job, &flags, &atlas)?);
        } else if channels.is_array() || program.layout.bindings.keys().any(|&i| i > 1) {
            for (i, size) in channel_sizes.iter_mut().enumerate() {
                let file = channels[i].as_str().unwrap_or_default();
                let slot = if file.is_empty() {
                    if i == 0 {
                        if job.planes[0].input.is_some()
                            || job.planes[0]
                                .pixels
                                .as_ref()
                                .is_some_and(|image| image.w > 1 || image.h > 1)
                        {
                            *size = [job.w as f32, job.h as f32]
                        }
                        0
                    } else {
                        job.upload(transparent())
                    }
                } else {
                    let path = frame.path(file)?;
                    let stamp = path.metadata().ok().and_then(|m| m.modified().ok());
                    if self.channels.get(&path).is_none_or(|v| v.0 != stamp) {
                        let image = assets::load_image(&path, None)
                            .map_err(|e| format!("Cannot load ShaderToy channel {i}: {e}"))?;
                        if self
                            .channels
                            .values()
                            .map(|v| v.1.bytes().len())
                            .sum::<usize>()
                            > 256 << 20
                        {
                            self.channels.clear()
                        }
                        self.channels
                            .insert(path.clone(), (stamp, Raster::from_rgba(&image)));
                    }
                    let image = &self.channels[&path].1;
                    *size = [image.w as f32, image.h as f32];
                    job.upload(image.clone())
                };
                bindings.insert(i as u32 + 1, slot);
            }
        }
        let data = uniforms::Frame {
            matrix: glam::Mat4::IDENTITY.to_cols_array(),
            opacity: 1.,
            frame: frame.frame,
            fps: frame.fps,
            width: job.w as f64,
            height: job.h as f64,
            ratio: 1.,
            channels: channel_sizes,
        };
        let mut bytes = vec![0u8; program.layout.bytes];
        uniforms::pack(&program.layout.members, &data, &uniforms, &mut bytes);
        job.pass(program, bytes, bindings, [0, 0])
    }
}
