//! End-to-end engine checks. Exercise the same Lua, scene preparation and
//! drawing paths as the applications. Device tests are opt-in on headless CI.
use crate::{
    lua::Session,
    paint::{Backend, Raster, Renderer, unpack},
    scene::{Layers, Scene},
};
use serde_json::{Value as Json, json};
use std::path::{Path, PathBuf};

mod filters;
mod fixtures;

type Result<T = ()> = std::result::Result<T, String>;

fn root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../tests/fixtures")
        .canonicalize()
        .unwrap()
}
fn fixture(name: &str) -> PathBuf {
    root().join("lua").join(format!("{name}.lua"))
}
fn props(case: &Json) -> Json {
    case.get("props").cloned().unwrap_or_else(|| json!({}))
}
fn frames(case: &Json) -> impl Iterator<Item = f64> + '_ {
    case["frames"]
        .as_array()
        .unwrap()
        .iter()
        .map(|v| v.as_f64().unwrap())
}
struct Composition {
    session: Session,
    _media: Option<tempfile::TempDir>,
    scene: Scene,
    renderer: Renderer,
    w: u32,
    h: u32,
    fps: f64,
}
impl Composition {
    fn new(name: &str, case: &Json, backend: Backend) -> Result<Self> {
        let w = case["width"].as_u64().unwrap_or(1920) as u32;
        let h = case["height"].as_u64().unwrap_or(1080) as u32;
        let fps = case["fps"].as_f64().unwrap_or(60.);
        let mut properties = props(case);
        let media = if matches!(name, "advanced_components" | "advanced_components_render") {
            let dir = tempfile::tempdir().unwrap();
            let path = dir.path().join("frames.mp4");
            make_video(&path);
            properties["video"] = json!(path);
            Some(dir)
        } else {
            None
        };
        let session = Session::load(&fixture(name), properties, w as i32, h as i32, fps)?;
        let mut renderer = Renderer::new(backend);
        renderer.transparent = true;
        Ok(Self {
            session,
            _media: media,
            scene: Scene::default(),
            renderer,
            w,
            h,
            fps,
        })
    }
    fn layers(&mut self, n: f64) -> Result<Layers> {
        self.scene.update(&mut self.session, n)?;
        let (layers, _) = self.scene.prepare()?;
        Ok(layers)
    }
    fn frame(&mut self, n: f64) -> Result<Raster> {
        let layers = self.layers(n)?;
        self.renderer
            .render(&self.scene, &layers, self.w, self.h, 100., self.fps)
    }
}

fn pixel(frame: &Raster, x: u32, y: u32) -> [u8; 4] {
    unpack(frame.pixels()[(y * frame.w + x) as usize])
}
fn different(a: &Raster, b: &Raster) -> usize {
    assert_eq!((a.w, a.h), (b.w, b.h));
    a.pixels()
        .iter()
        .zip(b.pixels())
        .filter(|(a, b)| a != b)
        .count()
}
fn error(a: &Raster, b: &Raster) -> f64 {
    assert_eq!((a.w, a.h), (b.w, b.h));
    a.bytes()
        .iter()
        .zip(b.bytes())
        .map(|(a, b)| a.abs_diff(*b) as f64)
        .sum::<f64>()
        / a.bytes().len() as f64
}

mod protocol;

fn make_video(path: &Path) {
    let result = std::process::Command::new("ffmpeg")
        .args([
            "-nostdin",
            "-v",
            "error",
            "-f",
            "lavfi",
            "-i",
            "color=c=red:s=128x96:r=10:d=1",
            "-f",
            "lavfi",
            "-i",
            "color=c=blue:s=128x96:r=10:d=1",
            "-filter_complex",
            "[0:v][1:v]concat=n=2:v=1:a=0",
            "-threads",
            "1",
            "-c:v",
            "libopenh264",
            "-pix_fmt",
            "yuv420p",
        ])
        .arg(path)
        .output()
        .unwrap();
    assert!(
        result.status.success(),
        "{}",
        String::from_utf8_lossy(&result.stderr)
    )
}

mod gpu;
mod raster;
mod world;
