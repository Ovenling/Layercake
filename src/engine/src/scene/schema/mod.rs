//! Schema, property validation and invalidation rules shared by both clients.
mod builtins;
use super::value::{Properties, Value};
use crate::paint::color;
pub(super) use builtins::Primitive;
use std::collections::{BTreeMap, BTreeSet};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Kind {
    Number,
    Color,
    String,
}
#[derive(Clone, Copy, PartialEq)]
enum Impact {
    None,
    Layout,
    Paint,
}
struct Spec {
    id: u16,
    name: &'static str,
    key: &'static str,
    kind: Kind,
    impact: Impact,
}

impl Primitive {
    fn properties(self) -> impl Iterator<Item = &'static Spec> {
        self.groups().iter().flat_map(|group| group.iter())
    }
    fn lookup(self, key: &str) -> Option<&'static Spec> {
        self.properties().find(|s| s.name == key || s.key == key)
    }
}

pub(super) const LAYOUT: u32 = 1;
pub(super) const PAINT: u32 = 2;
pub(super) const CONTEXT: u32 = 4;
pub(super) const STRUCTURE: u32 = 8;
pub(super) const ALL: u32 = LAYOUT | PAINT | CONTEXT | STRUCTURE;

pub(super) fn classify(primitive: Option<Primitive>, key: &str) -> u32 {
    let Some(primitive) = primitive else {
        return ALL;
    };
    if primitive == Primitive::Shader && key == "uniforms" {
        return PAINT;
    }
    match primitive.lookup(key).map_or(key, |s| s.key) {
        "color" | "fill" | "stroke" | "background-color" | "caption-word-spans" => PAINT,
        "z-index" => CONTEXT | STRUCTURE,
        "blend-mode" | "track-matte" | "matte-mode" | "matte-visible" | "id" | "name" => {
            STRUCTURE | PAINT | CONTEXT
        }
        "opacity" | "x" | "y" | "rotation" | "scale" | "scale-x" | "scale-y" | "skew-x"
        | "skew-y" | "anchor-x" | "anchor-y" => CONTEXT,
        "text" | "letter-spacing" | "line-height" | "wrap" | "max-lines" | "text-align"
        | "vertical-align" => LAYOUT,
        name if name.starts_with("font-") => LAYOUT,
        "width" | "height" => LAYOUT | CONTEXT,
        _ => ALL,
    }
}

pub(crate) fn obsolete(key: &str) -> bool {
    matches!(key, "class" | "style" | "style-bindings")
}

#[derive(Debug)]
struct Uniform {
    name: String,
    key: String,
    glsl: String,
    kind: Kind,
    label: String,
    group: String,
    control: String,
    limits: [Option<f64>; 3],
    default: Option<Value>,
}
fn identifier(name: &str, hyphens: bool) -> bool {
    let mut chars = name.bytes();
    chars
        .next()
        .is_some_and(|c| c.is_ascii_alphabetic() || c == b'_')
        && chars.all(|c| c.is_ascii_alphanumeric() || c == b'_' || (hyphens && c == b'-'))
}

impl Uniform {
    fn parse(data: &Properties) -> Result<Self, String> {
        let read = |key: &str| data.get(key).and_then(Value::text);
        let name = read("name").unwrap_or_default();
        let key = read("propertyKey").unwrap_or_default();
        let glsl = read("glslType").unwrap_or_default();
        let (kind, control) = match read("type").unwrap_or_default() {
            "number" => (Kind::Number, "number"),
            "color" => (Kind::Color, "color"),
            "vector" => (Kind::String, "text"),
            other => {
                return Err(format!(
                    "Shader uniform {name} has unsupported type {other}."
                ));
            }
        };
        if !identifier(name, false) || !identifier(key, true) || glsl.is_empty() {
            return Err(format!("Shader uniform {name}/{key} has invalid metadata."));
        }
        let mut default = data.get("default").cloned();
        if let Some(value) = &default {
            match (kind, value) {
                (Kind::Color, Value::String(s)) => {
                    let rgba = color::parse(s).ok_or_else(|| {
                        format!("Shader uniform {name} has an invalid color default.")
                    })?;
                    default = Some(Value::String(color::hex(rgba).into()));
                }
                (Kind::Number, Value::Number(_)) | (Kind::String, Value::Array(_)) => {}
                _ => {
                    return Err(format!(
                        "Shader uniform {name} has a default of the wrong type."
                    ));
                }
            }
        }
        Ok(Self {
            name: name.into(),
            key: key.into(),
            glsl: glsl.into(),
            kind,
            default,
            label: read("label")
                .filter(|s| !s.is_empty())
                .unwrap_or(name)
                .into(),
            group: read("group").unwrap_or("Shader uniforms").into(),
            control: read("control")
                .filter(|s| !s.is_empty())
                .unwrap_or(control)
                .into(),
            limits: ["min", "max", "step"]
                .map(|key| data.get(key).map(|v| v.number().unwrap_or_default())),
        })
    }
}

