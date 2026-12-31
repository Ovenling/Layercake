//! Pack reflected std140 members using compiler-provided offsets and strides.
use crate::paint::color;
use serde_json::Value;

pub(crate) struct Frame {
    pub matrix: [f32; 16],
    pub opacity: f32,
    pub frame: f64,
    pub fps: f64,
    pub width: f64,
    pub height: f64,
    pub ratio: f64,
    pub channels: [[f32; 2]; 4],
}

pub(crate) struct Member {
    pub name: String,
    pub offset: i32,
    pub size: i32,
    pub scalar: i32, // 0 = float, 1 = integer or bool, 2 = double
    pub lanes: i32,
    pub count: i32, // zero for a non-array, negative for unsupported arrays
    pub stride: i32,
}

fn number(text: &str) -> f64 {
    text.trim().parse().unwrap_or(0.)
}

fn vector(value: &Value) -> [f64; 4] {
    let mut values = [0.; 4];
    match value {
        Value::Array(items) => {
            for (slot, item) in values.iter_mut().zip(items.iter()) {
                *slot = item.as_f64().unwrap_or(0.);
            }
        }
        Value::String(text) => {
            if let Some(rgba) = color::parse(text) {
                return color::floats(rgba).map(f64::from);
            }
            let nums = text
                .split(|c: char| c == ',' || c.is_whitespace())
                .filter(|s| !s.is_empty());
            for (slot, word) in values.iter_mut().zip(nums) {
                *slot = number(word);
            }
        }
        _ => {}
    }
    values
}

struct Block<'a> {
    bytes: &'a mut [u8],
}

impl Block<'_> {
    fn write(&mut self, offset: usize, bytes: &[u8]) {
        self.bytes[offset..offset + bytes.len()].copy_from_slice(bytes);
    }
    fn fits(&self, offset: usize, size: usize) -> bool {
        offset
            .checked_add(size)
            .is_some_and(|end| end <= self.bytes.len())
    }
    fn vector(&mut self, offset: usize, scalar: i32, lanes: usize, values: [f64; 4]) {
        let step = if scalar == 2 { 8 } else { 4 };
        if !self.fits(offset, step * lanes) {
            return;
        }
        for (i, v) in values[..lanes].iter().enumerate() {
            let at = offset + step * i;
            match scalar {
                1 => self.write(at, &(v.round() as i64 as i32).to_ne_bytes()),
                2 => self.write(at, &v.to_ne_bytes()),
                _ => self.write(at, &(*v as f32).to_ne_bytes()),
            }
        }
    }
    fn member(&mut self, m: &Member, f: &Frame, values: &Value) {
        let Ok(offset) = usize::try_from(m.offset) else {
            return;
        };
        if !(1..=4).contains(&m.lanes) {
            return;
        }
        let lanes = m.lanes as usize;
        let name = m.name.as_str();
        let seconds = if f.fps > 0. { f.frame / f.fps } else { 0. };
        let value = match name {
            "layercake_matrix" | "qt_Matrix" => {
                if self.fits(offset, 64) {
                    for (i, v) in f.matrix.iter().enumerate() {
                        self.write(offset + 4 * i, &v.to_ne_bytes());
                    }
                }
                return;
            }
            "layercake_opacity" | "qt_Opacity" => [f.opacity as f64, 0., 0., 0.],
            "layercake_time" => [seconds, 0., 0., 0.],
            "layercake_frame" => [f.frame, 0., 0., 0.],
            "layercake_fps" => [f.fps, 0., 0., 0.],
            "layercake_resolution" => [f.width, f.height, 0., 0.],
            "layercake_pixel_ratio" => [f.ratio, 0., 0., 0.],
            "shadertoy_channel_resolution" => {
                // vec3[4] has a 16-byte stride. Leave padding untouched.
                if self.fits(offset, 60) {
                    for (i, &[w, h]) in f.channels.iter().enumerate() {
                        self.vector(offset + 16 * i, 0, 3, [w as f64, h as f64, 1., 0.]);
                    }
                }
                return;
            }
            _ => {
                let Some(value) = values.get(name) else {
                    if name == "shadertoy_date" {
                        self.vector(offset, m.scalar, lanes, [1970., 1., 1., seconds % 86400.]);
                    }
                    return;
                };
                if m.count != 0 {
                    let Some(items) = value.as_array() else {
                        return;
                    };
                    // std140 vec4 arrays have at least 16 bytes of stride.
                    let stride = if m.stride > 0 { m.stride as usize } else { 16 };
                    if m.count < 0
                        || m.scalar != 0
                        || lanes != 4
                        || items.len() != m.count as usize
                        || stride < 16
                        || stride.checked_mul(items.len()) != usize::try_from(m.size).ok()
                        || !self.fits(offset, m.size as usize)
                    {
                        return;
                    }
                    for (i, item) in items.iter().enumerate() {
                        self.vector(offset + i * stride, 0, 4, vector(item));
                    }
                    return;
                }
                if lanes == 1 {
                    let n = match value {
                        Value::Number(n) => n.as_f64().unwrap_or_default(),
                        Value::Bool(b) => f64::from(*b),
                        Value::String(s) => number(s),
                        _ => 0.,
                    };
                    [n, 0., 0., 0.]
                } else {
                    vector(value)
                }
            }
        };
        self.vector(offset, m.scalar, lanes, value);
    }
}

