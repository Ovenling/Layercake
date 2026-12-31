//! Build the inspector projection only when a client requests it.
use super::*;
use serde_json::{Value as Json, json};
use std::{collections::BTreeMap, path::Path};

fn value_text(v: &Value) -> String {
    match v {
        Value::String(s) => s.to_string(),
        Value::Number(n) if *n != 0. => {
            let exponent = n.abs().log10().floor() as i32;
            if !(-4..10).contains(&exponent) {
                let s = format!("{n:.9e}");
                let (m, e) = s.split_once('e').unwrap();
                let digits = m.trim_end_matches('0').trim_end_matches('.');
                format!("{digits}e{:+03}", e.parse::<i32>().unwrap_or_default())
            } else if exponent == 9 {
                format!("{n:.0}")
            } else {
                format!("{n:.prec$}", prec = (9 - exponent) as usize)
                    .trim_end_matches('0')
                    .trim_end_matches('.')
                    .to_owned()
            }
        }
        _ => v.json().to_string(),
    }
}
fn label(n: &Node) -> String {
    let text = |key: &str| n.props.get(key).and_then(Value::text).unwrap_or("");
    let suffix = ["layer-id", "layerId", "data-layercake-component", "name"]
        .into_iter()
        .map(text)
        .find(|s| !s.is_empty())
        .map(str::to_owned)
        .unwrap_or_else(|| {
            text("text")
                .split_whitespace()
                .collect::<Vec<_>>()
                .join(" ")
                .chars()
                .take(24)
                .collect()
        });
    if suffix.is_empty() {
        n.name.to_string()
    } else {
        format!("{}  ·  {suffix}", n.name)
    }
}
struct Inspector<'a> {
    source: &'a Path,
    root: &'a Path,
    selected: &'a str,
    schema: &'a Uniforms,
    resources: BTreeMap<(String, String), Json>,
    properties: Vec<Json>,
}
impl Inspector<'_> {
    fn visit(&mut self, graph: &Graph, id: Id, path: &str, out: &mut Vec<Json>) -> Result<()> {
        let n = graph.node(id)?;
        let skip = n.name.starts_with('#') || matches!(n.name.as_ref(), "Marker" | "StillRange");
        let mut children = vec![];
        if !skip {
            let title = label(n);
            if self.selected == path {
                let file = if self.source.as_os_str().is_empty() {
                    "<composition>".into()
                } else {
                    self.source.to_string_lossy()
                };
                for (k, v) in &n.props {
                    let mut property = self.schema.describe(n.primitive, k);
                    property["name"] = json!(k.as_ref());
                    property["value"] = json!(value_text(v));
                    property["source"] = json!(format!("{file} · Lua binding/attribute"));
                    self.properties.push(property);
                }
            }
            for (key, alias, kind) in [
                ("src", "src", "asset"),
                ("source", "source", "asset"),
                ("shaderSource", "shader-source", "shader"),
                ("fontFamily", "font-family", "font"),
            ] {
                let Some(raw) = n
                    .props
                    .get(key)
                    .or_else(|| n.props.get(alias))
                    .and_then(Value::text)
                else {
                    continue;
                };
                let raw = raw.trim();
                let raw = if raw.len() >= 2
                    && raw.starts_with(['"', '\''])
                    && raw.as_bytes().first() == raw.as_bytes().last()
                {
                    &raw[1..raw.len() - 1]
                } else {
                    raw
                };
                if raw.is_empty() {
                    continue;
                }
                let kind = if kind == "asset" {
                    match n.name.as_ref() {
                        "Image" => "image",
                        "Video" => "video",
                        "Audio" => "audio",
                        "Shader" => "shader",
                        _ => kind,
                    }
                } else {
                    kind
                };
                let path = if kind != "font"
                    && !self.root.as_os_str().is_empty()
                    && !raw.starts_with(":/")
                    && !Path::new(raw).is_absolute()
                    && url::Url::parse(raw).is_err()
                {
                    self.root.join(raw).to_string_lossy().into_owned()
                } else {
                    raw.to_owned()
                };
                let key = (kind.to_owned(), path.clone());
                let info=self.resources.entry(key).or_insert_with(||{
                    let mut size=-1;
                    let file=Path::new(&path);
                    let status=if kind=="font"&&!file.exists(){"System font"}
                        else if path.starts_with("data:")||path.starts_with("layercake://")||path.starts_with(":/layercake/"){"Embedded"}
                        else if path.starts_with("https://")||path.starts_with("http://"){"Remote"}
                        else if let Ok(m)=file.metadata()&&m.is_file(){size=m.len() as i64;"Ready"}else{"Missing"};
                    json!({"kind":kind,"path":path,"bytes":size,"status":status,"usedBy":title,"references":0})
                });
                info["references"] = (info["references"].as_u64().unwrap_or(0) + 1).into();
                if let Some(used) = info["usedBy"].as_str()
                    && !used.contains(&title)
                {
                    info["usedBy"] = format!("{used}, {title}").into()
                }
            }
        }
        for (i, &child) in n.children.iter().enumerate() {
            self.visit(
                graph,
                child,
                &format!("{path}/{i}"),
                if skip { &mut *out } else { &mut children },
            )?
        }
        if !skip {
            out.push(json!({"id":path,"label":label(n),"type":n.name.as_ref(),"children":children}))
        }
        Ok(())
    }
}
impl Graph {
    pub(in crate::scene) fn inspect(
        &self,
        schema: &Uniforms,
        source: &Path,
        root: &Path,
        selected: &str,
        reply: &mut Json,
    ) -> Result<()> {
        let mut inspector = Inspector {
            source,
            root,
            selected,
            schema,
            resources: Default::default(),
            properties: vec![],
        };
        let mut layers = vec![];
        inspector.visit(self, 0, "root", &mut layers)?;
        if layers.is_empty() {
            return Err("Preview retained scene tree has no inspectable layers.".into());
        }
        reply["layers"] = layers.into();
        if !selected.is_empty() {
            reply["selected"] = selected.into();
            reply["properties"] = inspector.properties.into();
        }
        reply["resources"] = Json::Array(inspector.resources.into_values().collect());
        Ok(())
    }
}