#[derive(Default, Debug)]
pub(super) struct Uniforms(Vec<Uniform>);
const MAX_UNIFORMS: usize = 16_384;
impl Uniforms {
    pub(super) fn parse(shaders: &Value) -> Result<Self, String> {
        let mut pending = BTreeMap::<String, Uniform>::new();
        for shader in shaders
            .array()
            .ok_or("Live Lua shader metadata must be an array.")?
        {
            let object = shader
                .object()
                .ok_or("Shader metadata entries must be objects.")?;
            let uniforms = object
                .get("uniforms")
                .and_then(Value::array)
                .ok_or("Shader metadata uniforms must be an array.")?;
            for raw in uniforms {
                let u = Uniform::parse(
                    raw.object()
                        .ok_or("Shader uniform metadata entries must be objects.")?,
                )?;
                if let Some(prev) = pending.get(&u.name) {
                    if prev.key != u.key || prev.glsl != u.glsl || prev.kind != u.kind {
                        return Err(format!(
                            "Shader uniform {} has incompatible definitions across shader sources.",
                            u.name
                        ));
                    }
                    continue;
                }
                if pending.len() == MAX_UNIFORMS {
                    return Err(format!(
                        "A composition can declare at most {MAX_UNIFORMS} distinct shader uniforms."
                    ));
                }
                pending.insert(u.name.clone(), u);
            }
        }
        let mut keys = BTreeSet::new();
        for u in pending.values() {
            if Primitive::Shader
                .properties()
                .any(|p| p.name == u.name || p.key == u.key)
                || !keys.insert(&u.key)
            {
                return Err(format!(
                    "Shader uniform {}/{} conflicts with a built-in Shader property.",
                    u.name, u.key
                ));
            }
        }
        Ok(Self(pending.into_values().collect()))
    }

    // Explicit node properties take priority over a uniform bag. Preserve
    // undeclared entries for generated shaders with runtime-only parameters.
    pub(super) fn resolve(&self, props: &Properties) -> Value {
        let bag = props.get("uniforms").and_then(Value::object);
        let mut values = bag.cloned().unwrap_or_default();
        for uniform in &self.0 {
            let lookup = |o: &Properties| {
                o.get(uniform.name.as_str())
                    .or_else(|| o.get(uniform.key.as_str()))
                    .cloned()
            };
            let value = lookup(props)
                .or_else(|| bag.and_then(lookup))
                .or_else(|| uniform.default.clone());
            if let Some(value) = value
                && value != Value::Null
            {
                values.insert(uniform.name.as_str().into(), value);
            }
        }
        Value::Object(values.into())
    }

    pub(super) fn validate(
        &self,
        primitive: Option<Primitive>,
        key: &str,
        value: &Value,
    ) -> Result<(), String> {
        let Some(primitive) = primitive else {
            return Ok(());
        };
        let (name, kind) = if let Some(p) = primitive.lookup(key) {
            (p.name, p.kind)
        } else if primitive == Primitive::Shader
            && let Some(u) = self.0.iter().find(|p| p.name == key || p.key == key)
        {
            (u.name.as_str(), u.kind)
        } else {
            // Unregistered metadata stays available to effects and the inspector.
            return Ok(());
        };
        let valid = match kind {
            Kind::Number => match value {
                Value::Number(_) | Value::Bool(_) => true,
                Value::String(s) => s.trim().parse::<f64>().is_ok(),
                _ => false,
            },
            Kind::Color => value.text().and_then(color::parse).is_some(),
            Kind::String => true,
        };
        if valid {
            Ok(())
        } else {
            Err(format!("Live Lua property {name} requires {kind:?}."))
        }
    }
}

