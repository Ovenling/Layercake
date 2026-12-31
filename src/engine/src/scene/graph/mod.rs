//! One retained graph for both snapshots and incremental frames. External IDs
//! are stable within a composition. Render cache handles must additionally
//! distinguish two different lifetimes of the same ID, even within a batch.
mod bridge;
mod inspect;
pub(crate) mod prepare;
#[cfg(test)]
mod tests;

use super::{
    schema::{self, Primitive, Uniforms},
    value::{Key, Properties, Value},
};
use std::{
    cmp::Reverse,
    collections::{BinaryHeap, HashMap},
    sync::{
        Arc,
        atomic::{AtomicU64, Ordering},
    },
};

type Id = u64;
const ROOT: Id = 0;
type Result<T> = std::result::Result<T, String>;
const UNKNOWN: &str = "Live Lua mutation targets an unknown node.";
static NEXT_EPOCH: AtomicU64 = AtomicU64::new(1);

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct Handle(u64);
impl Handle {
    fn index(self) -> usize {
        self.0 as u32 as usize
    }
    fn generation(self) -> u32 {
        (self.0 >> 32) as u32
    }
}

#[derive(Default, Debug, Clone, Copy, PartialEq, Eq)]
pub(crate) struct Revisions {
    pub layout: u64,
    pub paint: u64,
    pub context: u64,
    pub structure: u64,
}

// Reparenting only changes a slot's link. It never clones the child's paint
// or descendants. Revisions likewise stay outside the shared payload.
#[derive(Clone)]
struct Node {
    id: Id,
    name: Key,
    primitive: Option<Primitive>,
    text: Key,
    props: Properties,
    children: Vec<Id>,
}
impl Node {
    fn new(id: Id, name: &str, text: &str) -> Self {
        Self {
            id,
            name: name.into(),
            primitive: Primitive::named(name),
            text: text.into(),
            props: Properties::new(),
            children: Vec::new(),
        }
    }
}

#[derive(Clone, Default)]
struct Slot {
    generation: u32,
    parent: Option<Id>,
    data: Option<Arc<Node>>,
    subtree: u64,
    revisions: Revisions,
}

#[derive(Clone)]
pub(crate) struct Graph {
    cache: Arc<prepare::Cache>,
    epoch: u64,
    revision: u64,
    structure: u64,
    pub(super) native: usize,
    pub(super) copies: usize,
    slots: Vec<Slot>,
    by_id: Arc<HashMap<Id, Handle>>,
    free: BinaryHeap<Reverse<u32>>,
}
impl Graph {
    pub(super) fn new() -> Self {
        let mut graph = Self {
            cache: Arc::default(),
            epoch: NEXT_EPOCH.fetch_add(1, Ordering::Relaxed),
            revision: 0,
            structure: 0,
            native: 0,
            copies: 0,
            slots: Vec::new(),
            by_id: Arc::default(),
            free: BinaryHeap::new(),
        };
        graph
            .allocate(ROOT, Node::new(ROOT, "#root", ""))
            .expect("root slot");
        graph
    }
    fn allocate(&mut self, id: Id, node: Node) -> Result<Handle> {
        let index = if let Some(Reverse(index)) = self.free.pop() {
            index
        } else {
            let index =
                u32::try_from(self.slots.len()).map_err(|_| "Scene ran out of node handles")?;
            self.slots.push(Slot {
                generation: 1,
                ..Slot::default()
            });
            index
        };
        let slot = &mut self.slots[index as usize];
        let handle = Handle(u64::from(slot.generation) << 32 | u64::from(index));
        self.native += usize::from(node.primitive.is_some());
        slot.data = Some(Arc::new(node));
        Arc::make_mut(&mut self.by_id).insert(id, handle);
        Ok(handle)
    }
    fn get(&self, handle: Handle) -> Option<&Slot> {
        self.slots
            .get(handle.index())
            .filter(|s| s.generation == handle.generation() && s.data.is_some())
    }
    fn slot(&self, id: Id) -> Option<&Slot> {
        self.get(*self.by_id.get(&id)?)
    }
    fn slot_mut(&mut self, id: Id) -> &mut Slot {
        &mut self.slots[self.by_id[&id].index()]
    }
    fn node(&self, id: Id) -> Result<&Node> {
        self.slot(id)
            .and_then(|s| s.data.as_deref())
            .ok_or_else(|| UNKNOWN.into())
    }
    // Only called after validating the ID and before it can be released.
    fn edit(&mut self, id: Id) -> &mut Node {
        let slot = &mut self.slots[self.by_id[&id].index()];
        let data = slot.data.as_mut().expect("live slot");
        if Arc::strong_count(data) > 1 && data.primitive.is_some() {
            self.copies += 1;
        }
        Arc::make_mut(data)
    }
    // Imported artifacts can contain arbitrary links. Live inserts already
    // check their ancestors, but a detached subtree might itself be deep.
    fn validate_tree(&self) -> Result<()> {
        let mut visited = vec![false; self.slots.len()];
        let mut stack = vec![(ROOT, 0)];
        while let Some((id, depth)) = stack.pop() {
            if depth > 128 {
                return Err("Scene exceeds 128 levels.".into());
            }
            let handle = self.by_id.get(&id).ok_or(UNKNOWN)?;
            if std::mem::replace(&mut visited[handle.index()], true) {
                return Err("Scene contains a cycle or repeated child.".into());
            }
            let node = self.slots[handle.index()].data.as_ref().ok_or(UNKNOWN)?;
            stack.extend(node.children.iter().map(|&child| (child, depth + 1)));
        }
        Ok(())
    }
    fn batch(&self) -> Batch {
        let mut next = self.clone();
        next.copies = 0;
        next.revision += 1;
        Batch {
            next,
            dirty: HashMap::new(),
            released: Vec::new(),
        }
    }
}

