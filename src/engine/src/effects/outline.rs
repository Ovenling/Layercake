//! CPU counterpart of contour-init.comp and the directed dashed-outline
//! shader. Traverse cells in shader index order, but store only crossings.
//! This keeps empty space out of the contour and smoothing buffers.
use super::{Image, Options, Target, channels, image::byte, rgba};
use crate::{
    geometry::{Point, pt},
    scene::value::Value,
};

const NONE: usize = usize::MAX;

#[derive(Clone, Copy, Default)]
struct Vertex {
    level: f32,
    strength: f32,
}

// Ignore opacity changes inside a filled region. Preserve fractional
// coverage on the edge, including the physical border of the texture.
fn vertices(src: Image, y: i32, row: &mut [Vertex]) {
    if y < 0 || y >= src.height() {
        row.fill(Vertex::default());
        return;
    }
    let width = src.width();
    for x in 0..width {
        let mut high = 0;
        let mut low = 255;
        for dy in -1..=1 {
            if !(0..src.height()).contains(&(y + dy)) {
                low = 0;
                continue;
            }
            let scan = src.row(y + dy);
            for dx in -1..=1 {
                let alpha = scan.get((x + dx) as usize).copied().unwrap_or(0) >> 24;
                high = high.max(alpha);
                low = low.min(alpha);
            }
        }
        let level = if low > 0 {
            1.
        } else {
            (src.at(x, y) >> 24) as f32 / high.max(1) as f32
        };
        row[x as usize + 1] = Vertex {
            level,
            strength: high as f32 / 255.,
        };
    }
}

struct Segment {
    a: Point,
    b: Point,
    span: f64,
    previous: usize,
    next: usize,
    strength: f32,
    prefix: f64,
    closed: bool,
}
fn length(a: Point, b: Point) -> f64 {
    (b.x - a.x).hypot(b.y - a.y).max(0.00001)
}
fn dot(a: Point, b: Point) -> f64 {
    a.x * b.x + a.y * b.y
}

// Split each pixel cell along its top-left to bottom-right diagonal.
// A crossing has exactly two intersections. Orient it with the filled
// region on the left so holes run in the opposite direction.
fn crossing(v: [Point; 3], samples: [Vertex; 3], links: [usize; 3]) -> Option<Segment> {
    let inside = samples.map(|s| s.level >= 0.5);
    if inside[0] == inside[1] && inside[1] == inside[2] {
        return None;
    }
    let mut ends = [(Point::default(), NONE); 2];
    let mut count = 0;
    let mut inner = v[0];
    for i in 0..3 {
        let j = (i + 1) % 3;
        if inside[i] {
            inner = v[i];
        }
        if inside[i] == inside[j] {
            continue;
        }
        let t = ((0.5 - samples[i].level) / (samples[j].level - samples[i].level)).clamp(0., 1.);
        ends[count] = (v[i] + (v[j] - v[i]) * t as f64, links[i]);
        count += 1;
    }
    let d = inner - ends[0].0;
    let t = ends[1].0 - ends[0].0;
    if t.x * d.y - t.y * d.x < 0. {
        ends.swap(0, 1);
    }
    let [(a, previous), (b, next)] = ends;
    let strength = samples.iter().map(|s| s.strength).fold(0., f32::max);
    Some(Segment {
        a,
        b,
        span: length(a, b),
        previous,
        next,
        strength,
        prefix: -1.,
        closed: false,
    })
}

fn contours(image: Image) -> Vec<Segment> {
    let w = image.width() as usize;
    let h = image.height() as usize;
    let stride = 2 * (w + 1);
    let mut previous = vec![Vertex::default(); w + 2];
    let mut current = previous.clone();
    let mut indices = Vec::new();
    let mut segments = Vec::new();
    for y in 0..=h {
        vertices(image, y as i32, &mut current);
        for x in 0..=w {
            let samples = [previous[x], previous[x + 1], current[x + 1], current[x]];
            let inside = samples[0].level >= 0.5;
            if samples.iter().all(|s| (s.level >= 0.5) == inside) {
                continue;
            }
            let id = y * stride + 2 * x;
            let nw = pt(x as f64 - 0.5, y as f64 - 0.5);
            let points = [nw, nw + pt(1., 0.), nw + pt(1., 1.), nw + pt(0., 1.)];
            let links = [
                [
                    if y > 0 { id - stride + 1 } else { NONE },
                    if x < w { id + 3 } else { NONE },
                    id + 1,
                ],
                [
                    id,
                    if y < h { id + stride } else { NONE },
                    if x > 0 { id - 2 } else { NONE },
                ],
            ];
            for (side, ids) in [[0, 1, 2], [0, 2, 3]].into_iter().enumerate() {
                if let Some(segment) =
                    crossing(ids.map(|i| points[i]), ids.map(|i| samples[i]), links[side])
                {
                    indices.push(id + side);
                    segments.push(segment);
                }
            }
        }
        std::mem::swap(&mut previous, &mut current);
    }
    for segment in &mut segments {
        segment.next = indices.binary_search(&segment.next).unwrap_or(NONE);
        segment.previous = indices.binary_search(&segment.previous).unwrap_or(NONE);
    }
    segments
}