impl Uniforms {
    pub(super) fn describe(&self, kind: Option<Primitive>, name: &str) -> serde_json::Value {
        use serde_json::json;
        let ty = |v: Kind| match v {
            Kind::Number => "Number",
            Kind::Color => "Color",
            Kind::String => "String",
        };
        if let Some(spec) = kind.and_then(|k| k.lookup(name)) {
            let impact = match spec.impact {
                Impact::None => "none",
                Impact::Layout => "layout",
                Impact::Paint => "paint",
            };
            return json!({"type":ty(spec.kind),"propertyId":spec.id,"impact":impact,"label":"","group":"","control":""});
        }
        if kind == Some(Primitive::Shader)
            && let Some(u) = self.0.iter().find(|v| v.key == name || v.name == name)
        {
            let mut info =
                json!({"type":ty(u.kind),"label":u.label,"group":u.group,"control":u.control});
            for (name, value) in ["min", "max", "step"].into_iter().zip(u.limits) {
                if let Some(v) = value {
                    info[name] = json!(v)
                }
            }
            return info;
        }
        json!({"type":"Metadata","label":"","group":"","control":""})
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::Arc;
    #[test]
    fn schema_has_unique_ids_and_equivalent_aliases() {
        for &(p, name) in Primitive::ALL {
            assert_eq!(Primitive::named(name), Some(p));
            let mut ids = BTreeSet::new();
            for spec in p.properties() {
                assert!(ids.insert(spec.id));
                assert_eq!(p.lookup(spec.key).unwrap().id, spec.id);
                assert_eq!(classify(Some(p), spec.key), classify(Some(p), spec.name));
            }
        }
        assert_eq!(classify(Some(Primitive::Text), "color"), PAINT);
        assert_eq!(classify(Some(Primitive::Shader), "uniforms"), PAINT);
        assert_eq!(classify(Some(Primitive::Text), "unrecognized"), ALL);
    }

    #[test]
    fn shader_uniforms_are_sorted_deduplicated_and_validated() {
        let field = |name: &str, ty: &str| {
            Value::Object(Arc::new(Properties::from([
                ("name".into(), Value::String(name.into())),
                ("type".into(), Value::String(ty.into())),
                ("propertyKey".into(), Value::String(name.into())),
                ("glslType".into(), Value::String("float".into())),
            ])))
        };
        let parse = |fields: Vec<Value>| {
            Uniforms::parse(&Value::Array(
                [Value::Object(Arc::new(Properties::from([(
                    "uniforms".into(),
                    Value::Array(fields.into()),
                )])))]
                .into(),
            ))
        };
        let defs = parse(vec![
            field("z", "number"),
            field("a", "color"),
            field("z", "number"),
        ])
        .unwrap();
        assert_eq!(defs.0.len(), 2);
        assert_eq!(defs.0[0].name, "a");
        let validate =
            |value: &str| defs.validate(Some(Primitive::Shader), "a", &Value::String(value.into()));
        assert!(validate("blue").is_ok());
        assert!(validate("#80ff0088").is_ok());
        assert!(validate("invalid").is_err());
        assert!(parse(vec![field("bad-key", "number")]).is_err());
        assert!(parse(vec![field("x", "number")]).is_err());
        assert!(parse(vec![field("a", "number"), field("a", "color")]).is_err());
    }

    #[test]
    fn shader_color_defaults_use_the_same_argb_format_as_paint() {
        let parse = |value: &str| {
            Uniforms::parse(&Value::from_json(&serde_json::json!([{"uniforms": [{
                "name":"tint", "propertyKey":"tint", "type":"color",
                "glslType":"vec4", "default":value
            }]}])))
        };
        for (value, expected) in [("navy", "#ff000080"), ("#2F1133BB", "#2f1133bb")] {
            let defs = parse(value).unwrap();
            assert_eq!(defs.resolve(&Properties::new()).json()["tint"], expected);
        }
        assert!(parse("not a color").is_err());
    }
}
