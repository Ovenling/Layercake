//! Normalize declared shaders, generated fields and ShaderToy fragments.
//! Validate the source before publishing its path to the renderer.
use super::*;
use crate::{gpu, paint::color, scene::value::Properties};
use regex::Regex;
use sha2::{Digest, Sha256};
use std::{
    collections::{HashMap, HashSet},
    fs,
    io::Read,
    sync::LazyLock,
};

pub(super) struct Shaders {
    root: PathBuf,
    temp: Option<tempfile::TempDir>,
    declared: HashMap<String, String>,
    compiled: HashMap<String, String>,
    files: HashMap<String, String>,
    pub watched: HashSet<PathBuf>,
    pub reads: usize,
}
impl Shaders {
    pub fn new(root: PathBuf) -> Self {
        Self {
            root,
            temp: None,
            declared: HashMap::new(),
            compiled: HashMap::new(),
            files: HashMap::new(),
            watched: HashSet::new(),
            reads: 0,
        }
    }
    pub fn begin_frame(&mut self) {
        self.files.clear();
        self.reads = 0;
    }
    fn compile(&mut self, src: &str, label: &str) -> Result<String> {
        let hash = format!("{:x}", Sha256::digest(src));
        if let Some(f) = self.compiled.get(&hash) {
            return Ok(f.clone());
        }
        gpu::spirv("fragment.frag", src).map_err(|e| format!("{label} compilation failed: {e}"))?;
        if self.temp.is_none() {
            self.temp = Some(
                tempfile::Builder::new()
                    .prefix("layercake-lua-host-")
                    .tempdir()
                    .map_err(|e| e.to_string())?,
            );
        }
        let dir = self.temp.as_ref().unwrap().path().join(&hash);
        fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
        let file = dir.join("fragment.frag");
        fs::write(&file, src).map_err(|e| e.to_string())?;
        let name = file.to_string_lossy().into_owned();
        self.compiled.insert(hash, name.clone());
        Ok(name)
    }
    pub fn declare(&mut self, declared: &Json) -> Result<()> {
        for name in declared
            .as_array()
            .into_iter()
            .flatten()
            .filter_map(Json::as_str)
        {
            let path = self.root.join(name);
            let src = gpu::shader_source(&path)?;
            let result = self.compile(&src, "Lua shader")?;
            self.watched.insert(path);
            self.declared.insert(name.to_owned(), result);
        }
        Ok(())
    }
    fn part(&mut self, spec: &Json, kind: &str) -> Result<String> {
        let Some(name) = spec[format!("{kind}_file")]
            .as_str()
            .filter(|s| !s.is_empty())
        else {
            return Ok(spec[kind].as_str().unwrap_or("").into());
        };
        if let Some(src) = self.files.get(name) {
            return Ok(src.clone());
        }
        let path = self.root.join(name);
        let mut buf = Vec::new();
        fs::File::open(&path)
            .and_then(|f| f.take(1048577).read_to_end(&mut buf))
            .map_err(|e| {
                format!(
                    "Could not read ShaderToy {kind} file {}: {e}",
                    path.display()
                )
            })?;
        if buf.len() > 1048576 {
            return Err(format!(
                "ShaderToy {kind} file is larger than 1 MiB: {}",
                path.display()
            ));
        }
        let src = String::from_utf8(buf).map_err(|_| {
            format!(
                "ShaderToy {kind} file is not valid UTF-8: {}",
                path.display()
            )
        })?;
        let src = src.trim_start_matches('\u{feff}').to_owned();
        self.watched.insert(path);
        self.reads += 1;
        if self.files.values().map(String::len).sum::<usize>() + src.len() <= 8 << 20 {
            self.files.insert(name.into(), src.clone());
        }
        Ok(src)
    }
    fn toy(&mut self, spec: &Json) -> Result<String> {
        static NAME: LazyLock<Regex> =
            LazyLock::new(|| Regex::new(r"^[A-Za-z_][A-Za-z0-9_]*$").unwrap());
        static MAIN: LazyLock<Regex> = LazyLock::new(|| Regex::new(r"\bmainImage\s*\(").unwrap());
        static VERSION: LazyLock<Regex> =
            LazyLock::new(|| Regex::new(r"(?m)^\s*#version\b").unwrap());
        let image = self.part(spec, "code")?;
        let common = self.part(spec, "common")?;
        let code = format!("{common}\n{image}");
        if !MAIN.is_match(&image) || code.len() > 1048576 || VERSION.is_match(&code) {
            return Err("ShaderToy Image code needs mainImage(), no #version line, and combined source under 1 MiB".into());
        }
        let mut fields = String::new();
        if let Some(types) = spec["parameter_types"].as_object() {
            if types.len() > 64 {
                return Err("ShaderToy supports at most 64 named uniforms".into());
            }
            for (key, value) in types {
                let ty = value.as_str().unwrap_or("");
                if !NAME.is_match(key) || !matches!(ty, "float" | "bool" | "vec2" | "vec3" | "vec4")
                {
                    return Err(format!("Invalid ShaderToy uniform declaration: {key}"));
                }
                fields.push_str(&format!("    {ty} {key};\n"));
            }
        }
        let src = include_str!("shadertoy.glsl")
            .replace("// USER_UNIFORMS", &fields)
            .replace("// USER_CODE", &code);
        self.compile(&src, "ShaderToy")
    }
    pub fn normalize(&mut self, props: &Properties) -> Result<Properties> {
        let mut output = props.clone();
        let Some(source) = props.get("source") else {
            return Ok(output);
        };
        if let Some(s) = source.text() {
            if let Some(name) = self.declared.get(s) {
                output.insert("source".into(), Value::String(name.as_str().into()));
            }
            return Ok(output);
        }
        let spec = source.json();
        let mut params = None;
        let path = match spec["__layercake_type"].as_str().unwrap_or("") {
            "builtin-shader" => {
                let name = spec["shader"].as_str().unwrap_or("");
                if !BUILTINS.contains(&name) {
                    return Err(format!("Unknown built-in shader: {name}"));
                }
                params = Some(spec["params"].as_object().cloned().unwrap_or_default());
                format!("layercake://shaders/{name}.frag")
            }
            "generated-graphics" => {
                let mut p = spec.as_object().cloned().unwrap_or_default();
                for key in ["__layercake_type", "generator", "ramp"] {
                    p.remove(key);
                }
                params = Some(p);
                self.compile(&generated(&spec)?, "Generated graphics shader")?
            }
            "shadertoy" => {
                let path = self.toy(&spec)?;
                let channels = spec["channels"]
                    .as_array()
                    .into_iter()
                    .flatten()
                    .map(|s| {
                        let s = s.as_str().unwrap_or("");
                        if s.is_empty() {
                            Value::String("".into())
                        } else {
                            Value::String(self.root.join(s).to_string_lossy().as_ref().into())
                        }
                    })
                    .collect();
                output.insert("shadertoy".into(), Value::Bool(true));
                output.insert("shadertoy-channels".into(), Value::Array(channels));
                path
            }
            _ => return Ok(output),
        };
        output.insert("source".into(), Value::String(path.into()));
        if let Some(mut p) = params {
            if let Some(o) = props.get("uniforms").and_then(Value::object) {
                for (key, v) in o {
                    p.insert(key.to_string(), v.json());
                }
            }
            output.insert("uniforms".into(), Value::from_json(&Json::Object(p)));
        }
        Ok(output)
    }
}

