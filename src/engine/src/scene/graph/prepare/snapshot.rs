use super::*;
pub(super) fn snapshot(graph: &Graph, node: &Node) -> Result<Value> {
    let children = node
        .children
        .iter()
        .map(|&id| snapshot(graph, graph.node(id)?))
        .collect::<Result<Vec<_>>>()?;
    Ok(Value::Object(
        Properties::from([
            ("type".into(), Value::String(node.name.clone())),
            ("props".into(), Value::Object(Arc::new(node.props.clone()))),
            ("children".into(), Value::Array(children.into())),
        ])
        .into(),
    ))
}
