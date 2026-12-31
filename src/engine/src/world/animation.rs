//! glTF clip decoding and stateless sampling. Start with a rest pose for
//! every seek, including a negative loop time or a clip switch.
use super::*;
use gltf::{
    accessor::{DataType, Dimensions},
    animation::{Interpolation, Property, util::ReadOutputs},
};
use std::collections::HashSet;

#[derive(Clone)]
pub(super) struct Pose {
    pub translation: Vec3,
    pub rotation: Quat,
    pub scale: Vec3,
    pub matrix: Option<Mat4>,
    pub weights: Vec<f32>,
}
impl Default for Pose {
    fn default() -> Self {
        Self {
            translation: Vec3::ZERO,
            rotation: Quat::IDENTITY,
            scale: Vec3::ONE,
            matrix: None,
            weights: vec![],
        }
    }
}
impl Pose {
    pub fn matrix(&self) -> Mat4 {
        self.matrix.unwrap_or_else(|| {
            Mat4::from_scale_rotation_translation(self.scale, self.rotation, self.translation)
        })
    }
}
struct Track {
    node: usize,
    property: Property,
    interpolation: Interpolation,
    times: Vec<f32>,
    values: Vec<f32>,
    width: usize,
}
impl Track {
    fn value(&self, index: usize) -> &[f32] {
        let i = if self.interpolation == Interpolation::CubicSpline {
            index * 3 + 1
        } else {
            index
        };
        &self.values[i * self.width..(i + 1) * self.width]
    }
    fn sample(&self, time: f32) -> Result<Vec<f32>> {
        let after = self.times.partition_point(|t| *t <= time);
        let before = after.saturating_sub(1);
        let v0 = self.value(before);
        if after == 0 || after == self.times.len() || self.interpolation == Interpolation::Step {
            return Ok(v0.to_vec());
        }
        let v1 = self.value(after);
        let delta = self.times[after] - self.times[before];
        let a = (time - self.times[before]) / delta;
        if self.interpolation == Interpolation::CubicSpline {
            let start = (before * 3 + 2) * self.width;
            let end = after * 3 * self.width;
            let b = a * a;
            let c = b * a;
            return Ok((0..self.width)
                .map(|k| {
                    (2. * c - 3. * b + 1.) * v0[k]
                        + (c - 2. * b + a) * delta * self.values[start + k]
                        + (-2. * c + 3. * b) * v1[k]
                        + (c - b) * delta * self.values[end + k]
                })
                .collect());
        }
        if self.property == Property::Rotation {
            let a0 = orientation(v0)?;
            let a1 = orientation(v1)?;
            return Ok(a0.slerp(a1, a).to_array().to_vec());
        }
        Ok(v0.iter().zip(v1).map(|(x, y)| x + a * (y - x)).collect())
    }
}
pub(super) fn orientation(input: &[f32]) -> Result<Quat> {
    let q = Quat::from_slice(input);
    if !q.is_finite() || q.length_squared() < 1e-14 {
        return Err("Invalid animation quaternion".into());
    }
    Ok(q.normalize())
}
pub(super) struct Clip {
    name: String,
    tracks: Vec<Track>,
    duration: f32,
}
pub(super) fn clips(
    doc: &gltf::Document,
    buffers: &[Vec<u8>],
    poses: &[Pose],
) -> Result<Vec<Clip>> {
    let mut list = vec![];
    for animation in doc.animations() {
        let mut clip = Clip {
            name: animation.name().unwrap_or_default().into(),
            tracks: vec![],
            duration: 0.,
        };
        let mut targets = HashSet::new();
        for channel in animation.channels() {
            let node = channel.target().node().index();
            let property = channel.target().property();
            let p = poses.get(node).ok_or("Missing animation target")?;
            if !targets.insert((node, property as usize)) {
                return Err("Duplicate target in glTF animation".into());
            }
            if p.matrix.is_some() && property != Property::MorphTargetWeights {
                return Err("Cannot animate a matrix node's TRS properties".into());
            }
            let sampler = channel.sampler();
            let interpolation = sampler.interpolation();
            let cubic = interpolation == Interpolation::CubicSpline;
            let input = sampler.input();
            if input.dimensions() != Dimensions::Scalar
                || input.data_type() != DataType::F32
                || input.count() == 0
            {
                return Err("Invalid animation input".into());
            }
            let reader = channel.reader(|b| buffers.get(b.index()).map(Vec::as_slice));
            let times: Vec<_> = reader
                .read_inputs()
                .ok_or("Invalid animation timestamps")?
                .collect();
            if times.is_empty()
                || cubic && times.len() < 2
                || times.iter().any(|t| !t.is_finite() || *t < 0.)
                || times.windows(2).any(|p| p[0] >= p[1])
            {
                return Err("Animation times must be increasing and non-negative".into());
            }
            let (width, shape) = match property {
                Property::Translation | Property::Scale => (3, Dimensions::Vec3),
                Property::Rotation => (4, Dimensions::Vec4),
                Property::MorphTargetWeights => (p.weights.len(), Dimensions::Scalar),
            };
            let output = sampler.output();
            if width == 0
                || output.dimensions() != shape
                || !(output.data_type() == DataType::F32
                    || matches!(property, Property::Rotation | Property::MorphTargetWeights)
                        && output.normalized())
            {
                return Err("Invalid animation output".into());
            }
            let values: Vec<f32> = match reader.read_outputs().ok_or("Unreadable animation data")? {
                ReadOutputs::Translations(it) | ReadOutputs::Scales(it) => it.flatten().collect(),
                ReadOutputs::Rotations(it) => it.into_f32().flatten().collect(),
                ReadOutputs::MorphTargetWeights(it) => it.into_f32().collect(),
            };
            if values.len()
                != times
                    .len()
                    .saturating_mul(width)
                    .saturating_mul(if cubic { 3 } else { 1 })
                || values.iter().any(|v| !v.is_finite())
            {
                return Err("Invalid animation key count or value".into());
            }
            clip.duration = clip.duration.max(*times.last().unwrap());
            let track = Track {
                node,
                property,
                interpolation,
                times,
                values,
                width,
            };
            if property == Property::Rotation {
                for i in 0..track.times.len() {
                    orientation(track.value(i))?;
                }
            }
            clip.tracks.push(track)
        }
        list.push(clip);
    }
    Ok(list)
}
pub(super) fn sample(clips: &[Clip], poses: &mut [Pose], options: &Json) -> Result<()> {
    if options.is_null() || options == false {
        return Ok(());
    }
    if !options.is_object() {
        return Err("Animation must be a table or false".into());
    }
    if clips.is_empty() {
        return Err("This model has no embedded animation clips".into());
    }
    let selected = match &options["clip"] {
        Json::Null => &clips[0],
        Json::String(name) => clips.iter().find(|c| &c.name == name).ok_or_else(|| {
            let names = clips
                .iter()
                .enumerate()
                .map(|(i, c)| {
                    if c.name.is_empty() {
                        (i + 1).to_string()
                    } else {
                        c.name.clone()
                    }
                })
                .collect::<Vec<_>>();
            format!(
                "Unknown animation clip '{name}'. Available clips: {}",
                names.join(", ")
            )
        })?,
        index => index
            .as_u64()
            .and_then(|i| i.checked_sub(1))
            .and_then(|i| clips.get(i as usize))
            .ok_or("Invalid animation clip index")?,
    };
    let time = number(options, "time", 0.)?;
    let time = if switch(options, "loop", false)? && selected.duration > 0. {
        time.rem_euclid(selected.duration)
    } else {
        time.clamp(0., selected.duration)
    };
    for track in &selected.tracks {
        let values = track.sample(time)?;
        let pose = &mut poses[track.node];
        match track.property {
            Property::Translation => pose.translation = Vec3::from_slice(&values),
            Property::Scale => pose.scale = Vec3::from_slice(&values),
            Property::Rotation => pose.rotation = orientation(&values)?,
            Property::MorphTargetWeights => pose.weights = values,
        }
    }
    Ok(())
}

