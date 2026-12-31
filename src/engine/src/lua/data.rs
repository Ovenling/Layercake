//! Data tables keep empty arrays distinct from empty objects and preserve
//! explicit nulls. A recursion stack rejects cycles without rejecting aliases.
use super::*;
use mlua_sys as ffi;
use std::{collections::HashSet, io::Read};
use url::Url;

const NULL: &std::ffi::CStr = c"Layercake.data.null";
const KIND: &std::ffi::CStr = c"Layercake.data.kind";

pub(super) fn install(l: &Stack<'_>) -> Result<()> {
    l.table();
    l.duplicate(-1);
    l.registry(NULL);
    l.set(-2, c"null")
}
fn marked(l: &Stack<'_>, kind: &str) -> Result<()> {
    l.table();
    l.table();
    l.push_string(kind);
    l.set(-2, KIND)?;
    l.metatable(-2);
    Ok(())
}
fn push(l: &Stack<'_>, v: &Json, depth: u32) -> Result<()> {
    if depth > 64 || !l.check(8) {
        return Err("Data exceeds 64 levels".into());
    }
    match v {
        Json::Null => l.raw(ffi::LUA_REGISTRYINDEX, NULL),
        Json::Array(a) => {
            marked(l, "array")?;
            for (i, v) in a.iter().enumerate() {
                push(l, v, depth + 1)?;
                l.store(-2, i as i64 + 1)
            }
        }
        Json::Object(o) => {
            marked(l, "object")?;
            for (k, v) in o {
                l.push_string(k);
                push(l, v, depth + 1)?;
                l.cache(-3)
            }
        }
        _ => l.push_json(v)?,
    }
    Ok(())
}
fn read(l: &Stack<'_>, index: i32, seen: &mut HashSet<usize>) -> Result<Json> {
    if seen.len() > 64 || !l.check(8) {
        return Err("Data exceeds 64 levels".into());
    }
    let i = l.absolute(index);
    match l.kind(i) {
        NIL => return Ok(Json::Null),
        BOOLEAN => return Ok(Json::Bool(l.boolean(i))),
        NUMBER => {
            let n = l.number(i);
            if !n.is_finite() {
                return Err("Data contains a non-finite number".into());
            }
            return Ok(Value::Number(n).json());
        }
        STRING => return Ok(l.utf8(i)?.into()),
        TABLE => {}
        _ => return Err("Data contains an unsupported Lua value".into()),
    }
    l.raw(ffi::LUA_REGISTRYINDEX, NULL);
    let null = unsafe { ffi::lua_rawequal(l.state, i, -1) != 0 };
    l.pop(1);
    if null {
        return Ok(Json::Null);
    }
    let identity = unsafe { ffi::lua_topointer(l.state, i) } as usize;
    if !seen.insert(identity) {
        return Err("Data contains a cyclic table".into());
    }
    let n = l.length(i);
    let array = if unsafe { ffi::lua_getmetatable(l.state, i) } != 0 {
        l.raw(-1, KIND);
        let yes = match l.string(-1).text() {
            "array" => true,
            "object" => false,
            _ => n != 0,
        };
        l.pop(2);
        yes
    } else {
        n != 0
    };
    let result = if array {
        let mut a = vec![];
        for index in 1..=n {
            l.at(i, index as i64);
            if l.kind(-1) == NIL {
                return Err("Data array has a hole".into());
            }
            a.push(read(l, -1, seen)?);
            l.pop(1)
        }
        l.nil();
        while l.next(i) {
            if !(1..=n as i64).contains(&l.integer(-2)) {
                return Err("Data array has a non-array key".into());
            }
            l.pop(1)
        }
        Json::Array(a)
    } else {
        let mut m = serde_json::Map::new();
        l.nil();
        while l.next(i) {
            if l.kind(-2) != STRING {
                return Err("Data object keys must be strings".into());
            }
            m.insert(l.utf8(-2)?.to_owned(), read(l, -1, seen)?);
            l.pop(1)
        }
        Json::Object(m)
    };
    seen.remove(&identity);
    Ok(result)
}

