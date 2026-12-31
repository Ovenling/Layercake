//! SVG paint operations stay ordered. The native Boolean backend resolves
//! intersections and winding for matching only. Preserve the authored paths,
//! including all Béziers and fill rules, for the two exact endpoints.
use super::{Edge, Path, Point, curve::Bounds};

const MAX_CONTOURS: usize = 256;

#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub(crate) struct Color(pub [f32; 4]);

pub(crate) struct Layer<'a> {
    pub original: &'a Path,
    pub region: &'a Path,
    pub color: Color,
}

struct Contour {
    points: Vec<Point>,
    center: Point,
    area: f64,
}

impl Contour {
    fn collect(region: &Path) -> Result<Vec<Self>, &'static str> {
        let mut result = Vec::new();
        for elements in region.contours() {
            let mut points = vec![elements[0].point];
            for (_, edge) in Edge::indexed(elements) {
                points.push(edge.end());
            }
            if points.len() < 3 {
                continue;
            }
            if result.len() >= MAX_CONTOURS {
                return Err("SVG exceeds contour limit");
            }
            if !points[0].near(points[points.len() - 1]) {
                points.push(points[0]);
            }
            let mut bounds = Bounds::default();
            let mut area = 0.;
            for (i, &p) in points.iter().enumerate() {
                bounds.include(p);
                let q = points[(i + 1) % points.len()];
                area += p.x * q.y - p.y * q.x;
            }
            result.push(Self {
                points,
                center: bounds.rect().center(),
                area: area.abs() / 2.,
            });
        }
        Ok(result)
    }

    fn sample(&self, count: usize) -> Vec<Point> {
        let mut lengths = Vec::with_capacity(self.points.len());
        let mut total = 0.;
        lengths.push(total);
        for pair in self.points.windows(2) {
            total += (pair[1] - pair[0]).length();
            lengths.push(total);
        }
        let mut edge = 1;
        (0..count)
            .map(|i| {
                let distance = total * i as f64 / count as f64;
                while edge + 1 < lengths.len() && lengths[edge] < distance {
                    edge += 1;
                }
                let span = lengths[edge] - lengths[edge - 1];
                let t = if span > 0. {
                    (distance - lengths[edge - 1]) / span
                } else {
                    0.
                };
                let start = self.points[edge - 1];
                start + (self.points[edge] - start) * t
            })
            .collect()
    }
}

fn align(from: &[Point], to: &mut [Point]) {
    let n = from.len();
    let mut best = f64::INFINITY;
    let mut best_offset = 0;
    let mut reverse = false;
    for backwards in [false, true] {
        for offset in 0..n {
            let mut cost = 0.;
            let mut j = offset;
            for &p in from {
                cost += (p - to[j]).squared();
                if cost >= best {
                    break;
                }
                if backwards {
                    j = if j == 0 { n - 1 } else { j - 1 };
                } else {
                    j = if j + 1 == n { 0 } else { j + 1 };
                }
            }
            if cost < best {
                best = cost;
                best_offset = offset;
                reverse = backwards;
            }
        }
    }
    to.rotate_left(best_offset);
    if reverse {
        to[1..].reverse();
    }
}

struct Pair {
    from: Vec<Point>,
    to: Vec<Point>,
}

fn pair(from: &[Contour], to: &[Contour], samples: usize) -> Vec<Pair> {
    let mut result = Vec::with_capacity(from.len().max(to.len()));
    let mut used = vec![false; to.len()];
    for a in from {
        let mut best = f64::INFINITY;
        let mut nearest = None;
        for (i, b) in to.iter().enumerate() {
            if used[i] {
                continue;
            }
            let cost = (a.center - b.center).squared() + (a.area - b.area).abs();
            if cost < best {
                nearest = Some(i);
                best = cost;
            }
        }
        let start = a.sample(samples);
        let end = if let Some(index) = nearest {
            used[index] = true;
            let mut points = to[index].sample(samples);
            align(&start, &mut points);
            points
        } else {
            vec![a.center; samples]
        };
        result.push(Pair {
            from: start,
            to: end,
        });
    }
    for (i, b) in to.iter().enumerate() {
        if !used[i] {
            result.push(Pair {
                from: vec![b.center; samples],
                to: b.sample(samples),
            });
        }
    }
    result
}

struct Endpoint {
    path: Path,
    color: Color,
}

impl Endpoint {
    fn new(layer: Option<&Layer<'_>>, other: Option<&Layer<'_>>) -> Self {
        if let Some(layer) = layer {
            return Self {
                path: layer.original.clone(),
                color: layer.color,
            };
        }
        let mut color = other.map_or(Color::default(), |l| l.color);
        color.0[3] = 0.;
        Self {
            path: Path::default(),
            color,
        }
    }
}

struct LayerPair {
    from: Endpoint,
    to: Endpoint,
    contours: Vec<Pair>,
}

#[derive(Default)]
pub(crate) struct Morph {
    layers: Vec<LayerPair>,
    count: usize,
}

impl Path {
    pub fn check_morph(&self) -> Result<(), &'static str> {
        if self.elements().len() > 100_000 {
            return Err("Path exceeds morph geometry limits");
        }
        if self
            .elements()
            .iter()
            .any(|e| !e.point.finite() || e.point.x.abs().max(e.point.y.abs()) > 1e9)
        {
            return Err("Path exceeds morph coordinate limits");
        }
        if self
            .contours()
            .any(|c| !c[0].point.near(c[c.len() - 1].point))
        {
            return Err("morph requires closed native paths");
        }
        Ok(())
    }
}

impl Morph {
    pub fn add(
        &mut self,
        a: Option<&Layer<'_>>,
        b: Option<&Layer<'_>>,
        samples: usize,
    ) -> Result<(), &'static str> {
        if !(16..=512).contains(&samples) {
            return Err("Invalid morph sample count");
        }
        if self.layers.len() >= 128 {
            return Err("Too many morph layers");
        }
        let from = a.map_or_else(|| Ok(vec![]), |l| Contour::collect(l.region))?;
        let to = b.map_or_else(|| Ok(vec![]), |l| Contour::collect(l.region))?;
        let count = self.count + from.len().max(to.len());
        if count > MAX_CONTOURS {
            return Err("SVG morph exceeds total contour limit");
        }
        self.count = count;
        self.layers.push(LayerPair {
            from: Endpoint::new(a, b),
            to: Endpoint::new(b, a),
            contours: pair(&from, &to, samples),
        });
        Ok(())
    }

    pub fn len(&self) -> usize {
        self.layers.len()
    }

    pub fn sample(&self, index: usize, t: f64) -> Option<(Path, Color)> {
        let layer = self.layers.get(index)?;
        if !t.is_finite() {
            return None;
        }
        if t <= 0. {
            return Some((layer.from.path.clone(), layer.from.color));
        }
        if t >= 1. {
            return Some((layer.to.path.clone(), layer.to.color));
        }
        let mut path = Path::default();
        for pair in &layer.contours {
            let points = pair
                .from
                .iter()
                .zip(&pair.to)
                .map(|(&a, &b)| a + (b - a) * t);
            path.extend_polyline(points, true);
        }
        let color = Color(std::array::from_fn(|i| {
            let a = f64::from(layer.from.color.0[i]);
            let b = f64::from(layer.to.color.0[i]);
            (a + (b - a) * t) as f32
        }));
        Some((path, color))
    }
}
