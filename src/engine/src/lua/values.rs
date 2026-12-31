//! Translate Lua values directly into the retained scene representation.
use super::stack::*;
use crate::scene::value::{Key as FieldKey, Properties, Value};
use std::sync::Arc;

pub(super) fn check_sound(l: &Stack<'_>, index: i32, depth: usize) -> Result<()> {
    if depth > 64 || !l.check(8) {
        return Err("sound table is too deep or cyclic".into());
    }
    let i = l.absolute(index);
    match l.kind(i) {
        NUMBER | STRING | BOOLEAN => return Ok(()),
        FUNCTION => return Err("sound descriptors cannot contain Lua functions".into()),
        TABLE => {}
        _ => return Err("sound contains an unsupported value".into()),
    }
    let length = l.length(i);
    let mut numeric = 0;
    let mut named = false;
    l.nil();
    while l.next(i) {
        if l.kind(-2) == STRING {
            named = true
        } else if (1..=length as i64).contains(&l.integer(-2)) {
            numeric += 1
        } else {
            return Err("sound arrays must be dense and indexed from 1".into());
        }
        check_sound(l, -1, depth + 1)?;
        l.pop(1);
    }
    if numeric != length || (numeric > 0 && named) {
        return Err("sound arrays must be dense and cannot contain named keys".into());
    }
    Ok(())
}
pub(super) fn key(text: Text<'_>) -> FieldKey {
    String::from_utf8_lossy(text.slice()).as_ref().into()
}

pub(super) fn read(l: &Stack<'_>, index: i32, tree: bool) -> Result<Value> {
    let top = l.top();
    let result = value(l, index, tree, 0);
    if result.is_err() {
        // A rejected nested value can leave parent table keys on the Lua stack.
        l.truncate(top);
    }
    result
}

fn value(l: &Stack<'_>, index: i32, tree: bool, depth: usize) -> Result<Value> {
    if depth > 64 {
        return Err("Lua scene exceeds 64 levels (possibly a cyclic table)".into());
    }
    if !l.check(8) {
        return Err("Lua scene exceeds available stack space".into());
    }
    let i = l.absolute(index);
    match l.kind(i) {
        NIL => Ok(Value::Null),
        BOOLEAN => Ok(Value::Bool(l.boolean(i))),
        NUMBER => {
            let n = l.number(i);
            if !n.is_finite() {
                return Err("Lua scene contains a non-finite number".into());
            }
            Ok(Value::Number(n))
        }
        STRING => Ok(Value::String(key(l.string(i)))),
        USERDATA => {
            let path = l.path(i).map_err(|_| "Unsupported Lua userdata in scene")?;
            Ok(path.encode().clone())
        }
        TABLE => {
            let n = l.length(i);
            if n > 0 {
                let mut items = Vec::new();
                for j in 1..=n {
                    l.at(i, j as i64);
                    // A complete tree includes hidden nodes for motion-blur overrides.
                    let hidden = if !tree && l.kind(-1) == TABLE {
                        l.raw(-1, c"_layercake_hidden");
                        let hidden = l.boolean(-1);
                        l.pop(1);
                        hidden
                    } else {
                        false
                    };
                    if !hidden {
                        items.push(value(l, -1, tree, depth + 1)?);
                    }
                    l.pop(1);
                }
                return Ok(Value::Array(items.into()));
            }
            let mut fields = Properties::new();
            l.nil();
            while l.next(i) {
                if l.kind(-2) != STRING {
                    return Err("Lua object keys must be strings".into());
                }
                let field = l.string(-2);
                if l.kind(-1) != FUNCTION && (tree || field.slice() != b"_layercake_hidden") {
                    fields.insert(key(field), value(l, -1, tree, depth + 1)?);
                }
                l.pop(1);
            }
            Ok(Value::Object(Arc::new(fields)))
        }
        _ => Err("Unsupported Lua scene value".into()),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn evaluate(source: &str, tree: bool) -> Result<Value> {
        let mut l = Stack::new().unwrap();
        l.load(c"values", source.as_bytes()).unwrap();
        l.call(0, 1).unwrap();
        let result = read(&l, -1, tree);
        assert_eq!(l.top(), 1);
        l.close();
        result
    }

    #[test]
    fn scene_tables_preserve_types_and_only_filter_hidden_nodes_in_visible_snapshots() {
        let source = r#"return {
            children = {{_layercake_hidden=true, x=5}, {name="Ж\0✧", values={false, -3.5, {}}}},
            render = function() end, _layercake_hidden=false
        }"#;
        let visible = json!({"name":"Ж\0✧", "values":[false, -3.5, {}]});
        assert_eq!(
            evaluate(source, false).unwrap().json(),
            json!({"children":[visible]})
        );
        assert_eq!(
            evaluate(source, true).unwrap().json(),
            json!({"children":[{"_layercake_hidden":true, "x":5},visible], "_layercake_hidden":false})
        );
        assert_eq!(evaluate("return nil", false).unwrap(), Value::Null);
    }

    #[test]
    fn rejected_values_restore_the_lua_stack() {
        for (source, reason) in [
            ("return {a={1, 0/0}}", "non-finite"),
            ("return {a={1, math.huge}}", "non-finite"),
            ("return {a={[false]=3}}", "object keys"),
            ("return {a={function() end}}", "Unsupported Lua scene value"),
            ("return {a=io.stdout}", "Unsupported Lua userdata"),
            ("local t={}; t[1]=t; return t", "64 levels"),
        ] {
            assert!(
                evaluate(source, false).unwrap_err().contains(reason),
                "{source}"
            );
        }
    }

    #[test]
    fn path_userdata_keeps_the_native_encoding() {
        let mut l = Stack::new().unwrap();
        let mut path = crate::geometry::Path::default();
        path.move_to(crate::geometry::pt(12., 5.));
        path.line_to(crate::geometry::pt(13., 6.));
        l.push_path(path.clone()).unwrap();
        assert_eq!(&read(&l, -1, false).unwrap(), path.encode());
        l.close();
    }
}