fn csv(input: &str) -> Result<Vec<Vec<String>>> {
    let mut chars = input.trim_start_matches('\u{feff}').chars().peekable();
    let (mut rows, mut row, mut cell) = (vec![], vec![], String::new());
    let (mut quoted, mut closed) = (false, false);
    while let Some(c) = chars.next() {
        if quoted {
            if c != '"' {
                cell.push(c)
            } else if chars.next_if_eq(&'"').is_some() {
                cell.push('"')
            } else {
                quoted = false;
                closed = true
            }
        } else if matches!(c, ',' | '\r' | '\n') {
            row.push(std::mem::take(&mut cell));
            closed = false;
            if c != ',' {
                rows.push(std::mem::take(&mut row));
            }
            if c == '\r' {
                chars.next_if_eq(&'\n');
            }
        } else if closed {
            return Err("Invalid CSV: characters after closing quote".into());
        } else if c == '"' {
            if !cell.is_empty() {
                return Err("Invalid CSV: quote inside unquoted field".into());
            }
            quoted = true
        } else {
            cell.push(c)
        }
    }
    if quoted {
        return Err("Invalid CSV: unterminated quoted field".into());
    }
    if !row.is_empty() || !cell.is_empty() || closed {
        row.push(cell);
        rows.push(row)
    }
    Ok(rows)
}
fn encode_csv(data: &Json) -> Result<String> {
    let mut buf = String::new();
    for row in data.as_array().ok_or("CSV root must be an array of rows")? {
        for (i, v) in row
            .as_array()
            .filter(|v| !v.is_empty())
            .ok_or("CSV rows must be nonempty arrays")?
            .iter()
            .enumerate()
        {
            if i > 0 {
                buf.push(',')
            }
            let text = match v {
                Json::Bool(_) | Json::Number(_) => v.to_string(),
                Json::Null => String::new(),
                Json::String(s) => s.clone(),
                _ => return Err("CSV cells must be scalar values".into()),
            };
            if text.contains([',', '"', '\r', '\n']) {
                buf.push('"');
                buf.push_str(&text.replace('"', "\"\""));
                buf.push('"')
            } else {
                buf.push_str(&text)
            }
        }
        buf.push_str("\r\n")
    }
    Ok(buf)
}

fn project(rows: Vec<Vec<String>>, options: &Json, force: bool) -> Result<Json> {
    let mut columns = vec![];
    let mut used = HashSet::new();
    let explicit = options.get("columns").is_some();
    let flag = options.get("skip_first_row");
    let selected = options
        .get("type")
        .or_else(|| options.get("format"))
        .and_then(Json::as_str);
    if selected.is_some_and(|f| !f.eq_ignore_ascii_case("csv")) {
        return Err("CSV options must use CSV format".into());
    }
    if !force && !explicit && flag.is_none() && selected.is_none() {
        return Ok(json!(rows));
    }
    let skip = match flag {
        Some(b) => b.as_bool().ok_or("data.skip_first_row must be a boolean")?,
        None => !explicit,
    };
    if explicit {
        let names = options["columns"]
            .as_object()
            .ok_or("data.columns must be a table")?;
        for (name, v) in names {
            let index = v
                .as_u64()
                .filter(|&n| n > 0 && n <= i32::MAX as u64 && !name.is_empty())
                .ok_or("data.columns must map nonempty names to positive column numbers")?
                as usize
                - 1;
            if !used.insert(index) {
                return Err("data.columns cannot use the same column twice".into());
            }
            columns.push((name.clone(), index));
        }
        if columns.is_empty() {
            return Err("data.columns cannot be empty".into());
        }
    } else if let Some(headers) = rows.first() {
        let mut seen = HashSet::new();
        for (i, name) in headers.iter().enumerate() {
            if name.is_empty() || !seen.insert(name) {
                return Err("CSV header names must be nonempty and unique".into());
            }
            columns.push((name.clone(), i));
        }
    }
    let mut result = vec![];
    for row in rows.into_iter().skip(usize::from(skip)) {
        if !explicit && row.len() != columns.len() {
            return Err("CSV row has a different number of fields than its header".into());
        }
        let mut fields = serde_json::Map::new();
        for (k, i) in &columns {
            fields.insert(
                k.clone(),
                row.get(*i)
                    .ok_or("CSV row is missing a requested column")?
                    .as_str()
                    .into(),
            );
        }
        result.push(Json::Object(fields));
    }
    Ok(result.into())
}
fn load(l: &Stack<'_>) -> Result<(String, Vec<u8>, Json)> {
    let opts = if l.kind(1) == TABLE {
        l.json(1)?
    } else if l.kind(2) == TABLE {
        l.json(2)?
    } else {
        json!({})
    };
    let name = opts["src"]
        .as_str()
        .filter(|s| !s.is_empty())
        .or_else(|| (l.kind(1) == STRING).then(|| l.string(1).text()))
        .unwrap_or("");
    if name.is_empty() {
        return Err("data.load source is empty".into());
    }
    let url = Url::parse(name)
        .ok()
        .filter(|_| !Path::new(name).is_absolute());
    let field = |key: &str| -> Result<&str> {
        match opts.get(key) {
            Some(v) => v
                .as_str()
                .ok_or_else(|| format!("data.{key} must be a string")),
            None => Ok(""),
        }
    };
    let a = field("type")?;
    let b = field("format")?;
    if !a.is_empty() && !b.is_empty() && !a.eq_ignore_ascii_case(b) {
        return Err("data.type and data.format disagree".into());
    }
    let fmt = [a, b, if l.kind(2) == STRING { l.utf8(2)? } else { "" }]
        .into_iter()
        .find(|s| !s.is_empty());
    let mut format = fmt
        .unwrap_or_else(|| {
            Path::new(url.as_ref().map_or(name, Url::path))
                .extension()
                .and_then(|s| s.to_str())
                .unwrap_or("")
        })
        .to_ascii_lowercase();
    if format == "txt" {
        format = "text".into()
    }
    if !matches!(
        format.as_str(),
        "text" | "json" | "yaml" | "yml" | "toml" | "csv"
    ) {
        return Err("data.load requires a text, json, yaml, toml, or csv format".into());
    }
    if format != "csv" && (opts.get("columns").is_some() || opts.get("skip_first_row").is_some()) {
        return Err("data.columns and data.skip_first_row require CSV format".into());
    }
    let mut bytes = Vec::new();
    if let Some(url) = url
        .as_ref()
        .filter(|v| matches!(v.scheme(), "http" | "https"))
    {
        let mut request = http::Request::new(url.clone());
        if let Some(headers) = opts.get("headers") {
            for (k, v) in headers
                .as_object()
                .ok_or("data.load headers must be a table")?
            {
                request.headers.push((
                    k.clone(),
                    v.as_str()
                        .ok_or("data.load headers must map strings to strings")?
                        .into(),
                ));
            }
        }
        if let Some(t) = opts.get("timeout_ms") {
            request.timeout = std::time::Duration::from_millis(
                t.as_u64()
                    .filter(|v| (1..=300_000).contains(v))
                    .ok_or("data.load timeout_ms must be 1..300000")?,
            );
        }
        let response = request.perform(&mut bytes)?;
        if !(200..300).contains(&response.status) {
            return Err(format!("data.load HTTP status {}", response.status));
        }
    } else {
        let path = match url {
            None => l.root().join(name),
            Some(v) => v
                .to_file_path()
                .map_err(|_| "data.load supports local paths or HTTP(S) URLs")?,
        };
        std::fs::File::open(&path)
            .and_then(|f| f.take((64 << 20) + 1).read_to_end(&mut bytes))
            .map_err(|e| format!("Cannot read data file {}: {e}", path.display()))?;
        if bytes.len() > 64 << 20 {
            return Err("Data file exceeds 64 MiB".into());
        }
    }
    Ok((format, bytes, opts))
}

