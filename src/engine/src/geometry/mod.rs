//! One path model for Lua, the scene protocol and both renderers. Curves stay
//! cubic through trimming and clipping.
mod background;
pub(crate) mod connectors;
mod coverage;
mod curve;
mod gaps;
mod region;
pub(crate) use coverage::Coverage;
pub(crate) mod metrics;
pub(crate) mod morph;
mod particles;
pub(crate) mod shapes;
mod svg;
#[cfg(test)]
mod tests;
pub(crate) mod transform;

use crate::scene::value::{Properties, Value};
use curve::{Cubic, Edge};
use metrics::Metrics;
use std::{
    ops::{Add, Mul, Sub},
    sync::{Arc, OnceLock},
};

#[derive(Default, Clone, Copy, Debug, PartialEq)]
pub(crate) struct Point {
    pub(crate) x: f64,
    pub(crate) y: f64,
}

pub(crate) const fn pt(x: f64, y: f64) -> Point {
    Point { x, y }
}

impl Add for Point {
    type Output = Point;
    fn add(self, b: Point) -> Point {
        pt(self.x + b.x, self.y + b.y)
    }
}

impl Sub for Point {
    type Output = Point;
    fn sub(self, b: Point) -> Point {
        pt(self.x - b.x, self.y - b.y)
    }
}

impl Mul<f64> for Point {
    type Output = Point;
    fn mul(self, t: f64) -> Point {
        pt(self.x * t, self.y * t)
    }
}

impl Point {
    fn length(self) -> f64 {
        self.x.hypot(self.y)
    }

    fn squared(self) -> f64 {
        self.x * self.x + self.y * self.y
    }

    fn mix(self, to: Self, t: f64) -> Self {
        self * (1. - t) + to * t
    }

    fn finite(self) -> bool {
        self.x.is_finite() && self.y.is_finite()
    }

    fn near(self, other: Self) -> bool {
        fn equal(a: f64, b: f64) -> bool {
            if a == 0. || b == 0. {
                (a - b).abs() <= 1e-12
            } else {
                (a - b).abs() * 1e12 <= a.abs().min(b.abs())
            }
        }
        equal(self.x, other.x) && equal(self.y, other.y)
    }
}

#[derive(Default, Clone, Copy, Debug, PartialEq)]
pub(crate) struct Rect {
    pub x: f64,
    pub y: f64,
    pub width: f64,
    pub height: f64,
}

impl Rect {
    fn center(self) -> Point {
        pt(self.x + self.width * 0.5, self.y + self.height * 0.5)
    }

    fn contains(self, p: Point) -> bool {
        self.width > 0.
            && self.height > 0.
            && p.x >= self.x
            && p.x <= self.x + self.width
            && p.y >= self.y
            && p.y <= self.y + self.height
    }
}

// Stable wire tags. A cubic is CURVE, DATA, DATA. Close draws the last edge
// back to the contour start and the next drawing command begins a new contour.
pub(crate) const MOVE: i32 = 0;
pub(crate) const LINE: i32 = 1;
pub(crate) const CURVE: i32 = 2;
pub(crate) const DATA: i32 = 3;

#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) struct Element {
    pub point: Point,
    pub kind: i32,
}

#[derive(Default, Debug)]
struct Storage {
    elements: Vec<Element>,
    origin: usize,
    closed: bool,
    winding: bool,
    metrics: OnceLock<Metrics>,
    bounds: OnceLock<Rect>,
    encoded: OnceLock<Value>,
}

impl Clone for Storage {
    fn clone(&self) -> Self {
        Self {
            elements: self.elements.clone(),
            origin: self.origin,
            closed: self.closed,
            winding: self.winding,
            ..Self::default()
        }
    }
}

// Path edits borrow this storage exclusively. Bulk builders such as the
// SVG reader can issue a whole sequence of commands under a single borrow.
impl Storage {
    fn current(&self) -> Point {
        self.elements.last().map_or(Point::default(), |e| e.point)
    }

    fn move_to(&mut self, point: Point) {
        if self.elements.last().is_some_and(|e| e.kind == MOVE) {
            self.elements.pop();
        }
        self.origin = self.elements.len();
        self.closed = false;
        self.elements.push(Element { point, kind: MOVE });
    }

    fn start_edge(&mut self) -> Point {
        let start = self.current();
        if self.elements.is_empty() || self.closed {
            // Drawing after a close starts a new contour even if the
            // preceding one consisted of a single move.
            self.origin = self.elements.len();
            self.closed = false;
            self.elements.push(Element {
                point: start,
                kind: MOVE,
            });
        }
        start
    }

    fn line_to(&mut self, point: Point) {
        if !self.start_edge().near(point) {
            self.elements.push(Element { point, kind: LINE });
        }
    }

    fn quad_to(&mut self, control: Point, end: Point) {
        let start = self.current();
        // Elevate a quadratic without flattening or changing its parameter.
        let elevate = |p: Point| pt((p.x + 2. * control.x) / 3., (p.y + 2. * control.y) / 3.);
        self.cubic_to(elevate(start), elevate(end), end);
    }

    fn cubic_to(&mut self, first: Point, second: Point, end: Point) {
        let start = self.start_edge();
        if start.near(first) && first.near(second) && second.near(end) {
            return;
        }
        self.elements.extend([
            Element {
                point: first,
                kind: CURVE,
            },
            Element {
                point: second,
                kind: DATA,
            },
            Element {
                point: end,
                kind: DATA,
            },
        ]);
    }