#[derive(Default)]
struct Dirty {
    new: bool,
    links: bool,
    text: bool,
    keys: Vec<Key>,
    changes: u32,
}

struct Batch {
    next: Graph,
    dirty: HashMap<Id, Dirty>,
    // A removed slot cannot alias a creation in the same transaction.
    released: Vec<u32>,
}
impl Batch {
    fn create(&mut self, id: Id, name: &str, text: &str) -> Result<Handle> {
        if name == "StyleScope" {
            return Err("Style scopes are no longer supported.".into());
        }
        if name.is_empty() || id == ROOT || self.next.by_id.contains_key(&id) {
            return Err("Live Lua CreateNode command is invalid or reuses an ID.".into());
        }
        let handle = self.next.allocate(id, Node::new(id, name, text))?;
        self.dirty.insert(
            id,
            Dirty {
                new: true,
                links: true,
                ..Dirty::default()
            },
        );
        Ok(handle)
    }
    fn detach(&mut self, child: Id) -> Result<()> {
        let parent = self.next.slot(child).ok_or(UNKNOWN)?.parent;
        if let Some(parent) = parent {
            self.next.edit(parent).children.retain(|&id| id != child);
            self.next.slot_mut(child).parent = None;
            self.dirty.entry(parent).or_default().links = true;
            self.dirty.entry(child).or_default().links = true;
        }
        Ok(())
    }
    fn insert(&mut self, parent: Id, child: Id, before: Option<Id>) -> Result<()> {
        if child == ROOT
            || parent == child
            || !self.next.by_id.contains_key(&parent)
            || !self.next.by_id.contains_key(&child)
        {
            return Err("Live Lua InsertNode command has an invalid parent or child.".into());
        }
        if !self.next.node(child)?.children.is_empty() {
            let mut cursor = Some(parent);
            while let Some(ancestor) = cursor {
                if ancestor == child {
                    return Err("Live Lua InsertNode command would create a cycle.".into());
                }
                cursor = self.next.slot(ancestor).ok_or(UNKNOWN)?.parent;
            }
        }
        if let Some(anchor) = before {
            if self.next.slot(anchor).and_then(|s| s.parent) != Some(parent) {
                return Err("Live Lua InsertNode anchor is not a child of its parent.".into());
            }
            if anchor == child {
                return Ok(());
            }
        }
        self.detach(child)?;
        let children = &mut self.next.edit(parent).children;
        if let Some(anchor) = before {
            let at = children
                .iter()
                .position(|&id| id == anchor)
                .ok_or("Missing insert anchor.")?;
            children.insert(at, child);
        } else {
            children.push(child);
        }
        self.next.slot_mut(child).parent = Some(parent);
        self.dirty.entry(parent).or_default().links = true;
        self.dirty.entry(child).or_default().links = true;
        Ok(())
    }
    fn remove(&mut self, id: Id) -> Result<()> {
        if id == ROOT {
            return Err("Cannot remove the scene root.".into());
        }
        self.detach(id)?;
        let mut queue = vec![id];
        while let Some(id) = queue.pop() {
            let handle = Arc::make_mut(&mut self.next.by_id)
                .remove(&id)
                .ok_or(UNKNOWN)?;
            let slot = &mut self.next.slots[handle.index()];
            let node = slot.data.take().ok_or(UNKNOWN)?;
            self.next.native -= usize::from(node.primitive.is_some());
            queue.extend_from_slice(&node.children);
            self.dirty.remove(&id);
            // Exhausted generations retire the slot permanently.
            if let Some(generation) = slot.generation.checked_add(1) {
                *slot = Slot {
                    generation,
                    ..Slot::default()
                };
                self.released.push(handle.index() as u32);
            }
        }
        Ok(())
    }
    fn set_text(&mut self, id: Id, text: &str) -> Result<()> {
        if self.next.node(id)?.text.as_ref() != text {
            self.next.edit(id).text = text.into();
            self.dirty.entry(id).or_default().text = true;
        }
        Ok(())
    }
    fn property(
        &mut self,
        id: Id,
        key: &str,
        value: Option<Value>,
        schema: &Uniforms,
    ) -> Result<()> {
        if schema::obsolete(key) {
            return Err(
                "Define properties inline; style attributes are no longer supported.".into(),
            );
        }
        let node = self.next.node(id)?;
        if let Some(v) = &value {
            schema.validate(node.primitive, key, v)?;
        }
        if node.props.get(key) == value.as_ref() {
            return Ok(());
        }
        let key: Key = node
            .props
            .get_key_value(key)
            .map_or_else(|| key.into(), |(k, _)| k.clone());
        let data = self.next.edit(id);
        if let Some(v) = value {
            data.props.insert(key.clone(), v);
        } else {
            data.props.remove(&key);
        }
        let dirty = self.dirty.entry(id).or_default();
        if !dirty.new {
            dirty.keys.push(key);
        }
        Ok(())
    }

