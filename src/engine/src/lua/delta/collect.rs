use super::super::stack::{BOOLEAN, FUNCTION, NIL, STRING, TABLE};
use super::*;
use std::ffi::{CStr, CString};

fn array_size(l: &Stack<'_>, index: i32) -> Result<usize> {
    match l.kind(index) {
        NIL => Ok(0),
        TABLE => Ok(l.length(index)),
        _ => Err("Lua scene array must be a table".into()),
    }
}
fn int_field(l: &Stack<'_>, index: i32, key: &CStr) -> Result<i64> {
    l.get(index, key)?;
    let value = l.integer(-1);
    l.pop(1);
    Ok(value)
}
fn hidden(l: &Stack<'_>, index: i32, depth: usize) -> Result<bool> {
    if depth > 64 || !l.check(24) {
        return Err("Lua scene exceeds 64 levels".into());
    }
    if l.kind(index) != TABLE {
        return Err("Lua scene child must be a node table".into());
    }
    l.get(index, c"_layercake_hidden")?;
    let hidden = l.kind(-1) == BOOLEAN && l.boolean(-1);
    l.pop(1);
    Ok(hidden)
}
fn describe(l: &Stack<'_>, index: i32, since: i64) -> Result<bool> {
    l.get(index, c"_layercake_delta")?;
    if l.kind(-1) != FUNCTION {
        l.pop(1);
        return Ok(false);
    }
    l.push_integer(since);
    l.push_bool(true);
    l.call(2, 1)?;
    Ok(true)
}

struct Collector<'a> {
    previous: &'a Delta,
    l: &'a Stack<'a>,
    ctx: &'a Context,
    next: i32,
    frame: Pending,
}

pub(super) fn collect(
    previous: &Delta,
    l: &Stack<'_>,
    ctx: &Context,
    first: bool,
) -> Result<Pending> {
    let root = l.top();
    l.table();
    let mut collector = Collector {
        previous,
        l,
        ctx,
        next: 1,
        frame: Pending {
            refs: l.top(),
            ..Pending::default()
        },
    };
    collector.frame.metrics.reset = first || previous.branches.is_empty();
    if first || previous.scoped {
        let tree = values::read(l, root, true)?;
        if has_overrides(&tree) {
            collector.frame.metrics.scoped = true;
            collector.temporal(&tree, 0, -1, false, true, &mut 0)?;
        }
    }
    if !collector.frame.metrics.scoped {
        collector.walk(root, 0, 0)?;
    }
    collector.frame.metrics.reset |= collector.frame.chunks.len() != previous.branches.len();
    Ok(collector.frame)
}

fn has_overrides(tree: &Value) -> bool {
    let Some(node) = tree.object() else {
        return false;
    };
    node.get("props")
        .and_then(Value::object)
        .is_some_and(|p| p.contains_key("motion-blur"))
        || node
            .get("children")
            .and_then(Value::array)
            .is_some_and(|items| items.iter().any(has_overrides))
}

