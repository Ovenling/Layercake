//! A fresh parser per document retains multiline state across lines, but
//! never across different compositions. Token ranges are UTF-8 byte ranges.
use super::*;
use std::{collections::BTreeSet, sync::LazyLock};
use syntect::parsing::{ParseState, ScopeStack, SyntaxReference, SyntaxSet};

static SYNTAXES: LazyLock<SyntaxSet> = LazyLock::new(SyntaxSet::load_defaults_nonewlines);
static THEMES: LazyLock<Json> = LazyLock::new(|| {
    serde_json::from_str(include_str!("themes.json")).expect("bundled code themes")
});

// Resolve extension and dialect aliases to grammars in the syntax pack.
const DIALECTS: &[(&str, &str)] = &[
    ("TypeScript", "js"),
    ("TypeScript React", "jsx"),
    ("TSX", "jsx"),
    ("JavaScript React", "jsx"),
    ("JSX", "js"),
    ("Vue", "html"),
    ("Svelte", "html"),
    ("QML", "js"),
    ("Kotlin", "java"),
    ("Groovy", "java"),
    ("Gradle", "java"),
    ("CMake", "sh"),
    ("Zsh", "sh"),
    ("Fish", "sh"),
    ("Nushell", "sh"),
    ("Dockerfile", "sh"),
    ("PowerShell", "sh"),
    ("OpenCL", "c"),
    ("GLSL", "c"),
    ("HLSL", "cpp"),
    ("CUDA", "cpp"),
    ("WGSL", "rs"),
    ("Objective-C++", "mm"),
    ("Arduino", "cpp"),
    ("C++ Header", "cpp"),
    ("C Header", "c"),
    ("Dart", "java"),
    ("Scala", "java"),
    ("Processing", "java"),
    ("Swift", "cpp"),
    ("GraphQL", "js"),
    ("JSON5", "js"),
    ("TOML", "ini"),
    ("Nix", "sh"),
    ("INI", "ini"),
    ("RSS", "xml"),
    ("XSLT", "xml"),
    ("SVG", "xml"),
    ("XML Schema", "xml"),
    ("XHTML", "html"),
    ("Jinja", "html"),
    ("MDX", "md"),
    ("GitHub Markdown", "md"),
    ("PostgreSQL", "sql"),
    ("MySQL", "sql"),
    ("SQLite", "sql"),
    ("PL/SQL", "sql"),
    ("Luau", "lua"),
    ("GDScript", "py"),
    ("Python 3", "py"),
    ("Cython", "py"),
    ("Starlark", "py"),
    ("R Markdown", "md"),
    ("TeX", "tex"),
    ("LaTeX", "tex"),
    ("Common Lisp", "lisp"),
    ("ClojureScript", "clj"),
    ("SCSS", "css"),
    ("Less", "css"),
    ("Sass", "css"),
    ("WebAssembly", "lisp"),
];
fn grammar(name: &str) -> Option<&'static SyntaxReference> {
    let alias = match name.to_ascii_lowercase().as_str() {
        "plain" | "plaintext" | "text" => return Some(SYNTAXES.find_syntax_plain_text()),
        "ts" => "js",
        "cxx" | "cc" | "c++" => "cpp",
        "cs" => "C#",
        "kt" => "java",
        "bash" | "shell" => "sh",
        _ => DIALECTS
            .iter()
            .find(|v| v.0.eq_ignore_ascii_case(name))
            .map_or(name, |v| v.1),
    };
    SYNTAXES
        .find_syntax_by_token(alias)
        .or_else(|| {
            SYNTAXES
                .syntaxes()
                .iter()
                .find(|s| s.name.eq_ignore_ascii_case(alias))
        })
        .or_else(|| match alias {
            "jsx" => SYNTAXES.find_syntax_by_extension("js"),
            "ini" => SYNTAXES.find_syntax_by_extension("yaml"),
            _ => None,
        })
}
fn classify(stack: &ScopeStack, word: &str, lua: bool) -> &'static str {
    for s in stack.as_slice().iter().rev() {
        let name = s.build_string();
        if name.starts_with("comment") || name.contains(".comment.") {
            return "comment";
        }
        if name.starts_with("string") || name.contains(".string.") {
            return "string";
        }
        if name.starts_with("constant.numeric") {
            return "decimal";
        }
        if name.starts_with("keyword.operator") {
            return "operator";
        }
        if name.starts_with("keyword.control") {
            return if lua && matches!(word, "local" | "function" | "end") {
                "keyword"
            } else {
                "control_flow"
            };
        }
        if name.starts_with("keyword")
            || name.starts_with("storage")
            || name.starts_with("constant.language")
        {
            return "keyword";
        }
        if name.starts_with("entity.name.function")
            || name.starts_with("support.function")
            || name.contains("function-call")
        {
            return "function";
        }
        if name.starts_with("variable") || name.starts_with("entity.other.attribute") {
            return "variable";
        }
        if name.starts_with("punctuation") {
            return "operator";
        }
    }
    if lua && matches!(word, "local" | "function" | "false" | "true" | "nil") {
        return "keyword";
    }
    "normal"
}
pub(super) fn call(l: &Stack<'_>, op: &str) -> Result<i32> {
    match op {
        "code_languages" => {
            let mut names = BTreeSet::new();
            for s in SYNTAXES.syntaxes() {
                if !s.hidden {
                    names.insert(s.name.as_str());
                }
            }
            for &(name, _) in DIALECTS {
                if grammar(name).is_some() {
                    names.insert(name);
                }
            }
            names.insert("text");
            l.push_json(&json!(names))?;
            return Ok(1);
        }
        "code_themes" => {
            l.push_json(&json!(
                THEMES.as_object().unwrap().keys().collect::<Vec<_>>()
            ))?;
            return Ok(1);
        }
        _ => {}
    }
    if l.kind(1) != STRING {
        return Err("Code must be a string".into());
    }
    let text = l.utf8(1)?.replace("\r\n", "\n");
    l.options(2)?;
    let opt = |k, default: &str| -> Result<String> {
        l.get(2, k)?;
        let s = match l.kind(-1) {
            NIL => default.into(),
            STRING => l.utf8(-1)?.to_string(),
            _ => return Err("Code option must be a string".into()),
        };
        l.pop(1);
        Ok(s)
    };
    let lang = opt(c"language", "lua")?;
    let theme = opt(c"theme", "dark")?;
    let tab = l.field_number(2, c"tab_size", 2.)?;
    if !(1.0..=16.).contains(&tab) || tab.fract() != 0. {
        return Err("tab_size must be an integer from 1 through 16".into());
    }
    let def = grammar(lang.trim()).ok_or_else(|| format!("Unknown code language: {lang}"))?;
    let plain = def.name == "Plain Text";
    let language = if plain {
        "text"
    } else {
        DIALECTS
            .iter()
            .find(|p| p.0.eq_ignore_ascii_case(&lang))
            .map_or(def.name.as_str(), |p| p.0)
    };
    let selected = match theme.to_ascii_lowercase().as_str() {
        "dark" => "Breeze Dark",
        "light" => "Breeze Light",
        _ => theme.as_str(),
    };
    let (theme, colors) = THEMES
        .as_object()
        .unwrap()
        .iter()
        .find(|(k, _)| k.eq_ignore_ascii_case(selected))
        .ok_or_else(|| format!("Unknown code theme: {theme}"))?;
    let mut parser = ParseState::new(def);
    let mut scopes = ScopeStack::new();
    let mut lines = vec![];
    for line in text.split('\n') {
        let mut tokens = vec![];
        let mut html = String::new();
        let mut start = 0;
        let ops = parser
            .parse_line(line, &SYNTAXES)
            .map_err(|e| e.to_string())?;
        for (end, change) in ops
            .iter()
            .map(|(end, op)| (*end, Some(op)))
            .chain(std::iter::once((line.len(), None)))
        {
            if end > start {
                let raw = &line[start..end];
                let style = if plain {
                    "normal"
                } else {
                    classify(&scopes, raw, language == "Lua")
                };
                let color = colors[style]
                    .as_str()
                    .or_else(|| colors["normal"].as_str())
                    .unwrap_or("#ffffff");
                let bold = matches!(style, "keyword" | "control_flow");
                let escaped = raw
                    .replace('&', "&amp;")
                    .replace('<', "&lt;")
                    .replace('>', "&gt;")
                    .replace('"', "&quot;")
                    .replace('\t', &" ".repeat(tab as usize))
                    .replace(' ', "&#160;");
                let decorated = if bold {
                    format!("<b>{escaped}</b>")
                } else {
                    escaped
                };
                html.push_str(&format!(
                    "<span><font color=\"{color}\">{decorated}</font></span>"
                ));
                tokens.push(
                    json!({"text":raw,"type":style,"color":color,"offset":start,"length":end-start,
                    "bold":bold,"italic":false,"underline":false,"strike":false}),
                );
            }
            start = end;
            if let Some(change) = change {
                scopes.apply(change).map_err(|e| e.to_string())?
            }
        }
        if html.is_empty() {
            html.push_str("&#160;")
        }
        lines.push(json!({"text":line,"tokens":tokens,"html":html}));
    }
    l.push_json(&json!({"language":language,"theme":theme,"foreground":colors["normal"],"background":colors["background"],"lines":lines}))?;
    Ok(1)
}
