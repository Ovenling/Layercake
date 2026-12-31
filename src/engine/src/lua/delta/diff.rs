//! Wire order is observable. Emit journaled scalar edits first, then
//! snapshot/shader differences with assignments preceding removals.
use super::*;
use std::cmp::Ordering;

fn ordered(fields: &mut Vec<(&str, Option<&Value>)>) {
    // BTreeMap uses UTF-8 ordering. The scene protocol sorts UTF-16 code units.
    if fields.iter().any(|(k, _)| !k.is_ascii()) {
        fields.sort_by(|a, b| a.0.encode_utf16().cmp(b.0.encode_utf16()));
    }
}

fn difference<'a>(
    old: &'a Properties,
    new: &'a Properties,
    compared: &mut usize,
    mut emit: impl FnMut(&'a str, Option<&'a Value>),
) {
    if old == new {
        return;
    }
    let mut before = old.iter().peekable();
    let mut after = new.iter().peekable();
    let mut set = vec![];
    let mut reset = vec![];
    while before.peek().is_some() || after.peek().is_some() {
        *compared += 1;
        let order = match (before.peek(), after.peek()) {
            (None, _) => Ordering::Greater,
            (_, None) => Ordering::Less,
            (Some((a, _)), Some((b, _))) => a.cmp(b),
        };
        if order == Ordering::Less {
            let (key, _) = before.next().unwrap();
            reset.push((key.as_ref(), None));
        } else {
            let (key, value) = after.next().unwrap();
            if order == Ordering::Greater || before.next().unwrap().1 != value {
                set.push((key.as_ref(), Some(value)));
            }
        }
    }
    ordered(&mut set);
    ordered(&mut reset);
    for (key, value) in set.into_iter().chain(reset) {
        emit(key, value);
    }
}

struct Output<'a> {
    ctx: &'a Context,
    compared: &'a mut usize,
}
impl Output<'_> {
    fn fields(&mut self, id: i32, old: &Properties, new: &Properties) {
        difference(old, new, self.compared, |key, value| {
            property(self.ctx, id, key, value)
        })
    }
    fn create(&mut self, id: i32, record: &Record, props: &Properties) {
        self.ctx.emit(Change::Create(id, record.name.clone()));
        self.fields(id, &Properties::new(), props);
        self.ctx.emit(Change::Insert(record.parent, id));
    }

    fn rebuild(&mut self, branch: &Branch, updates: &[Update]) {
        let changes: HashMap<_, _> = updates.iter().map(|u| (u.index, &u.edit)).collect();
        for (i, record) in branch.records.iter().enumerate() {
            let id = branch.start + i as i32;
            match changes.get(&i) {
                None => self.create(id, record, &record.props),
                Some(Edit::Shader { props, .. }) => self.create(id, record, props),
                Some(Edit::Fields(fields)) => {
                    let mut props = record.props.clone();
                    apply_fields(&mut props, fields.iter().cloned());
                    self.create(id, record, &props);
                }
            }
        }
    }
}

fn property(ctx: &Context, id: i32, key: &str, value: Option<&Value>) {
    ctx.emit(match value {
        Some(v) => Change::Set(id, key.into(), v.clone()),
        None => Change::Reset(id, key.into()),
    });
}
impl Pending {
    pub(super) fn emit(&mut self, previous: &Delta, ctx: &Context) {
        let mut output = Output {
            ctx,
            compared: &mut self.metrics.compared,
        };
        if self.metrics.reset {
            for (i, chunk) in self.chunks.iter().enumerate() {
                match chunk {
                    Chunk::Fresh(branch) => output.rebuild(branch, &[]),
                    Chunk::Retained { updates, .. } => {
                        output.rebuild(&previous.branches[i], updates)
                    }
                }
            }
            return;
        }
        for (chunk, old) in self.chunks.iter().zip(&previous.branches) {
            if let Chunk::Retained { updates, .. } = chunk {
                for change in updates {
                    if let Edit::Fields(fields) = &change.edit {
                        for (key, value) in fields {
                            property(ctx, old.start + change.index as i32, key, value.as_ref());
                        }
                    }
                }
            }
        }
        for (chunk, old) in self.chunks.iter().zip(&previous.branches) {
            match chunk {
                Chunk::Fresh(branch) => {
                    output.fields(old.start, &old.records[0].props, &branch.records[0].props)
                }
                Chunk::Retained { updates, .. } => {
                    let mut shaders: Vec<_> = updates
                        .iter()
                        .filter_map(|u| match &u.edit {
                            Edit::Shader { props, .. } => Some((u.index, props)),
                            _ => None,
                        })
                        .collect();
                    shaders.sort_unstable_by_key(|(i, _)| *i);
                    for (index, props) in shaders {
                        output.fields(old.start + index as i32, &old.records[index].props, props);
                    }
                }
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn snapshot_order_and_comparison_cost() {
        let props = |keys: &[&str]| {
            keys.iter()
                .map(|&key| (Key::from(key), Value::Null))
                .collect::<Properties>()
        };
        let old = props(&["x", "width", "α", "fill"]);
        let new = props(&["width", "opacity", "\u{e000}", "🪶"]);
        let mut fields = vec![];
        let mut count = 0;
        difference(&old, &old, &mut count, |_, _| panic!("same values"));
        assert_eq!(count, 0);
        difference(&old, &new, &mut count, |k, v| fields.push((k, v.is_some())));
        assert_eq!(count, 7);
        assert_eq!(
            fields,
            [
                ("opacity", true),
                ("🪶", true),
                ("\u{e000}", true),
                ("fill", false),
                ("x", false),
                ("α", false)
            ]
        );
    }
}
