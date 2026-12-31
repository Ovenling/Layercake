//! Frame transactions. A branch is either a raw snapshot record or an entire
//! journaled Lua subtree. Sparse edits remain separate from committed records
//! until render, marker and timeline callbacks and all acknowledgements succeed.
mod collect;
mod diff;
use super::{
    Change, Context,
    stack::{Result, Stack},
    values,
};
use crate::scene::{
    schema::obsolete,
    value::{Key, Properties, Value},
};
use std::{collections::HashMap, sync::Arc, time::Instant};

#[derive(Default)]
pub(super) struct Metrics {
    pub nodes: usize,
    pub properties: usize,
    pub reused: usize,
    pub compared: usize,
    pub descriptors: usize,
    pub collect_ms: f64,
    pub ack_ms: f64,
    pub reset: bool,
    pub local_blur: bool,
    pub scoped: bool,
}
const STYLES: &str =
    "Style scopes, classes and styles are no longer supported; define node properties inline.";

struct Record {
    parent: i32,
    name: Key,
    props: Properties,
    // Shader compilation can replace several properties for a single input.
    // Only shader nodes need to keep their uncompiled values separately.
    authored: Option<Properties>,
}
fn shader(ctx: &Context, props: Properties) -> Result<(Properties, Properties)> {
    let output = ctx.shaders.borrow_mut().normalize(&props)?;
    Ok((props, output))
}
impl Record {
    fn new(ctx: &Context, parent: i32, name: Key, props: Properties) -> Result<Self> {
        if name.is_empty() {
            return Err("Lua scene node requires a type".into());
        }
        if name.as_ref() == "StyleScope" || props.keys().any(|k| obsolete(k)) {
            return Err(STYLES.into());
        }
        let (authored, props) = if name.as_ref() == "Shader" {
            let (raw, normalized) = shader(ctx, props)?;
            (Some(raw), normalized)
        } else {
            (None, props)
        };
        Ok(Self {
            parent,
            name,
            props,
            authored,
        })
    }
}

#[derive(Default)]
struct Branch {
    start: i32,
    identity: i64,
    revision: i64,
    topology: i64,
    records: Vec<Record>,
    identities: HashMap<i64, usize>,
}

enum Edit {
    Fields(Vec<(Key, Option<Value>)>),
    Shader {
        authored: Properties,
        props: Properties,
    },
}
struct Update {
    index: usize,
    edit: Edit,
}

enum Chunk {
    Fresh(Branch),
    Retained { revision: i64, updates: Vec<Update> },
}

#[derive(Default)]
pub(super) struct Delta {
    branches: Vec<Branch>,
    scoped: bool,
}
#[derive(Default)]
pub(super) struct Pending {
    chunks: Vec<Chunk>,
    // A private array on this frame's Lua stack roots the acknowledged nodes.
    // No references survive stack cleanup, including on a failed callback.
    refs: i32,
    acknowledgements: Vec<i64>,
    pub metrics: Metrics,
}

fn apply_fields(props: &mut Properties, fields: impl IntoIterator<Item = (Key, Option<Value>)>) {
    for (key, value) in fields {
        if let Some(value) = value {
            props.insert(key, value);
        } else {
            props.remove(&key);
        }
    }
}

impl Pending {
    fn acknowledge(&self, l: &Stack<'_>) -> Result<()> {
        for (i, &revision) in self.acknowledgements.iter().enumerate() {
            l.at(self.refs, (i + 1) as i64);
            l.get(-1, c"_layercake_ack")?;
            l.push_integer(revision);
            l.call(1, 0)?;
            l.pop(1);
        }
        Ok(())
    }
}

impl Delta {
    pub fn collect(&self, l: &Stack<'_>, ctx: &Context, first: bool) -> Result<Pending> {
        let start = Instant::now();
        let mut pending = collect::collect(self, l, ctx, first)?;
        pending.emit(self, ctx);
        pending.metrics.collect_ms = start.elapsed().as_secs_f64() * 1000.;
        Ok(pending)
    }

    pub fn commit(&mut self, l: &Stack<'_>, mut pending: Pending) -> Result<Metrics> {
        let start = Instant::now();
        if let Err(e) = pending.acknowledge(l) {
            // A preceding acknowledgement may have emptied part of the Lua
            // journal. Recompile every branch from authoritative Lua values.
            self.branches.clear();
            return Err(e);
        }
        self.branches.truncate(pending.chunks.len());
        for (i, chunk) in pending.chunks.into_iter().enumerate() {
            match chunk {
                Chunk::Fresh(branch) => {
                    if let Some(old) = self.branches.get_mut(i) {
                        *old = branch;
                    } else {
                        self.branches.push(branch);
                    }
                }
                Chunk::Retained { revision, updates } => {
                    let branch = &mut self.branches[i];
                    for Update { index, edit } in updates {
                        let node = &mut branch.records[index];
                        match edit {
                            Edit::Fields(fields) => apply_fields(&mut node.props, fields),
                            Edit::Shader { authored, props } => {
                                node.authored = Some(authored);
                                node.props = props;
                            }
                        }
                    }
                    branch.revision = revision;
                }
            }
        }
        self.scoped = pending.metrics.scoped;
        pending.metrics.ack_ms = start.elapsed().as_secs_f64() * 1000.;
        Ok(pending.metrics)
    }
}
