//! Translate the combined samplers in Layercake GLSL to Naga's separate
//! texture and sampler bindings. The public resource indices stay unchanged.
use naga::{
    ShaderStage,
    back::spv,
    front::glsl,
    valid::{Capabilities, ValidationFlags, Validator},
};
use regex::{Captures, Regex};
use std::sync::LazyLock;

pub(super) const SAMPLERS: u32 = 32;

fn split_samplers(source: &str) -> String {
    static SAMPLER: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(r"layout\s*\(([^)]*\bbinding\s*=\s*(\d+)[^)]*)\)\s*uniform\s+([ui]?)sampler2D\s+(\w+)\s*;").unwrap()
    });
    static PARAM: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"\b([ui]?)sampler2D\s+(\w+)\b").unwrap());
    static ALIAS: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(r"(?m)^[ \t]*#[ \t]*define[ \t]+(\w+)[ \t]+(\w+)[ \t]*(?://.*)?$").unwrap()
    });
    static SAMPLE: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"(\b(?:texture\w*|texelFetch\w*)\s*\(\s*)(\w+)\b").unwrap());

    let mut refs = std::collections::BTreeMap::new();
    let code = SAMPLER.replace_all(source, |c: &Captures| {
        let (layout, prefix, name) = (&c[1], &c[3], &c[4]);
        let binding = c[2].parse::<u32>().unwrap_or(u32::MAX).saturating_add(SAMPLERS);
        refs.insert(name.to_owned(), (prefix.to_owned(), name.to_owned()));
        format!("layout({layout}) uniform {prefix}texture2D lc_tex_{name};\nlayout(binding={binding}) uniform sampler lc_smp_{name};\n")
    });
    // Helper functions must pass both halves of a sampler on to callees.
    static FUNCTION: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(r"\b(\w+)\s*\(([^(){};]*\b[ui]?sampler2D\b[^(){};]*)\)\s*[;{]").unwrap()
    });
    let mut helpers = std::collections::BTreeSet::new();
    if PARAM.is_match(&code) {
        for signature in FUNCTION.captures_iter(&code) {
            for (i, arg) in signature[2].split(',').enumerate() {
                if PARAM.is_match(arg) {
                    helpers.insert((signature[1].to_owned(), i));
                }
            }
        }
    }
    let code = PARAM.replace_all(&code, |c: &Captures| {
        let (prefix, name) = (&c[1], &c[2]);
        refs.insert(name.to_owned(), (prefix.to_owned(), name.to_owned()));
        format!("{prefix}texture2D lc_tex_{name}, sampler lc_smp_{name}")
    });
    for alias in ALIAS.captures_iter(&code) {
        if let Some(target) = refs.get(&alias[2]).cloned() {
            refs.insert(alias[1].to_owned(), target);
        }
    }
    let code = SAMPLE.replace_all(&code, |c: &Captures| match refs.get(&c[2]) {
        Some((prefix, name)) => format!("{}{prefix}sampler2D(lc_tex_{name},lc_smp_{name})", &c[1]),
        None => c[0].to_owned(),
    });
    if helpers.is_empty() {
        return code.into_owned();
    }
    // Track nested calls so a local variable with the same spelling as a
    // sampler parameter in a different function stays untouched.
    static TOKEN: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"//[^\n]*|(?s:/\*.*?\*/)|\w+|\S").unwrap());
    let mut calls: Vec<(String, usize)> = Vec::new();
    let mut previous = String::new();
    let mut out = String::new();
    let mut last = 0;
    for token in TOKEN.find_iter(&code) {
        let text = token.as_str();
        match text {
            t if t.starts_with("//") || t.starts_with("/*") => continue,
            "(" => calls.push((previous.clone(), 0)),
            ")" => {
                calls.pop();
            }
            "," => {
                if let Some((_, pos)) = calls.last_mut() {
                    *pos += 1
                }
            }
            _ => {
                if matches!(previous.as_str(), "(" | ",")
                    && calls.last().is_some_and(|slot| helpers.contains(slot))
                    && let Some((_, name)) = refs.get(text)
                {
                    out.push_str(&code[last..token.start()]);
                    out.push_str(&format!("lc_tex_{name},lc_smp_{name}"));
                    last = token.end();
                }
            }
        }
        previous.clear();
        previous.push_str(text);
    }
    out.push_str(&code[last..]);
    out
}

// Vulkan represents a host-visible GLSL bool by a four-byte integer.
// Materialize that conversion explicitly for Naga, including ShaderToy's alias.
fn uniform_flags(code: String) -> String {
    if !code.contains("bool") {
        return code;
    }
    static BLOCK: LazyLock<Regex> =
        LazyLock::new(|| Regex::new(r"(?s)\buniform\s+\w+\s*\{([^{}]*)\}\s*(\w+)\s*;").unwrap());
    static FLAG: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"\bbool\s+(\w+)\s*;").unwrap());
    let mut flags = std::collections::BTreeSet::new();
    let lowered = BLOCK.replace_all(&code, |block: &Captures| {
        FLAG.replace_all(&block[0], |field: &Captures| {
            flags.insert((block[2].to_owned(), field[1].to_owned()));
            if &block[2] == "ubuf" && code.contains("#define iParams ubuf") {
                flags.insert(("iParams".into(), field[1].to_owned()));
            }
            format!("int {};", &field[1])
        })
        .into_owned()
    });
    if flags.is_empty() {
        return code;
    }
    static READ: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"\b(\w+)\s*\.\s*(\w+)\b").unwrap());
    READ.replace_all(&lowered, |c: &Captures| {
        if flags.contains(&(c[1].into(), c[2].into())) {
            format!("({} != 0)", &c[0])
        } else {
            c[0].to_owned()
        }
    })
    .into_owned()
}