fn generated(spec: &Json) -> Result<String> {
    let generator = spec["generator"]
        .as_str()
        .unwrap_or_default()
        .replace('_', "-");
    let body = generator_body(&generator)
        .ok_or_else(|| format!("Unknown graphics generator: {generator}"))?;
    let mut ramp = String::new();
    let mut last = -1.;
    if let Some(stops) = spec["ramp"]["stops"].as_array() {
        for (i, stop) in stops.iter().enumerate() {
            let [r, g, b, a] = color::floats(
                stop["color"]
                    .as_str()
                    .and_then(color::parse)
                    .ok_or("Invalid ramp color")?,
            );
            let col = format!("vec4({r:?},{g:?},{b:?},{a:?})");
            let x = stop["stop"].as_f64().unwrap_or(0.);
            if x <= last {
                return Err("Ramp stops must increase".into());
            }
            if i == 0 {
                ramp = format!("vec4 c={col};")
            } else {
                ramp.push_str(&format!(
                    "c=mix(c,{col},clamp((v-{last:?})/{:?},0.,1.));",
                    x - last
                ));
            }
            last = x;
        }
    }
    ramp.push_str(if ramp.is_empty() {
        "return vec4(vec3(v),1.);"
    } else {
        "return c;"
    });
    Ok(include_str!("generated.glsl")
        .replace("/* RAMP */", &ramp)
        .replace("/* GENERATOR */", body))
}

