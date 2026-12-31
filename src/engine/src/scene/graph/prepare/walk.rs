use super::*;
use Primitive::{
    Audio, Boolean, Clip as ClipNode, Ellipse, Group, Image, Mask as MaskNode, Path, Polygon,
    Rectangle, Scene, Scene3D, Shader, Star, Text,
};

#[derive(Clone)]
struct Context {
    matrix: Affine2,
    opacity: f64,
    z: f64,
    blend: Key,
    ancestors: u64,
    masks: Arc<[Clip]>,
    effects: Arc<[Json]>,
}
impl Default for Context {
    fn default() -> Self {
        Self {
            matrix: Affine2::IDENTITY,
            opacity: 1.,
            z: 0.,
            blend: "normal".into(),
            ancestors: 0,
            masks: Arc::default(),
            effects: Arc::default(),
        }
    }
}
const RECTANGLE: u8 = 1;
const TEXT: u8 = 2;

struct Cursor {
    width: i32,
    height: i32,
    loaded: u8,
}
struct Leave {
    index: usize,
    key: AssemblyKey,
    start: usize,
    first_record: usize,
    outer: Option<(Cursor, Box<Layer>)>,
}
enum Visit {
    Enter(Id, Context),
    Leave(Leave),
}

fn visual(kind: Option<Primitive>) -> bool {
    !matches!(
        kind,
        None | Some(Group | ClipNode | MaskNode | Scene | Audio)
    )
}

fn inherited(
    parent: &Context,
    p: Props<'_>,
    transform: Transform,
    kind: Option<Primitive>,
    metrics: &mut Metrics,
) -> Context {
    let matrix = parent.matrix * transform.matrix();
    let opacity = (parent.opacity * transform.opacity).clamp(0., 1.);
    let z = parent.z + transform.z_index;
    let blend = match p.string("blendMode", "blend-mode", &parent.blend) {
        "" => "normal".into(),
        name if name == parent.blend.as_ref() => parent.blend.clone(),
        name => name.into(),
    };
    let mut masks = parent.masks.clone();
    let clips = p.clips();
    if !clips.is_empty() || matches!(kind, Some(ClipNode | MaskNode)) {
        let mut list = masks.to_vec();
        for item in clips {
            let Rect {
                x,
                y,
                width,
                height,
            } = item.rect;
            let mask = Mask {
                shape: Value::String("Rectangle".into()),
                mode: Value::String("intersect".into()),
                data: Value::Null,
                width,
                height,
                radius: 0.,
                opacity: 1.,
                feather: item.feather,
                expansion: 0.,
            };
            list.push(Clip {
                mask,
                matrix: matrix * Affine2::from_translation(Vec2::new(x as f32, y as f32)),
            });
        }
        if matches!(kind, Some(ClipNode | MaskNode)) {
            list.push(Clip {
                mask: Mask::new(p, kind == Some(ClipNode)),
                matrix,
            });
        }
        masks = list.into();
    }
    metrics.transforms += usize::from(kind.is_some());
    let mut effects = parent.effects.clone();
    let mut own = p.effects().peekable();
    if own.peek().is_some() {
        let mut all = if kind == Some(Group) {
            vec![]
        } else {
            effects.to_vec()
        };
        all.extend(own.map(|p| paint::normalize_effect(p).json()));
        effects = all.into()
    }
    Context {
        matrix,
        opacity,
        z,
        blend,
        ancestors: parent.ancestors,
        masks,
        effects,
    }
}

fn operands(graph: &Graph, node: &Node) -> Result<Vec<Operand>> {
    let mut children = Vec::new();
    for &id in &node.children {
        let n = graph.node(id)?;
        if matches!(
            n.primitive,
            Some(Rectangle | Ellipse | Path | Polygon | Star)
        ) {
            let p = Props(&n.props);
            children.push(Operand {
                name: n.name.clone(),
                transform: Transform::new(p),
                shape: Shape::new(p, n.primitive == Some(Polygon)),
            })
        }
    }
    Ok(children)
}

