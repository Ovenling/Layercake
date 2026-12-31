//! A .cube table is indexed in red, green, blue order with red varying
//! fastest. Cache the parsed tables and keep the lock out of the pixel loop.
use super::{Pixel, clamp};
use crate::scene::value::Key;
use std::sync::{Arc, Mutex};

pub(super) struct Cube {
    size: usize,
    min: [f64; 3],
    max: [f64; 3],
    values: Vec<[f64; 3]>,
}

impl Cube {
    fn parse(content: &str) -> Option<Self> {
        let mut cube = Self {
            size: 0,
            min: [0.; 3],
            max: [1.; 3],
            values: Vec::new(),
        };
        let number = |s: &str| {
            s.parse::<f64>()
                .ok()
                .filter(|n| n.is_finite())
                .unwrap_or(0.)
        };
        let triplet = |r: &str, g: &str, b: &str| [number(r), number(g), number(b)];
        for raw in content.lines() {
            let line = raw.split('#').next()?.trim();
            if line.is_empty() || line.starts_with("TITLE") {
                continue;
            }
            let mut words = line.split_whitespace();
            match (
                words.next(),
                words.next(),
                words.next(),
                words.next(),
                words.next(),
            ) {
                (Some("LUT_3D_SIZE"), Some(s), None, None, None) => {
                    cube.size = s.parse().ok()?;
                    if !(2..=256).contains(&cube.size) {
                        return None;
                    }
                }
                (Some("DOMAIN_MIN"), Some(r), Some(g), Some(b), None) => {
                    cube.min = triplet(r, g, b)
                }
                (Some("DOMAIN_MAX"), Some(r), Some(g), Some(b), None) => {
                    cube.max = triplet(r, g, b)
                }
                (Some(r), Some(g), Some(b), None, None) if cube.size > 0 => {
                    if cube.values.len() >= cube.size.pow(3) {
                        return None;
                    }
                    cube.values.push(triplet(r, g, b));
                }
                _ => {}
            }
        }
        (cube.size >= 2 && cube.values.len() == cube.size.pow(3)).then_some(cube)
    }

    pub fn load(content: &Key) -> Option<Arc<Self>> {
        static TABLES: Mutex<Vec<(Key, Arc<Cube>)>> = Mutex::new(Vec::new());
        let lookup = |tables: &[(Key, Arc<Cube>)]| {
            tables
                .iter()
                .find(|(key, _)| key == content)
                .map(|(_, c)| Arc::clone(c))
        };
        if let Some(cube) = lookup(&TABLES.lock().ok()?) {
            return Some(cube);
        }
        let cube = Arc::new(Self::parse(content)?);
        let mut tables = TABLES.lock().ok()?;
        if let Some(found) = lookup(&tables) {
            return Some(found);
        }
        if tables.len() == 4 {
            tables.remove(0);
        }
        tables.push((Arc::clone(content), Arc::clone(&cube)));
        Some(cube)
    }

    pub fn map(&self, c: Pixel) -> Pixel {
        let end = self.size - 1;
        let axis = |i: usize| {
            let pos = clamp((c.rgb[i] - self.min[i]) / (self.max[i] - self.min[i]).max(0.000001))
                * end as f64;
            let low = pos as usize;
            (low, (low + 1).min(end), pos - low as f64)
        };
        let (x0, x1, x) = axis(0);
        let (y0, y1, y) = axis(1);
        let (z0, z1, z) = axis(2);
        let at = |x: usize, y: usize, z: usize| Pixel {
            rgb: self.values[(z * self.size + y) * self.size + x],
            a: c.a,
        };
        let row = |j, k| at(x0, j, k).mix(at(x1, j, k), x);
        let plane = |k| row(y0, k).mix(row(y1, k), y);
        plane(z0).mix(plane(z1), z)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    const IDENTITY: &str = "TITLE test\nLUT_3D_SIZE 2 # samples per axis\n0 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1";
    #[test]
    fn trilinear_domains_and_cache() {
        let key: Key = IDENTITY.into();
        let cube = Cube::load(&key).unwrap();
        assert!(Arc::ptr_eq(&cube, &Cube::load(&key).unwrap()));
        let c = Pixel {
            rgb: [0.125, 0.5, 0.75],
            a: 0.6,
        };
        assert_eq!(cube.map(c), c);
        let scaled = Cube::parse(&format!(
            "DOMAIN_MIN -1 0 0\nDOMAIN_MAX 1 0.5 2\n{IDENTITY}"
        ))
        .unwrap();
        assert_eq!(scaled.map(c).rgb, [0.5625, 1., 0.375]);
        assert!(Cube::parse("LUT_3D_SIZE 257").is_none());
        assert!(Cube::parse("LUT_3D_SIZE 2\n0 1 0").is_none());
        assert!(Cube::parse(&format!("{IDENTITY}\n0 1 0")).is_none());
    }
}
