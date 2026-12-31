//! Resolve the first rectangle and text in group layout coordinates. Isolated shader and effect inputs have their own paint order.
use super::paint::Props;
use super::{Graph, Handle, Primitive, Rect, Result};
use crate::scene::layout::Group;
#[derive(Clone, Copy, Default)]
pub(super) struct Bounds {
    pub rectangle: Rect,
    pub text: Rect,
    pub first_rectangle: Option<Handle>,
    pub first_text: Option<Handle>,
}

#[derive(Clone, Copy, Default)]
pub(super) struct FirstNodes {
    revision: u64,
    rectangle: Option<Handle>,
    text: Option<Handle>,
    group: Option<Handle>,
}

impl Graph {
    pub(super) fn first_nodes(&self) -> Result<FirstNodes> {
        if let Some(hit) = self.cache.first
            && hit.revision == self.structure
        {
            return Ok(hit);
        }
        let mut first = FirstNodes {
            revision: self.structure,
            ..FirstNodes::default()
        };
        let mut stack = vec![0];
        while let Some(id) = stack.pop() {
            let node = self.node(id)?;
            let handle = self.by_id[&id];
            match node.primitive {
                Some(Primitive::Rectangle) => {
                    first.rectangle.get_or_insert(handle);
                }
                Some(Primitive::Text) => {
                    first.text.get_or_insert(handle);
                }
                Some(Primitive::Group) => {
                    first.group.get_or_insert(handle);
                    if Props(&node.props).effects().next().is_some() {
                        continue;
                    }
                }
                Some(Primitive::Shader) => continue,
                _ => {}
            }
            if first.rectangle.is_some() && first.text.is_some() && first.group.is_some() {
                break;
            }
            stack.extend(node.children.iter().rev().copied());
        }
        Ok(first)
    }

    pub(super) fn scene_header(&self, first: FirstNodes) -> Result<Bounds> {
        let empty = Default::default();
        let props = |handle: Option<Handle>| {
            Props(
                handle
                    .and_then(|h| self.get(h))
                    .and_then(|slot| slot.data.as_ref())
                    .map_or(&empty, |n| &n.props),
            )
        };
        let r = props(first.rectangle);
        let t = props(first.text);
        let g = props(first.group);
        let layout = Group {
            mode: g.string("layout", "layout", ""),
            direction: g.string("flexDirection", "flex-direction", ""),
            justify: g.string("justifyContent", "justify-content", ""),
            align: g.string("alignItems", "align-items", ""),
            bounds: if first.group.is_some() {
                g.rect(1920., 1080.)
            } else {
                Rect::default()
            },
            padding: g.num("padding", "padding", 0.),
            gap: g.num("gap", "gap", 0.),
            columns: (g.num("gridColumns", "gridColumns", 1.).round() as i32).max(1),
        };
        let (rectangle, text) = layout.resolve(r.rect(0., 0.), t.rect(780., 120.))?;
        Ok(Bounds {
            rectangle,
            text,
            first_rectangle: first.rectangle,
            first_text: first.text,
        })
    }
}
