use crate::paint::color;
use crate::scene::value::{Properties, Value};

#[derive(Clone, Copy, Debug, PartialEq, Default)]
pub(crate) struct Rgba {
    pub r: f32,
    pub g: f32,
    pub b: f32,
    pub a: f32,
}

impl Rgba {
    pub fn parse(value: &str) -> Option<Self> {
        let [r, g, b, a] = color::floats(color::parse(value)?);
        Some(Self { r, g, b, a })
    }

    pub const fn rgb(r: u8, g: u8, b: u8) -> Self {
        Self {
            r: r as f32 / 255.,
            g: g as f32 / 255.,
            b: b as f32 / 255.,
            a: 1.,
        }
    }
}

#[derive(Clone, Copy)]
pub(super) struct Options<'a>(pub &'a Properties);

impl<'a> Options<'a> {
    pub fn get(self, key: &str) -> Option<&'a Value> {
        self.0.get(key)
    }
    pub fn text(self, key: &str, default: &'a str) -> &'a str {
        self.get(key).and_then(Value::text).unwrap_or(default)
    }
    pub fn boolean(self, key: &str) -> Option<bool> {
        match self.get(key) {
            None => Some(false),
            Some(Value::Bool(b)) => Some(*b),
            _ => None,
        }
    }
    pub fn bounded(self, key: &str, default: f64, lo: f64, hi: f64) -> Option<f64> {
        let n = match self.get(key) {
            None => default,
            Some(v) => v.number()?,
        };
        (lo..=hi).contains(&n).then_some(n)
    }
    pub fn scalar(self, key: &str, default: f64, lo: f64, hi: f64) -> Option<f32> {
        Some(self.bounded(key, default, lo, hi)? as f32)
    }
    pub fn integer(self, key: &str, default: i32, lo: i32, hi: i32) -> Option<i32> {
        let n = self.bounded(key, default as f64, lo as f64, hi as f64)?;
        (n.fract() == 0.).then_some(n as i32)
    }
    pub fn angle(self) -> Option<f32> {
        let angle = self.bounded("angle", 0., f64::MIN, f64::MAX)?;
        // IEEE remainder, including the ties at +/-180 degrees.
        let turns = angle % 720.;
        Some((turns - 360. * (turns / 360.).round_ties_even()) as f32)
    }
    pub fn direction(self, default: &'a str) -> Option<i32> {
        match self.text("direction", default) {
            "right" => Some(0),
            "left" => Some(1),
            "up" => Some(2),
            "down" => Some(3),
            _ => None,
        }
    }
    pub fn number(self, key: &str, default: f64) -> f64 {
        self.get(key)
            .and_then(Value::number)
            .filter(|n| n.is_finite())
            .unwrap_or(default)
    }
    pub fn unit(self, key: &str, default: f64) -> f64 {
        self.number(key, default).clamp(0., 1.)
    }
    pub fn int(self, key: &str, default: i32) -> i32 {
        self.integer(key, default, i32::MIN, i32::MAX)
            .unwrap_or(default)
    }
    pub fn flag(self, key: &str) -> bool {
        matches!(self.get(key), Some(Value::Bool(true)))
    }
    pub fn named(self, key: &str, default: &str) -> Rgba {
        self.get(key)
            .and_then(Value::text)
            .and_then(Rgba::parse)
            .or_else(|| Rgba::parse(default))
            .unwrap_or_default()
    }
    pub fn array(self, key: &str) -> &'a [Value] {
        self.get(key).and_then(Value::array).unwrap_or_default()
    }
}
