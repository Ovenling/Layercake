//! Resolve a shutter sample from the frozen center frame and sampled draws.
//! Keep entire shader/3D layers together. The backend owns the draw payloads.
use super::Layers;

pub(crate) fn resolve(center: &Layers, sample: &Layers, global: bool) -> Layers {
    let mut selected = Layers::with_capacity(center.len().max(sample.len()));
    for (sampled, layers) in [(false, center), (true, sample)] {
        for layer in layers {
            let enabled = match layer.temporal_policy {
                p if p < 0 => global,
                p => p == 1,
            };
            if enabled == sampled {
                selected.push(layer.clone());
            }
        }
    }
    selected.sort_by_key(|layer| layer.temporal_order);
    selected
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::scene::{graph::Graph, schema::Uniforms};
    use serde_json::json;
    use std::sync::Arc;

    fn layers(sources: &[(i32, i32)]) -> Layers {
        let mut graph = Graph::new();
        let schema = Uniforms::default();
        let children = sources
            .iter()
            .map(|&(policy, order)| {
                json!({"type":"Rectangle", "props":{
                    "width":1, "height":1, "__temporal-policy":policy, "__temporal-order":order
                }})
            })
            .collect::<Vec<_>>();
        graph
            .tree(&json!({"type":"Scene","children":children}), &schema)
            .unwrap();
        graph.prepare(32, 32, &schema).unwrap().0
    }

    #[test]
    fn mixed_sharp_and_blurred_layers_follow_authored_order() {
        let center = layers(&[(0, 1), (1, 2), (-1, 4)]);
        let sample = layers(&[(1, 0), (0, 1), (1, 2), (-1, 4)]);
        for global in [false, true] {
            let selected = resolve(&center, &sample, global);
            assert_eq!(selected.len(), 4);
            let last = if global { &sample[3] } else { &center[2] };
            let expected = [&sample[0], &center[0], &sample[2], last];
            for (layer, source) in selected.iter().zip(expected) {
                assert!(Arc::ptr_eq(layer, source));
            }
        }
    }
}