pub(super) fn call(l: &Stack<'_>, name: &str) -> Result<i32> {
    if name == "array" {
        marked(l, "array")?;
        return Ok(1);
    }
    if let Some(format) = name.strip_prefix("to_") {
        let data = read(l, 1, &mut HashSet::new())?;
        let encoded = match format {
            "json" => data.to_string(),
            "yaml" => serde_yaml_ng::to_string(&data).map_err(|e| e.to_string())?,
            "toml" => {
                if !data.is_object() {
                    return Err("TOML root must be an object".into());
                }
                toml::to_string(&data).map_err(|e| format!("Cannot write TOML: {e}"))?
            }
            "csv" => encode_csv(&data)?,
            _ => return Err("Unknown data format".into()),
        };
        l.push_string(&encoded);
        return Ok(1);
    }
    let (kind, bytes, options) = if name == "load" {
        load(l)?
    } else {
        if l.kind(1) != STRING {
            return Err("data.from_* requires a string".into());
        }
        (
            name.trim_start_matches("from_").to_owned(),
            l.string(1).slice().to_vec(),
            if l.kind(2) == TABLE {
                l.json(2)?
            } else {
                Json::Null
            },
        )
    };
    if kind == "text" {
        l.push_bytes(&bytes);
        return Ok(1);
    }
    let data = match kind.as_str() {
        "json" => serde_json::from_slice(&bytes).map_err(|e| format!("Invalid JSON: {e}"))?,
        "yaml" | "yml" => {
            serde_yaml_ng::from_slice(&bytes).map_err(|e| format!("Invalid YAML: {e}"))?
        }
        "toml" => toml::from_str(std::str::from_utf8(&bytes).map_err(|_| "Invalid TOML")?)
            .map_err(|e| format!("Invalid TOML: {e}"))?,
        "csv" => project(
            csv(std::str::from_utf8(&bytes).map_err(|_| "Invalid CSV: field is not UTF-8")?)?,
            &options,
            name == "from_csv" && !options.is_null(),
        )?,
        _ => return Err("Unknown data format".into()),
    };
    push(l, &data, 0)?;
    Ok(1)
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn csv_keeps_line_breaks_inside_fields() {
        let raw = "\u{feff}name,text\r\na,\"b,c\"\r\nc,\"d\"\"\ne\"\r\n";
        let rows = csv(raw).unwrap();
        assert_eq!(rows[2][1], "d\"\ne");
        assert_eq!(encode_csv(&json!(rows)).unwrap(), &raw[3..]);
        assert!(csv("x,\"hello").is_err());
        assert!(csv("x,\"hello\"!").is_err());
    }
}