impl Collector<'_> {
    fn reserve(&mut self, count: usize) -> Result<i32> {
        let start = self.next;
        self.next = self
            .next
            .checked_add_unsigned(u32::try_from(count).map_err(|_| "Too many scene nodes")?)
            .ok_or("Too many scene nodes")?;
        Ok(start)
    }
    fn snapshot(&mut self, record: Record) -> Result<i32> {
        let start = self.reserve(1)?;
        let old = self.previous.branches.get(self.frame.chunks.len());
        self.frame.metrics.reset |= old.is_none_or(|old| {
            old.identity != 0
                || old.start != start
                || old.records[0].parent != record.parent
                || old.records[0].name != record.name
        });
        self.frame.chunks.push(Chunk::Fresh(Branch {
            start,
            records: vec![record],
            ..Branch::default()
        }));
        Ok(start)
    }
    // Scoped motion blur uses a complete snapshot. Its paint order includes
    // hidden branches so sampling a different frame never renumbers siblings.
    fn temporal(
        &mut self,
        tree: &Value,
        parent: i32,
        mut policy: i32,
        atomic: bool,
        visible: bool,
        order: &mut usize,
    ) -> Result<()> {
        let node = tree.object().ok_or("Lua scene node requires a type")?;
        let name = node.get("type").and_then(Value::text).unwrap_or_default();
        let visible = visible && node.get("_layercake_hidden") != Some(&Value::Bool(true));
        let mut props = node
            .get("props")
            .and_then(Value::object)
            .cloned()
            .unwrap_or_default();
        if let Some(value) = props.get("motion-blur") {
            let Value::Bool(enabled) = value else {
                return Err("motion_blur must be true or false".into());
            };
            if atomic {
                return Err("Set motion_blur on the enclosing Shader, Boolean or Scene3D viewport, not its internal nodes".into());
            }
            policy = i32::from(*enabled);
            self.frame.metrics.local_blur |= *enabled;
        }
        props.insert("__temporal-policy".into(), Value::Number(f64::from(policy)));
        props.insert("__temporal-order".into(), Value::Number(*order as f64));
        *order += 1;
        let id = if visible {
            self.snapshot(Record::new(self.ctx, parent, name.into(), props)?)?
        } else {
            0
        };
        let atomic = atomic || matches!(name, "Shader" | "Boolean" | "Scene3D");
        if let Some(children) = node.get("children").and_then(Value::array) {
            for child in children {
                self.temporal(child, id, policy, atomic, visible, order)?;
            }
        }
        Ok(())
    }
    fn record(&mut self, index: i32, parent: i32) -> Result<Record> {
        let l = self.l;
        l.get(index, c"type")?;
        let kind = values::key(l.string(-1));
        l.pop(1);
        l.get(index, c"props")?;
        let props = match values::read(l, -1, false)? {
            Value::Object(props) => Arc::unwrap_or_clone(props),
            _ => Properties::new(),
        };
        l.pop(1);
        self.frame.metrics.nodes += 1;
        self.frame.metrics.properties += props.len();
        Record::new(self.ctx, parent, kind, props)
    }

    fn compile(
        &mut self,
        index: i32,
        parent: i32,
        depth: usize,
        branch: &mut Branch,
    ) -> Result<()> {
        let l = self.l;
        let identity = int_field(l, index, c"_layercake_identity")?;
        if identity != 0 {
            branch.identities.insert(identity, branch.records.len());
        }
        let id = self.reserve(1)?;
        branch.records.push(self.record(index, parent)?);
        l.get(index, c"children")?;
        let children = l.top();
        for i in 1..=array_size(l, children)? {
            l.at(children, i as i64);
            if !hidden(l, -1, depth + 1)? {
                self.compile(l.top(), id, depth + 1, branch)?;
            }
            l.pop(1);
        }
        l.pop(1);
        Ok(())
    }

    fn walk(&mut self, index: i32, parent: i32, depth: usize) -> Result<()> {
        let l = self.l;
        if hidden(l, index, depth)? {
            return Ok(());
        }
        if !self.ctx.force_snapshot && describe(l, index, -1)? {
            let identity = int_field(l, -1, c"identity")?;
            let revision = int_field(l, -1, c"revision")?;
            let topology = int_field(l, -1, c"topology_revision")?;
            l.get(-1, c"eligible")?;
            let eligible = l.boolean(-1);
            l.pop(2);
            if eligible && identity != 0 {
                let old = self.previous.branches.get(self.frame.chunks.len());
                let chunk = if let Some(old) = old.filter(|b| {
                    b.identity == identity
                        && b.topology == topology
                        && b.start == self.next
                        && b.records[0].parent == parent
                }) {
                    self.reserve(old.records.len())?;
                    self.frame.metrics.reused += old.records.len();
                    let updates = if old.revision != revision {
                        self.changes(index, old)?
                    } else {
                        vec![]
                    };
                    Chunk::Retained { revision, updates }
                } else {
                    self.frame.metrics.reset = true;
                    let mut branch = Branch {
                        identity,
                        revision,
                        topology,
                        start: self.next,
                        ..Branch::default()
                    };
                    self.compile(index, parent, depth, &mut branch)?;
                    Chunk::Fresh(branch)
                };
                self.frame.acknowledgements.push(revision);
                l.duplicate(index);
                l.store(self.frame.refs, self.frame.acknowledgements.len() as i64);
                self.frame.chunks.push(chunk);
                return Ok(());
            }
        }
        let record = self.record(index, parent)?;
        let id = self.snapshot(record)?;
        l.get(index, c"children")?;
        let children = l.top();
        for i in 1..=array_size(l, children)? {
            l.at(children, i as i64);
            self.walk(l.top(), id, depth + 1)?;
            l.pop(1);
        }
        l.pop(1);
        Ok(())
    }

    fn changes(&mut self, index: i32, branch: &Branch) -> Result<Vec<Update>> {
        let l = self.l;
        if !describe(l, index, branch.revision)? {
            return Err("Missing Lua scene change callback".into());
        }
        let built = int_field(l, -1, c"change_descriptors_built")?;
        self.frame.metrics.descriptors += usize::try_from(built).unwrap_or_default();
        l.get(-1, c"changes")?;
        let changes = l.top();
        let count = array_size(l, changes)?;
        let mut order = Vec::with_capacity(count);
        for i in 1..=count {
            l.at(changes, i as i64);
            order.push((int_field(l, -1, c"identity")?, i));
            l.pop(1);
        }
        order.sort_unstable();
        let mut updates = Vec::with_capacity(count);
        for (identity, i) in order {
            let Some(&index) = branch.identities.get(&identity) else {
                continue;
            };
            l.at(changes, i as i64);
            let entry = l.top();
            l.get(entry, c"node")?;
            l.get(-1, c"props")?;
            let props = l.top();
            l.get(entry, c"properties")?;
            let keys = l.top();
            let count = array_size(l, keys)?;
            let record = &branch.records[index];
            let mut fields = Vec::with_capacity(count);
            for k in 1..=count {
                l.at(keys, k as i64);
                if l.kind(-1) != STRING {
                    return Err("Lua property key must be a string".into());
                }
                let key = values::key(l.string(-1));
                if obsolete(&key) {
                    return Err(STYLES.into());
                }
                let name = CString::new(key.as_ref()).map_err(|_| "Invalid Lua property name")?;
                l.get(props, &name)?;
                let value = if l.kind(-1) == NIL {
                    None
                } else {
                    Some(values::read(l, -1, false)?)
                };
                l.pop(2);
                self.frame.metrics.properties += 1;
                if record.authored.is_none() {
                    self.frame.metrics.compared += 1;
                    if record.props.get(&key) == value.as_ref() {
                        continue;
                    }
                }
                fields.push((key, value));
            }
            l.pop(4);
            let edit = if let Some(previous) = &record.authored {
                let mut raw = previous.clone();
                apply_fields(&mut raw, fields);
                let (authored, props) = shader(self.ctx, raw)?;
                Edit::Shader { authored, props }
            } else {
                Edit::Fields(fields)
            };
            updates.push(Update { index, edit });
            self.frame.metrics.nodes += 1;
            self.frame.metrics.reused = self.frame.metrics.reused.saturating_sub(1);
        }
        l.pop(2);
        Ok(updates)
    }
}
