//! Integrate the signed area to the left of edges over a pixel. Resolve
//! overlapping contours before binning so opposite traversals cancel and an
//! even-odd hole contributes negative area. The GPU uses the same algorithm
//! as the reference rasterizer below.
use super::{Path, Point};

const BAND: usize = 8;
const MAX_ROWS: usize = 65536;
const MAX_EDGES: usize = 8192;
const MAX_REFERENCES: usize = 256 * 1024;

#[derive(Clone, Copy, Default)]
struct Edge {
    x: f32,
    y: f32,
    end: f32,
    slope: f32,
}
impl Edge {
    fn new(p: Point, q: Point) -> Option<Self> {
        let y = p.y as f32;
        let end = q.y as f32;
        let x = p.x as f32;
        let dy = end - y;
        if dy.abs() < 1e-6 {
            return None;
        }
        let slope = (q.x as f32 - x) / dy;
        (slope.is_finite() && x.is_finite() && y.is_finite() && end.is_finite()).then_some(Self {
            x,
            y,
            end,
            slope,
        })
    }
    fn area(self, left: f32, top: f32) -> f32 {
        let lo = top.max(self.y.min(self.end));
        let hi = (top + 1.).min(self.y.max(self.end));
        if lo >= hi {
            return 0.;
        }
        let a = self.slope.mul_add(lo - self.y, self.x) - left;
        let b = self.slope.mul_add(hi - self.y, self.x) - left;
        let (l, r) = (a.min(b), a.max(b));
        let avg = if l >= 1. {
            1.
        } else if r <= 0. {
            0.
        } else if l >= 0. && r <= 1. {
            0.5 * (l + r)
        } else {
            let (u, v) = (l.max(0.), r.min(1.));
            (0.5 * (v - u) * (u + v) + (r - 1.).max(0.)) / (r - l)
        };
        if self.end > self.y {
            avg * (hi - lo)
        } else {
            avg * (lo - hi)
        }
    }
    fn bands(self) -> std::ops::Range<usize> {
        let start = (self.y.min(self.end) as usize).min(MAX_ROWS) / BAND;
        let end = (self.y.max(self.end).ceil() as usize)
            .min(MAX_ROWS)
            .div_ceil(BAND);
        start..end
    }
}

/// Header rows give exclusive offsets into a flat edge table. Pack one table
/// for the filled path and its expanded stroke to paint both in a single draw.
pub(crate) struct Coverage {
    pub bounds: [u32; 4],
    bins: Vec<[u32; 3]>,
    edges: Vec<Edge>,
}

