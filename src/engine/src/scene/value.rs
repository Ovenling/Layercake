//! Shared scene values. Containers remain immutable across frame snapshots.
use std::{collections::BTreeMap, sync::Arc};

pub(crate) type Key = Arc<str>;
pub(crate) type Properties = BTreeMap<Key, Value>;

#[derive(Clone, Debug, Default, PartialEq)]
pub(crate) enum Value {
    #[default]
    Null,
    Bool(bool),
    Number(f64),
    String(Key),
    Array(Arc<[Value]>),
    Object(Arc<Properties>),
}
impl Value {
    pub fn string(&self) -> &str {
        self.text().unwrap_or_default()
    }
    pub fn text(&self) -> Option<&str> {
        if let Self::String(s) = self {
            Some(s)
        } else {
            None
        }
    }
    pub fn number(&self) -> Option<f64> {
        if let Self::Number(n) = self {
            Some(*n)
        } else {
            None
        }
    }
    pub fn object(&self) -> Option<&Properties> {
        if let Self::Object(props) = self {
            Some(props)
        } else {
            None
        }
    }
    pub fn array(&self) -> Option<&[Value]> {
        if let Self::Array(items) = self {
            Some(items)
        } else {
            None
        }
    }
}

impl Value {
    pub(crate) fn json(&self) -> serde_json::Value {
        use serde_json::Value as J;
        match self {
            Self::Null => J::Null,
            Self::Bool(b) => J::Bool(*b),
            Self::Number(n)
                if n.is_finite() && n.abs() < 9_007_199_254_740_992. && n.fract() == 0. =>
            {
                J::from(*n as i64)
            }
            Self::Number(n) => J::from(*n),
            Self::String(s) => J::from(s.as_ref()),
            Self::Array(a) => J::Array(a.iter().map(Self::json).collect()),
            Self::Object(o) => {
                J::Object(o.iter().map(|(k, v)| (k.to_string(), v.json())).collect())
            }
        }
    }
    pub(crate) fn from_json(v: &serde_json::Value) -> Self {
        use serde_json::Value as J;
        match v {
            J::Null => Self::Null,
            J::Bool(b) => Self::Bool(*b),
            J::Number(n) => Self::Number(n.as_f64().unwrap_or_default()),
            J::String(s) => Self::String(s.as_str().into()),
            J::Array(a) => Self::Array(a.iter().map(Self::from_json).collect()),
            J::Object(o) => Self::Object(Arc::new(
                o.iter()
                    .map(|(k, v)| (k.as_str().into(), Self::from_json(v)))
                    .collect(),
            )),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn nested_values_round_trip_through_the_scene_protocol() {
        let object = Value::Object(Arc::new(Properties::from([
            ("💫".into(), Value::String("a\0b".into())),
            (
                "items".into(),
                Value::Array([Value::Bool(true), Value::Null, Value::Number(-9.25)].into()),
            ),
        ])));
        assert_eq!(Value::from_json(&object.json()), object);
    }
}