    fn close(&mut self) {
        if self.elements.len() < 2 || self.closed {
            return;
        }
        let origin = self.elements[self.origin].point;
        let last = self.current();
        if last.near(origin) {
            if let Some(end) = self.elements.last_mut() {
                end.point = origin;
            }
        } else {
            self.elements.push(Element {
                point: origin,
                kind: LINE,
            });
        }
        self.closed = true;
    }
}

#[derive(Clone, Default, Debug)]
pub(crate) struct Path(Arc<Storage>);

impl Path {
    fn edit(&mut self) -> &mut Storage {
        let data = Arc::make_mut(&mut self.0);
        data.metrics.take();
        data.bounds.take();
        data.encoded.take();
        data
    }

    pub(crate) fn elements(&self) -> &[Element] {
        &self.0.elements
    }

    pub(crate) fn is_empty(&self) -> bool {
        self.elements().len() < 2
    }

    pub(crate) fn current(&self) -> Point {
        self.0.current()
    }

    pub(crate) fn contours(&self) -> impl Iterator<Item = &[Element]> {
        self.elements().chunk_by(|_, b| b.kind != MOVE)
    }

    pub(crate) fn with_rule(winding: bool) -> Self {
        Self(Arc::new(Storage {
            winding,
            ..Storage::default()
        }))
    }

    pub(crate) fn clear(&mut self) {
        if !self.elements().is_empty() {
            let data = self.edit();
            data.elements.truncate(1);
            data.elements[0].point = Point::default();
            data.origin = 0;
            data.closed = false;
        }
    }

    pub(crate) fn move_to(&mut self, point: Point) {
        self.edit().move_to(point);
    }
    pub(crate) fn line_to(&mut self, point: Point) {
        self.edit().line_to(point);
    }
    pub(crate) fn quad_to(&mut self, control: Point, end: Point) {
        self.edit().quad_to(control, end);
    }
    pub(crate) fn cubic_to(&mut self, a: Point, b: Point, end: Point) {
        self.edit().cubic_to(a, b, end);
    }
    pub(crate) fn close(&mut self) {
        self.edit().close();
    }

    pub(crate) fn append(&mut self, other: &Self) {
        if other.is_empty() {
            return;
        }
        let data = self.edit();
        if data.elements.last().is_some_and(|e| e.kind == MOVE) {
            data.elements.pop();
        }
        data.origin = data.elements.len() + other.0.origin;
        data.elements.extend_from_slice(other.elements());
        data.closed = other.0.closed;
    }

    pub(crate) fn polyline(&mut self, points: &[Point], close: bool) {
        self.extend_polyline(points.iter().copied(), close);
    }

    // Batch input and interpolated morph contours detach the shared
    // backing storage just once, regardless of the sample count.
    pub(crate) fn extend_polyline(
        &mut self,
        mut points: impl ExactSizeIterator<Item = Point>,
        close: bool,
    ) {
        let Some(start) = points.next() else {
            return;
        };
        self.move_to(start);
        let data = self.edit();
        data.elements.reserve(points.len() + usize::from(close));
        let mut previous = start;
        for point in points {
            if !previous.near(point) {
                data.elements.push(Element { point, kind: LINE });
                previous = point;
            }
        }
        if close {
            self.close();
        }
    }

    // Used by scene decoding. Retain explicit
    // zero-length edges (e.g. a rectangle with one zero dimension).
    pub(crate) fn from_elements(elements: Vec<Element>, winding: bool) -> Option<Self> {
        if elements.first().is_some_and(|e| e.kind != MOVE) {
            return None;
        }
        let mut origin = 0;
        let mut pending = 0;
        for (i, e) in elements.iter().enumerate() {
            if !e.point.finite() {
                return None;
            }
            match (pending, e.kind) {
                (0, MOVE) => origin = i,
                (0, LINE) => (),
                (0, CURVE) => pending = 2,
                (1 | 2, DATA) => pending -= 1,
                _ => return None,
            }
        }
        (pending == 0).then(|| {
            Self(Arc::new(Storage {
                elements,
                origin,
                winding,
                ..Storage::default()
            }))
        })
    }

    pub(crate) fn encode(&self) -> &Value {
        self.0.encoded.get_or_init(|| {
            let items = self
                .elements()
                .iter()
                .map(|e| {
                    Value::Array(
                        [
                            Value::Number(f64::from(e.kind)),
                            Value::Number(e.point.x),
                            Value::Number(e.point.y),
                        ]
                        .into(),
                    )
                })
                .collect();
            Value::Object(Arc::new(Properties::from([
                ("elements".into(), Value::Array(items)),
                ("fillRule".into(), Value::Number(f64::from(self.0.winding))),
            ])))
        })
    }

    pub(crate) fn decode(value: &Value) -> Option<Self> {
        let fields = value.object()?;
        let winding = fields.get("fillRule").and_then(Value::number) == Some(1.);
        let items = fields.get("elements")?.array()?;
        let mut elements = Vec::with_capacity(items.len());
        for item in items {
            let [kind, x, y] = item.array()? else {
                return None;
            };
            let kind = kind.number()?;
            if kind.fract() != 0. {
                return None;
            }
            elements.push(Element {
                kind: kind as i32,
                point: pt(x.number()?, y.number()?),
            });
        }
        Self::from_elements(elements, winding)
    }
}