pub(crate) fn spirv(name: &str, source: &str) -> Result<Vec<u32>, String> {
    let stage = if name.ends_with(".vert") {
        ShaderStage::Vertex
    } else if name.ends_with(".comp") {
        ShaderStage::Compute
    } else {
        ShaderStage::Fragment
    };
    let mut code = uniform_flags(split_samplers(source));
    if stage == ShaderStage::Compute {
        code = code.replace("coherent uniform", "uniform");
    }
    let exchange = matches!(
        name,
        "layercake://direct/money-poses.comp" | "layercake://direct/border-objects.comp"
    );
    let mut options = glsl::Options::from(stage);
    if exchange {
        options.defines.insert("LAYERCAKE_NAGA".into(), "1".into());
    }
    let mut module = if name == "layercake://direct/alpha-bounds.comp" {
        naga::front::wgsl::parse_str(include_str!("alpha-bounds.wgsl"))
            .map_err(|e| e.to_string())?
    } else {
        glsl::Frontend::default()
            .parse(&options, &code)
            .map_err(|e| e.emit_to_string(&code))?
    };
    if exchange {
        lower_exchange(&mut module)?;
    }
    let info = Validator::new(
        ValidationFlags::all() - ValidationFlags::CONTROL_FLOW_UNIFORMITY,
        Capabilities::all(),
    )
    .validate(&module)
    .map_err(|e| e.emit_to_string(&code))?;
    // Preserve GLSL's Vulkan clip coordinates and std140 field names.
    let opts = spv::Options {
        flags: spv::WriterFlags::DEBUG | spv::WriterFlags::LABEL_VARYINGS,
        ..Default::default()
    };
    spv::write_vec(&module, &info, &opts, None).map_err(|e| e.to_string())
}

// Both contour shaders insert into BinHeads using atomicExchange. Keep the
// placement math shared with OpenGL and lower only this missing GLSL builtin.
fn lower_exchange(module: &mut naga::Module) -> Result<(), String> {
    use naga::{Expression as E, Span, Statement as S, TypeInner as T};
    let span = Span::UNDEFINED;
    let (global, buffer) = module
        .global_variables
        .iter_mut()
        .find(|(_, v)| v.binding.as_ref().is_some_and(|b| b.binding == 7))
        .ok_or("Missing BinHeads")?;
    let T::Struct { members, .. } = &module.types[buffer.ty].inner else {
        return Err("Expected BinHeads block".into());
    };
    let array = members[0].ty;
    let mut ty = module.types[array].clone();
    let T::Array { ref mut base, .. } = ty.inner else {
        return Err("Expected heads array".into());
    };
    let scalar = *base;
    *base = module.types.insert(
        naga::Type {
            name: None,
            inner: T::Atomic(naga::Scalar::U32),
        },
        span,
    );
    let array = module.types.insert(ty, span);
    let mut block = module.types[buffer.ty].clone();
    if let T::Struct { members, .. } = &mut block.inner {
        members[0].ty = array;
    }
    buffer.ty = module.types.insert(block, span);
    let (_, f) = module
        .functions
        .iter_mut()
        .find(|(_, f)| f.name.as_deref() == Some("lc_exchange"))
        .ok_or("Missing exchange")?;
    f.local_variables.clear();
    f.named_expressions.clear();
    f.body = Default::default();
    let a = &mut f.expressions;
    a.clear();
    let index = a.append(E::FunctionArgument(0), span);
    let value = a.append(E::FunctionArgument(1), span);
    let block = a.append(E::GlobalVariable(global), span);
    let start = a.len();
    let base = a.append(
        E::AccessIndex {
            base: block,
            index: 0,
        },
        span,
    );
    let pointer = a.append(E::Access { base, index }, span);
    f.body.push(S::Emit(a.range_from(start)), span);
    let result = a.append(
        E::AtomicResult {
            ty: scalar,
            comparison: false,
        },
        span,
    );
    f.body.push(
        S::Atomic {
            pointer,
            fun: naga::AtomicFunction::Exchange { compare: None },
            value,
            result: Some(result),
        },
        span,
    );
    f.body.push(
        S::Return {
            value: Some(result),
        },
        span,
    );
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn samplers_pass_through_aliases_and_helpers() {
        let src = r#"#version 440
layout(binding = 1) uniform sampler2D iChannel0;
#define SOURCE iChannel0
layout(location=0) out vec4 color;
vec4 sampleAt(sampler2D t, vec2 p){return texture(t,p);}
void main(){float t=0.;color=sampleAt(SOURCE,vec2(t))+texture(SOURCE,vec2(0.));}"#;
        spirv("helper.frag", src).unwrap();
    }
    #[test]
    fn all_bundled_shaders_compile() {
        let mut failed = vec![];
        let mut visit = |name: &str, code: &str| {
            if let Err(e) =
                spirv(name, code).and_then(|w| super::super::reflect::layout(&w).map(|_| ()))
            {
                eprintln!("FAIL {name}: {e}");
                failed.push(name.to_owned());
            }
        };
        visit("fullscreen.vert", super::super::VERTEX);
        for (dir, src) in [
            ("shaders", "../shaders"),
            ("effects", "../effects"),
            ("direct", "../direct"),
            ("temporal", "../temporal"),
            ("world", "src/world"),
            ("render", "src/gpu"),
        ] {
            for f in std::fs::read_dir(std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join(src))
                .unwrap()
            {
                let file = f.unwrap().file_name().into_string().unwrap();
                if file.ends_with(".frag") || file.ends_with(".comp") {
                    let name = format!("layercake://{dir}/{file}");
                    let code = super::super::source(&name).unwrap();
                    visit(&name, &code)
                }
            }
        }
        assert!(failed.is_empty(), "{} shaders failed", failed.len());
    }
}