fn position(segments: &[Segment], mut index: usize, mut offset: f64) -> Point {
    for _ in 0..48 {
        let s = &segments[index];
        if offset < 0. && s.previous != NONE {
            index = s.previous;
            offset += segments[index].span;
        } else if offset > s.span && s.next != NONE {
            offset -= s.span;
            index = s.next;
        } else {
            break;
        }
    }
    let s = &segments[index];
    s.a + (s.b - s.a) * (offset / s.span).clamp(0., 1.)
}

fn smooth(segments: &mut [Segment]) {
    // Use a fixed physical distance so raster zigzags cannot change the
    // dash phase as a moving contour crosses a pixel boundary.
    let points: Vec<_> = segments
        .iter()
        .enumerate()
        .map(|(i, s)| {
            let mut radius = 2_f64;
            let mut perimeter = 0.;
            let mut at = i;
            for _ in 0..64 {
                let edge = &segments[at];
                perimeter += edge.span;
                at = edge.next;
                if at == i {
                    radius = radius.min(perimeter * 0.12);
                    break;
                }
                if perimeter >= 16. || at == NONE {
                    break;
                }
            }
            [0., s.span].map(|d| {
                (position(segments, i, d - radius)
                    + position(segments, i, d) * 2.
                    + position(segments, i, d + radius))
                    * 0.25
            })
        })
        .collect();
    for (s, [a, b]) in segments.iter_mut().zip(points) {
        s.a = a;
        s.b = b;
        s.span = length(a, b);
    }
}

fn measure(segments: &mut [Segment]) {
    // The first crossing in each loop is the same origin as the GPU's
    // lowest-index list-ranking pass.
    let mut path = Vec::new();
    for root in 0..segments.len() {
        if segments[root].prefix >= 0. {
            continue;
        }
        path.clear();
        let mut at = root;
        let mut perimeter = 0.;
        while at != NONE && segments[at].prefix < 0. {
            let s = &mut segments[at];
            s.prefix = perimeter;
            perimeter += s.span;
            path.push(at);
            at = s.next;
        }
        if at == root && perimeter > 0.01 {
            for &index in &path {
                segments[index].closed = true;
            }
        }
    }
}

// Open paths render as native vector strokes. Closed contours sample
// image coverage. Both use exactly the same widths, spacing and clock.
#[derive(Clone, Copy)]
pub(crate) struct Dashes {
    pub amount: f64,
    pub width: f64,
    pub dash_width: f64,
    pub dash: f64,
    pub gap: f64,
    pub shift: f64,
}
pub(crate) struct Paint {
    pub dashes: Dashes,
    pub color: [u8; 4],
    pub mark: [u8; 4],
}

fn color(o: Options, key: &str, default: [u8; 3]) -> [u8; 4] {
    let values = o.array(key);
    let [r, g, b] = if values.len() >= 3 {
        std::array::from_fn(|i| {
            let channel = values[i].number().unwrap_or(0.).clamp(0., 1.) as f32;
            let word = (channel * 65535.).round() as u32;
            ((word + 128) / 257) as u8
        })
    } else if let Some(Value::String(text)) = o.get(key) {
        let [r, g, b, _] = crate::paint::color::parse(text).unwrap_or_default();
        [r, g, b]
    } else {
        default
    };
    [r, g, b, 255]
}

