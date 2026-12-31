//! Both wire messages and in-process Lua changes use one atomic transaction.
use super::*;
use crate::lua::Change;
use serde_json::Value as Json;

fn id(v: &Json) -> Option<u64> {
    v.as_u64().or_else(|| v.as_str()?.parse().ok()).or_else(|| {
        v.as_f64()
            .filter(|v| v.fract() == 0. && *v >= 0. && *v < 9_007_199_254_740_992.)
            .map(|n| n as u64)
    })
}
impl Batch {
    fn command(&mut self, cmd: &Json, schema: &Uniforms) -> Result<()> {
        if !cmd.is_object() {
            return Err("Invalid live Lua mutation.".into());
        }
        let op = cmd["op"].as_str().unwrap_or_default();
        let target = id(&cmd["id"]);
        let text = cmd["text"].as_str().unwrap_or_default();
        if op == "create" {
            self.create(
                target.ok_or(UNKNOWN)?,
                cmd["nodeType"].as_str().unwrap_or(""),
                text,
            )?;
            return Ok(());
        }
        if op == "insert" {
            if target.is_some_and(|key| !self.next.by_id.contains_key(&key)) {
                return Err(UNKNOWN.into());
            }
            let (Some(parent), Some(child)) = (id(&cmd["parent"]), id(&cmd["child"])) else {
                return Err("Live Lua InsertNode command has an invalid parent or child.".into());
            };
            return self.insert(parent, child, id(&cmd["before"]));
        }
        let target = target
            .filter(|i| self.next.by_id.contains_key(i))
            .ok_or(UNKNOWN)?;
        let key = cmd["key"].as_str().unwrap_or_default();
        match op {
            "setProperty" => {
                if key.is_empty() || cmd.get("value").is_none() {
                    return Err("Live Lua SetProperty command is missing a key or value.".into());
                }
                self.property(target, key, Some(Value::from_json(&cmd["value"])), schema)
            }
            "resetProperty" => {
                if key.is_empty() {
                    return Err("Live Lua ResetProperty command is missing a key.".into());
                }
                self.property(target, key, None, schema)
            }
            "remove" => self.remove(target),
            "setText" => self.set_text(target, text),
            _ => Err(format!("Unknown live Lua mutation operation {op}.")),
        }
    }
    fn change(&mut self, change: Change, schema: &Uniforms) -> Result<()> {
        match change {
            Change::Create(id, key) => self.create(id as Id, &key, "").map(|_| ()),
            Change::Insert(parent, id) => self.insert(parent as Id, id as Id, None),
            Change::Set(id, key, v) => self.property(id as Id, &key, Some(v), schema),
            Change::Reset(id, key) => self.property(id as Id, &key, None, schema),
        }
    }
    fn import(&mut self, node: &Json, parent: Id, schema: &Uniforms, depth: u32) -> Result<()> {
        if depth > 128 {
            return Err("Scene exceeds 128 levels.".into());
        }
        let name = node["type"].as_str().ok_or("Invalid scene node")?;
        let index = self.next.by_id.len() as u64;
        self.create(index, name, node["text"].as_str().unwrap_or(""))?;
        self.insert(parent, index, None)?;
        if let Some(props) = node["props"].as_object() {
            for (k, v) in props {
                self.property(index, k, Some(Value::from_json(v)), schema)?;
            }
        }
        for child in node["children"].as_array().into_iter().flatten() {
            self.import(child, index, schema, depth + 1)?
        }
        Ok(())
    }
}
impl Graph {
    fn transaction(&mut self, apply: impl FnOnce(&mut Batch) -> Result<()>) -> Result<()> {
        let mut batch = self.batch();
        apply(&mut batch)?;
        if batch.dirty.values().any(|c| c.links) {
            batch.next.validate_tree()?
        }
        if !batch.released.is_empty() {
            let entries = &mut Arc::make_mut(&mut batch.next.cache).entries;
            for &index in &batch.released {
                if let Some(entry) = entries.get_mut(index as usize) {
                    *entry = Default::default()
                }
            }
        }
        batch.finish(self);
        *self = batch.next;
        Ok(())
    }
    pub(in crate::scene) fn wire(&mut self, commands: &[Json], schema: &Uniforms) -> Result<()> {
        if commands.is_empty() {
            self.copies = 0;
            return Ok(());
        }
        self.transaction(|batch| {
            for command in commands {
                batch.command(command, schema)?
            }
            Ok(())
        })
    }
    pub(in crate::scene) fn changes(
        &mut self,
        commands: Vec<Change>,
        schema: &Uniforms,
    ) -> Result<()> {
        if commands.is_empty() {
            self.copies = 0;
            return Ok(());
        }
        self.transaction(|batch| {
            for command in commands {
                batch.change(command, schema)?
            }
            Ok(())
        })
    }
    pub(in crate::scene) fn tree(&mut self, node: &Json, schema: &Uniforms) -> Result<()> {
        self.transaction(|b| b.import(node, ROOT, schema, 0))
    }
}