const BUILTINS: &[&str] = &[
    "ink_weather",
    "aurora",
    "velvet_light",
    "silk_current",
    "dune_light",
    "prism_drift",
    "eclipse_halo",
    "chromatic_weave",
    "paper_fold",
    "porcelain_pulse",
    "pentagon_tunnel",
    "swirly_tunnel",
    "topographic_drift",
    "lava_lagoon",
    "orbiting_arcs",
    "synthwave",
    "alpine_glow",
    "moonlit_tide",
    "firefly_garden",
    "cloud_sea",
    "city_rain",
    "ribbon_canyon",
    "bauhaus_mobile",
    "star_nursery",
    "soap_bubbles",
    "light_tracks",
    "maple_grove",
    "snow_cabin",
    "boreal_night",
    "coral_reef",
    "wildflower_hills",
    "ringed_planet",
    "rose_window",
    "pendulum_wave",
    "dotted_wave",
    "truchet_paths",
    "wheat_field",
    "volcanic_island",
    "night_train",
    "clock_tower",
    "jellyfish_bloom",
    "spiral_galaxy",
    "solar_flares",
];
fn generator_body(name: &str) -> Option<&'static str> {
    Some(match name {
        "noise" => "v=noise(p+vec2(t*.23,-t*.17));",
        "dots" => "vec2 q=fract(p)-.5; v=1.-smoothstep(.22-aa,.22+aa,length(q));",
        "rings" => "float d=abs(fract(length(p))-.5); v=1.-smoothstep(.16-aa,.16+aa,d);",
        "checker" => "v=mod(floor(p.x)+floor(p.y),2.);",
        "stripes" => "v=smoothstep(.5-aa,.5+aa,fract(p.x));",
        "hex-grid" => {
            "vec2 cell=vec2(1.7320508,3.); vec2 a=mod(p,cell)-cell*.5; vec2 b=mod(p-cell*.5,cell)-cell*.5; vec2 q=dot(a,a)<dot(b,b)?a:b; float edge=.8660254-max(abs(q.x),dot(abs(q),vec2(.5,.8660254))); v=smoothstep(.035-aa,.035+aa,edge);"
        }
        "brick" => {
            "vec2 q=p/vec2(2.,1.); q.x+=mod(floor(q.y),2.)*.5; vec2 f=fract(q); vec2 d=min(f,1.-f)*vec2(2.,1.); v=smoothstep(.045-aa,.045+aa,min(d.x,d.y));"
        }
        "warped-rings" => {
            "vec2 q=p+strength*vec2(noise(p*.8),noise(p*.8+19.)); v=.5+.5*sin(length(q)*6.2831853);"
        }
        "flow-bands" => {
            "vec2 q=p+strength*3.*vec2(fbm(p*.5),fbm(p*.5+17.)); v=.5+.5*sin(q.x*6.2831853);"
        }
        "voronoi" => "v=clamp(voronoi(p),0.,1.);",
        "caustics" => {
            "float d=voronoi(p+vec2(noise(p+t),noise(p-t))); v=pow(1.-clamp(d,0.,1.),12.);"
        }
        "gradient" => "v=clamp((v_uv.x-.5)*cos(angle)+(v_uv.y-.5)*sin(angle)+.5+anim*.15,0.,1.);",
        _ => return None,
    })
}