impl Clip {
    pub(super) fn heap_bytes(&self) -> usize {
        use retention::storage;
        self.name.capacity()
            + storage(&self.tracks)
            + self
                .tracks
                .iter()
                .map(|t| storage(&t.times) + storage(&t.values))
                .sum::<usize>()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn track(interpolation: Interpolation, values: &[f32]) -> Track {
        Track {
            node: 0,
            property: Property::MorphTargetWeights,
            interpolation,
            times: vec![0., 2.],
            width: 1,
            values: values.to_vec(),
        }
    }
    #[test]
    fn hermite_derivatives_use_elapsed_seconds() {
        let t = track(Interpolation::CubicSpline, &[0., 0., 2., 0., 1., 0.]);
        assert_eq!(t.sample(1.).unwrap(), vec![1.]);
        assert_eq!(t.sample(3.).unwrap(), vec![1.]);
        assert_eq!(t.sample(-1.).unwrap(), vec![0.]);
    }
    #[test]
    fn named_and_indexed_loops_seek_to_the_same_pose() {
        let clips = [Clip {
            name: "A".into(),
            duration: 2.,
            tracks: vec![track(Interpolation::Linear, &[0., 1.])],
        }];
        for options in [
            serde_json::json!({"clip":"A","time":-0.5,"loop":true}),
            serde_json::json!({"clip":1,"time":1.5}),
        ] {
            let mut poses = [Pose::default()];
            sample(&clips, &mut poses, &options).unwrap();
            assert_eq!(poses[0].weights, vec![0.75]);
        }
    }
}