pub(crate) fn pack(members: &[Member], frame: &Frame, values: &Value, bytes: &mut [u8]) {
    let mut block = Block { bytes };
    for member in members {
        block.member(member, frame, values)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn uniform(name: &str, offset: i32, lanes: i32) -> Member {
        Member {
            name: name.into(),
            scalar: 0,
            offset,
            size: lanes * 4,
            lanes,
            count: 0,
            stride: 0,
        }
    }
    fn frame() -> Frame {
        Frame {
            matrix: [0.5; 16],
            opacity: 0.25,
            frame: 120.,
            fps: 30.,
            width: 960.,
            height: 540.,
            ratio: 1.5,
            channels: [[640., 360.]; 4],
        }
    }
    fn float(bytes: &[u8], offset: usize) -> f32 {
        f32::from_ne_bytes(bytes[offset..offset + 4].try_into().unwrap())
    }
    #[test]
    fn packing_uses_native_endian_scalars_and_leaves_padding_alone() {
        let members = [
            uniform("qt_Matrix", 0, 1),
            uniform("layercake_time", 64, 1),
            Member {
                scalar: 1,
                ..uniform("frames", 68, 1)
            },
            Member {
                scalar: 2,
                ..uniform("exact", 72, 1)
            },
            uniform("shadertoy_channel_resolution", 80, 3),
            uniform("shadertoy_date", 144, 4),
            uniform("layercake_resolution", 160, 2),
        ];
        let values = json!({"frames": -3.5, "exact": 42.25});
        let mut bytes = [0x5a; 168];
        pack(&members, &frame(), &values, &mut bytes);
        assert_eq!(float(&bytes, 60), 0.5);
        assert_eq!(float(&bytes, 64), 4.);
        assert_eq!(&bytes[68..72], &(-4_i32).to_ne_bytes());
        assert_eq!(&bytes[72..80], &42.25_f64.to_ne_bytes());
        assert_eq!(float(&bytes, 128), 640.);
        assert_eq!(&bytes[140..144], &[0x5a; 4]);
        assert_eq!(float(&bytes, 156), 4.);
        assert_eq!(float(&bytes, 164), 540.);
    }
    #[test]
    fn arrays_are_checked_before_the_first_write() {
        let mut bytes = [0; 40];
        let values = json!({"points": ["red", "1.5, 2 3 4"]});
        let block = &mut Block { bytes: &mut bytes };
        let mut m = Member {
            count: 2,
            size: 32,
            ..uniform("points", 4, 4)
        };
        for (offset, stride, count) in [
            (-1, 16, 2),
            (12, 16, 2),
            (4, 4, 2),
            (4, 16, 3),
            (4, i32::MAX, 2),
        ] {
            m.offset = offset;
            m.stride = stride;
            m.count = count;
            block.member(&m, &frame(), &values);
            assert_eq!(block.bytes, &[0; 40]);
        }
        m.stride = 0;
        block.member(&m, &frame(), &values);
        assert_eq!(float(&bytes, 4), 1.);
        assert_eq!(float(&bytes, 16), 1.);
        assert_eq!(float(&bytes, 20), 1.5);
        assert_eq!(float(&bytes, 32), 4.);
    }
}