pub(super) fn assemble(
    graph: &Graph,
    cache: &mut Cache,
    width: i32,
    height: i32,
    uniforms: &schema::Uniforms,
    metrics: &mut Metrics,
) -> Result<Layers> {
    let retain = std::env::var_os("LAYERCAKE_DISABLE_INCREMENTAL_SCENE").is_none();
    let cache_paint =
        retain && std::env::var_os("LAYERCAKE_DISABLE_SCENE_PREPARATION_CACHE").is_none();
    let mut cursor = Cursor {
        width,
        height,
        loaded: 0,
    };
    let mut events = vec![Visit::Enter(0, Context::default())];
    let mut layers = Layers::new();
    let mut records = 0;
    while let Some(event) = events.pop() {
        let (id, parent) = match event {
            Visit::Enter(id, parent) => (id, parent),
            Visit::Leave(exit) => {
                if let Some((outer, mut layer)) = exit.outer {
                    layer.children = layers.split_off(exit.start);
                    layers.push(Arc::new(*layer));
                    cursor = outer;
                }
                let entry = &mut cache.entries[exit.index];
                // Do not keep O(depth * number of draws) references for
                // deeply nested groups. Large assemblies retain their leaves.
                let list = &layers[exit.start..];
                entry.assembly = (retain && list.len() <= 1024).then(|| Assembly {
                    key: exit.key,
                    loaded_after: cursor.loaded,
                    records: records - exit.first_record,
                    list: list.into(),
                });
                continue;
            }
        };
        let handle = graph.by_id[&id];
        let index = handle.index();
        let slot = &graph.slots[index];
        let node = slot.data.as_deref().unwrap();
        let kind = node.primitive;
        let stamp = slot.revisions;
        let entry = &mut cache.entries[index];
        if entry.handle != Some(handle) {
            *entry = Entry {
                handle: Some(handle),
                ..Default::default()
            }
        }
        let key = AssemblyKey {
            subtree: slot.subtree,
            ancestors: parent.ancestors,
            loaded: cursor.loaded,
            width: cursor.width,
            height: cursor.height,
        };
        if retain
            && let Some(hit) = &entry.assembly
            && key == hit.key
        {
            // First-of-kind layout bounds are consumed in authored order.
            // A cache hit must advance the same cursor as walking the subtree.
            cursor.loaded = hit.loaded_after;
            layers.extend_from_slice(&hit.list);
            metrics.shared += hit.records;
            metrics.reused += 1;
            records += hit.records;
            continue;
        }
        let p = Props(&node.props);
        let local = if kind.is_some() {
            Transform::new(p)
        } else {
            Transform::identity()
        };
        let mut context = inherited(&parent, p, local, kind, metrics);
        metrics.visited += 1;
        if kind == Some(Image) && context.opacity <= 0. && p.string("src", "src", "").is_empty() {
            entry.assembly = None;
            continue;
        }
        let first = match kind {
            Some(Rectangle) => RECTANGLE,
            Some(Text) => TEXT,
            _ => 0,
        } & !cursor.loaded;
        cursor.loaded |= first;
        let effective = match first {
            RECTANGLE => Some(cache.bounds.rectangle),
            TEXT => Some(cache.bounds.text),
            _ => None,
        };
        let composite = kind == Some(Group) && p.effects().next().is_some();
        let isolated = composite || kind == Some(Shader);
        let mut exit = Leave {
            index,
            key,
            start: layers.len(),
            first_record: records,
            outer: None,
        };
        if composite || visual(kind) {
            let previous = entry.draw.as_ref();
            let same_layout =
                previous.is_some_and(|d| d.revisions.layout == stamp.layout && d.size == effective);
            let same_paint = previous.is_some_and(|d| d.revisions.paint == stamp.paint);
            let same_context = previous.is_some_and(|d| d.revisions.context == stamp.context);
            let size = if composite {
                Some(p.rect(cursor.width as f64, cursor.height as f64))
            } else if kind == Some(Scene3D) {
                Some(p.rect(1920., 1080.))
            } else {
                effective
            };
            // Transform, opacity, masks and effects live on the assembled
            // Layer. A change inherited from a parent needs a fresh Layer,
            // but can keep the child's paint and its local raster intact.
            let paint = if cache_paint
                && let Some(old) = previous
                && same_layout
                && same_paint
                && old.revisions.structure == stamp.structure
                && !composite
                && kind != Some(Scene3D)
            {
                old.paint.clone()
            } else {
                let mut paint = Paint::new(p, node, p.dashes());
                if let Some(r) = size {
                    paint.shape.width = r.width;
                    paint.shape.height = r.height
                }
                if paint.text.text() == Some("") && !node.text.is_empty() {
                    paint.text = Value::String(node.text.clone())
                }
                Arc::new(paint)
            };
            let matrix = if let Some(r) = effective {
                parent.matrix
                    * Transform {
                        x: r.x,
                        y: r.y,
                        ..local
                    }
                    .matrix()
            } else {
                context.matrix
            };
            let operands = if kind == Some(Boolean) {
                operands(graph, node)?
            } else {
                vec![]
            };
            metrics.transforms += operands.len();
            let mut layer = Layer {
                identity: (graph.epoch, handle.0),
                kind: if composite {
                    "Composite".into()
                } else {
                    node.name.clone()
                },
                paint: paint.clone(),
                matrix,
                opacity: context.opacity,
                z: context.z,
                blend: context.blend.clone(),
                masks: context.masks.clone(),
                effects: context.effects.clone(),
                operands,
                children: vec![],
                uniforms: if kind == Some(Shader) {
                    uniforms.resolve(&node.props).json()
                } else {
                    Json::Null
                },
                scene3d: if kind == Some(Scene3D) {
                    snapshot::snapshot(graph, node)?.json()
                } else {
                    Json::Null
                },
            };
            if kind == Some(Text) && !same_layout {
                metrics.layouts += 1
            }
            if !same_paint {
                metrics.paints += 1
            }
            if !same_context {
                metrics.contexts += 1
            }
            metrics.built += 1;
            records += 1;
            entry.draw = Some(Draw {
                revisions: stamp,
                paint,
                size: effective,
            });
            if isolated {
                let sub = Cursor {
                    width: (layer.shape.width.round() as i32).max(1),
                    height: (layer.shape.height.round() as i32).max(1),
                    loaded: RECTANGLE | TEXT,
                };
                layer.children = Vec::with_capacity(node.children.len());
                exit.outer = Some((std::mem::replace(&mut cursor, sub), Box::new(layer)));
            } else {
                layers.push(Arc::new(layer))
            }
        }
        events.push(Visit::Leave(exit));
        if matches!(kind, Some(Boolean | Scene3D)) {
            continue;
        }
        if isolated {
            context = Context::default()
        } else {
            if !matches!(kind, Some(Group | ClipNode | MaskNode)) {
                context.effects = parent.effects;
                context.blend = parent.blend;
            }
            context.ancestors = context.ancestors.max(stamp.context);
        }
        for &child in node.children.iter().rev() {
            events.push(Visit::Enter(child, context.clone()))
        }
    }
    Ok(layers)
}