    fn finish(&mut self, previous: &Graph) {
        // Compare final values, not intermediate writes. A batch can change a
        // color twice, or move a child out and back, without dirtying a draw.
        for (&id, dirty) in &mut self.dirty {
            let Some(slot) = self.next.slot(id) else {
                continue;
            };
            if dirty.new {
                dirty.changes = schema::ALL;
                continue;
            }
            let Some(old) = previous.slot(id) else {
                continue;
            };
            let before = old.data.as_deref().unwrap();
            let after = slot.data.as_deref().unwrap();
            if dirty.text && before.text != after.text {
                dirty.changes |= schema::LAYOUT;
            }
            if dirty.links && (old.parent != slot.parent || before.children != after.children) {
                dirty.changes |= schema::STRUCTURE | schema::CONTEXT;
            }
            if dirty.keys.len() > 1 {
                dirty.keys.sort_unstable();
                dirty.keys.dedup();
            }
            for key in &dirty.keys {
                if before.props.get(key) != after.props.get(key) {
                    dirty.changes |= schema::classify(after.primitive, key);
                }
            }
        }
        self.next.free.extend(self.released.drain(..).map(Reverse));
        self.propagate();
    }

    fn propagate(&mut self) {
        let revision = self.next.revision;
        let mut descendants = Vec::new();
        for (&id, dirty) in &self.dirty {
            let mask = dirty.changes;
            if mask == 0 {
                continue;
            }
            let slot = self.next.slot_mut(id);
            if mask & schema::LAYOUT != 0 {
                slot.revisions.layout = revision;
            }
            if mask & schema::PAINT != 0 {
                slot.revisions.paint = revision;
            }
            if mask & schema::CONTEXT != 0 {
                descendants.push(id);
            }
            if mask & schema::STRUCTURE != 0 {
                slot.revisions.structure = revision;
                self.next.structure = revision;
            }
            let mut cursor = Some(id);
            while let Some(at) = cursor {
                let slot = self.next.slot_mut(at);
                if slot.subtree == revision {
                    break;
                }
                slot.subtree = revision;
                cursor = slot.parent;
            }
        }
        // A changed ancestor affects inherited context, never local paint.
        // Each link is walked at most once even when many ancestors changed.
        while let Some(id) = descendants.pop() {
            let slot = self.next.slot_mut(id);
            if slot.revisions.context == revision {
                continue;
            }
            slot.revisions.context = revision;
            descendants.extend_from_slice(&slot.data.as_ref().unwrap().children);
        }
    }
}