impl Coverage {
    pub fn new(fill: Option<&Path>, stroke: Option<&Path>) -> Option<Self> {
        let mut min = [f64::INFINITY; 2];
        let mut max = [f64::NEG_INFINITY; 2];
        let mut edges = Vec::new();
        let mut middle = 0;
        let mut refs = 0;
        for (i, shape) in [fill, stroke].into_iter().enumerate() {
            if i == 1 {
                middle = edges.len()
            }
            let Some(shape) = shape else { continue };
            if shape.elements().len() > MAX_EDGES {
                return None;
            }
            let b = shape.bounds();
            if b.x.abs().max(b.y.abs()).max(b.width).max(b.height) > 1e6 {
                return None;
            }
            let clean = shape.simplified();
            if clean.elements().len() > MAX_EDGES {
                return None;
            }
            for contour in clean.contours() {
                for points in contour.windows(2) {
                    let p = points[0].point;
                    let q = points[1].point;
                    min = [min[0].min(p.x), min[1].min(p.y)];
                    max = [max[0].max(p.x), max[1].max(p.y)];
                    if let Some(edge) = Edge::new(p, q) {
                        refs += edge.bands().len();
                        if refs > MAX_REFERENCES {
                            return None;
                        }
                        edges.push(edge);
                    }
                }
            }
        }
        let [x, y] = min.map(|v| (v.floor() as usize).min(MAX_ROWS));
        let [right, bottom] = max.map(|v| (v.ceil() as usize).min(MAX_ROWS));
        if x >= right || y >= bottom || edges.is_empty() {
            return None;
        }
        let start = y / BAND;
        let mut bins = vec![[0u32; 3]; bottom.div_ceil(BAND) - start];
        for (i, edge) in edges.iter().enumerate() {
            for row in edge.bands() {
                bins[row - start][usize::from(i >= middle)] += 1
            }
        }
        let mut offset = 0;
        for b in &mut bins {
            let first = offset;
            offset += b[0] + b[1];
            *b = [first, first + b[0], offset]
        }
        let mut cursor = bins.clone();
        let mut sorted = vec![Edge::default(); refs];
        for (i, edge) in edges.iter().enumerate() {
            for row in edge.bands() {
                let index = &mut cursor[row - start][usize::from(i >= middle)];
                sorted[*index as usize] = *edge;
                *index += 1;
            }
        }
        Some(Self {
            bounds: [x as u32, y as u32, (right - x) as u32, (bottom - y) as u32],
            bins,
            edges: sorted,
        })
    }
    pub fn data(&self) -> Vec<u32> {
        let mut data = Vec::with_capacity((self.edges.len() + self.bins.len() + 1) * 4);
        let first = self.bins.len() as u32 + 1;
        data.extend_from_slice(&[
            self.bounds[1] / BAND as u32,
            BAND as u32,
            self.bins.len() as u32,
            0,
        ]);
        for [a, b, c] in &self.bins {
            data.extend_from_slice(&[a + first, b + first, c + first, 0]);
        }
        for e in &self.edges {
            data.extend_from_slice(&[
                e.x.to_bits(),
                e.y.to_bits(),
                e.end.to_bits(),
                e.slope.to_bits(),
            ])
        }
        data
    }
    pub fn at(&self, x: u32, y: u32) -> [f32; 2] {
        let start = self.bounds[1] as usize / BAND;
        let [a, b, c] = self.bins[y as usize / BAND - start];
        let area = |i: u32, j: u32| {
            self.edges[i as usize..j as usize]
                .iter()
                .map(|e| e.area(x as f32, y as f32))
                .sum::<f32>()
                .abs()
                .min(1.)
        };
        [area(a, b), area(b, c)]
    }
    pub fn scissor(&self, w: u32, h: u32) -> Option<[u32; 4]> {
        let [x, y, width, height] = self.bounds;
        (x < w && y < h).then(|| [x, y, width.min(w - x), height.min(h - y)])
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn thin_edges_have_fractional_coverage_and_retraces_cancel() {
        let a = Path::svg("M1.7 6 H20 V18 H1.7 Z M4 8 H7 V11 H4 Z M1 2 L10 5 L1 2").unwrap();
        let p = Coverage::new(Some(&a), None).unwrap();
        assert_eq!(p.bounds, [1, 6, 19, 12]);
        assert!((p.at(1, 7)[0] - 0.3).abs() < 0.0001);
        assert_eq!(p.at(3, 9), [1., 0.]);
        assert_eq!(p.at(5, 9), [0., 0.]);
        assert_eq!(p.scissor(12, 8), Some([1, 6, 11, 2]));
    }
    #[test]
    fn opposite_edges_touch_at_a_single_corner() {
        let a = Path::svg("M0 0L8 8L0 8Z M8 8L16 8L16 16Z").unwrap();
        let b = Path::svg("M6 6L10 6L10 10L6 10Z").unwrap();
        let p = Coverage::new(Some(&a), Some(&b)).unwrap();
        assert_eq!(p.at(7, 7), [0.5, 1.]);
        assert_eq!(p.at(8, 8), [0.5, 1.]);
        assert_eq!(p.at(8, 7), [0., 1.]);
        assert_eq!(p.at(7, 8), [0., 1.]);
    }
    #[test]
    fn wrapped_trim_segments_remain_disconnected() {
        let path = Path::svg("M0 0 C10 8 8 -8 18 0").unwrap();
        let mut p = path.trim(0.8, 1.);
        p.append(&path.trim(0., 0.2));
        assert_eq!(p.contours().count(), 2);
        assert!((p.length() - path.length() * 0.4).abs() < 0.05);
    }
}