impl Dashes {
    fn parse(o: Options, seconds: f64) -> Self {
        let width = o.number("stroke_width", 10.).clamp(1., 24.);
        let requested = o.number("dash_width", 0.).clamp(0., 24.);
        let dash_width = if requested > 0. {
            requested
        } else {
            (width * 0.4).min(3.)
        };
        let shift = o.number("phase", 0.).clamp(-10000., 10000.)
            + (seconds + o.number("time_offset", 0.).clamp(-100000., 100000.))
                * o.number("speed", 36.).clamp(-100., 100.)
            + o.number("dash_offset", 0.);
        Self {
            amount: o.unit("amount", 1.),
            width,
            dash_width: dash_width.clamp(0.25, width - 0.5),
            dash: o.number("dash_length", 12.).clamp(1., 256.),
            gap: o.number("gap_length", 8.).clamp(0., 256.),
            shift,
        }
    }
}
impl Paint {
    pub(crate) fn stroke(params: &serde_json::Value, seconds: f64) -> Option<Self> {
        let values = Value::from_json(params);
        let paint = Self::parse(Options(values.object()?), seconds);
        (paint.dashes.amount > 0.).then_some(paint)
    }
    fn parse(o: Options, seconds: f64) -> Self {
        Self {
            dashes: Dashes::parse(o, seconds),
            color: color(o, "color", [255; 3]),
            mark: color(o, "dash_color", [16, 24, 39]),
        }
    }
    fn pixel(&self, hit: Hit, pixel: u32) -> u32 {
        let d = self.dashes;
        let half_width = d.width * 0.5;
        if hit.squared > (half_width + 1.).powi(2) {
            return pixel;
        }
        let pitch = d.dash + d.gap;
        let along = (hit.along - d.shift).rem_euclid(pitch);
        let end = if d.gap <= 0. || along <= d.dash {
            0.
        } else {
            (along - d.dash).min(pitch - along)
        };
        let edge = |d: f64, r: f64, f: f64| {
            let t = ((d - (r - f)) / (2. * f)).clamp(0., 1.);
            1. - t * t * (3. - 2. * t)
        };
        let mark = edge((hit.squared + end * end).sqrt(), d.dash_width * 0.5, 0.65);
        let amount = edge(hit.squared.sqrt(), half_width, 0.7) * hit.strength as f64 * d.amount;
        if amount <= 0. {
            return pixel;
        }
        let original = channels(pixel);
        rgba(std::array::from_fn(|i| {
            let base = self.color[i] as f64;
            let mixed = base + (self.mark[i] as f64 - base) * mark;
            byte(mixed * amount + original[i] as f64 * (1. - amount))
        }))
    }
}
#[derive(Clone, Copy)]
struct Hit {
    squared: f64,
    along: f64,
    strength: f32,
}

fn draw(src: Image, out: &mut Target, paint: Paint) {
    let mut segments = contours(src);
    smooth(&mut segments);
    measure(&mut segments);
    let reach = paint.dashes.width * 0.5 + 1.;
    let w = src.width() as usize;
    let h = src.height() as usize;
    // Limit the nearest-edge working set to one row. Keep segment order
    // stable at equal distances, including where two contours almost meet.
    let mut rows = vec![Vec::new(); h];
    for s in segments.iter().filter(|s| s.closed) {
        let top = (s.a.y.min(s.b.y) - reach).floor() as usize;
        let bottom = ((s.a.y.max(s.b.y) + reach).ceil() as usize).min(h - 1);
        for row in &mut rows[top..=bottom] {
            row.push(s);
        }
    }
    let none = Hit {
        squared: f64::MAX,
        along: 0.,
        strength: 0.,
    };
    let mut nearest = vec![none; w];
    for (y, edges) in rows.into_iter().enumerate() {
        nearest.fill(none);
        for s in edges {
            let ab = s.b - s.a;
            let denominator = dot(ab, ab).max(1e-10);
            let left = (s.a.x.min(s.b.x) - reach).floor() as usize;
            let right = ((s.a.x.max(s.b.x) + reach).ceil() as usize).min(w - 1);
            for (x, hit) in nearest.iter_mut().enumerate().take(right + 1).skip(left) {
                let delta = pt(x as f64 + 0.5, y as f64 + 0.5) - s.a;
                let t = (dot(delta, ab) / denominator).clamp(0., 1.);
                let d = delta - ab * t;
                let squared = dot(d, d);
                if squared < hit.squared {
                    *hit = Hit {
                        squared,
                        along: s.prefix + t * s.span,
                        strength: s.strength,
                    };
                }
            }
        }
        let input = src.row(y as i32);
        for ((dest, &pixel), &hit) in out.row(y as i32).iter_mut().zip(input).zip(&nearest) {
            *dest = paint.pixel(hit, pixel);
        }
    }
}

pub(in crate::effects) fn dashed_outline(
    src: Image,
    mut out: Target,
    options: Options,
    seconds: f64,
) -> bool {
    if !out.accepts(src) {
        return false;
    }
    let paint = Paint::parse(options, seconds);
    if paint.dashes.amount == 0. {
        return false;
    }
    draw(src, &mut out, paint);
    true
}
