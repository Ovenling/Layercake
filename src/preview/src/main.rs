#![cfg_attr(all(windows, not(test)), windows_subsystem = "windows")]

mod audio;
mod backend;
mod controls;
mod decoder;
mod desktop;
mod export;
mod inputs;
mod inspector;
mod media;
mod playback;
mod style;
mod timeline;
#[cfg(test)]
mod ui_tests;
mod view;

use audio::Audio;
use backend::{Event, Options, Session};
use eframe::egui::{self, Context, TextureHandle, TextureOptions, ViewportCommand};
use export::Export;
use serde_json::{Value, json};
use std::sync::{
    Arc,
    atomic::{AtomicBool, Ordering},
};
use std::{
    path::{Path, PathBuf},
    time::{Duration, Instant},
};
use view::View;

struct Preview {
    opts: Options,
    session: Session,
    texture: Option<TextureHandle>,
    audio: Option<Audio>,
    export: Export,
    view: View,
    clock: Option<(Instant, u32)>,
    error: String,
    info: Value,
    inspector: Value,
    tools: inspector::Inspector,
    draft: Value,
    media: media::Media,
    editors: inputs::Editors,
    apply_at: Option<Instant>,
    submitted: Option<Value>,
    recapture: bool,
    failed: bool,
    capture_started: Option<Instant>,
    captured: Arc<AtomicBool>,
}

impl Preview {
    fn new(opts: Options, ctx: &Context) -> std::io::Result<Self> {
        let session = Session::start(&opts, ctx)?;
        ctx.send_viewport_cmd(ViewportCommand::Title(format!(
            "Layercake Preview — {}",
            opts.file.file_name().unwrap().to_string_lossy()
        )));
        Ok(Self {
            export: Export::new(&opts),
            draft: opts.props.clone(),
            media: media::Media::new(&opts.file),
            editors: Default::default(),
            apply_at: None,
            submitted: None,
            opts,
            session,
            texture: None,
            audio: None,
            view: View::default(),
            clock: None,
            error: String::new(),
            info: Value::Null,
            inspector: Value::Null,
            tools: Default::default(),
            recapture: false,
            failed: false,
            capture_started: None,
            captured: Arc::new(AtomicBool::new(false)),
        })
    }
    fn open(&mut self, path: PathBuf, ctx: &Context) {
        if self.export.running() {
            return;
        }
        let mut opts = self.opts.clone();
        match backend::composition(&path) {
            Ok(file) => {
                if file == self.opts.file {
                    return;
                }
                opts.file = file;
                opts.frame = 0;
                opts.props = json!({});
            }
            Err(e) => {
                self.error = e;
                return;
            }
        }
        match Self::new(opts, ctx) {
            Ok(mut next) => {
                next.view.scale = self.view.scale;
                next.captured = self.captured.clone();
                *self = next;
            }
            Err(e) => self.error = e.to_string(),
        }
    }
    fn reload(&mut self, ctx: &Context) {
        if self.failed {
            match Self::new(self.opts.clone(), ctx) {
                Ok(new) => *self = new,
                Err(e) => self.error = e.to_string(),
            }
        } else if !self.session.busy {
            self.session.send(json!({"type":"reload"}));
        }
    }
    fn sync(&mut self) {
        if let Some(audio) = &mut self.audio
            && let Err(e) = audio.sync(&self.opts, self.clock.is_some())
        {
            self.tools.note(&format!("Audio playback: {e}"));
        }
    }
    fn toggle(&mut self) {
        self.clock = if self.clock.is_none() {
            Some((Instant::now(), self.opts.frame))
        } else {
            None
        };
        self.sync();
    }
    fn seek(&mut self, n: i64) {
        self.opts.frame = n.clamp(0, self.opts.duration as i64 - 1) as u32;
        if self.clock.is_some() {
            self.clock = Some((Instant::now(), self.opts.frame));
        }
        self.sync();
    }
    fn host(&mut self, msg: Value) {
        let kind = msg["type"].as_str().unwrap_or_default();
        if matches!(kind, "starting" | "reloading") {
            return;
        }
        self.session.busy = false;
        if !matches!(kind, "frame" | "ready" | "reloaded" | "props") {
            let reason = msg["message"].as_str().unwrap_or("Unknown host message");
            self.error = match kind {
                "load-error" | "reload-error" if msg["preservingLastValidPreview"] == true => {
                    format!("Compilation failed — showing the last valid preview\n{reason}")
                }
                "load-error" | "reload-error" => format!("Compilation failed\n{reason}"),
                _ => reason.to_owned(),
            };
            self.opts.frame = self.session.delivered.min(self.opts.duration - 1);
            self.submitted = None;
            if self.clock.is_some() {
                self.toggle()
            }
            return;
        }
        let o = &mut self.opts;
        let meta = &msg["composition"];
        for (key, field) in [
            ("width", &mut o.width),
            ("height", &mut o.height),
            ("durationInFrames", &mut o.duration),
        ] {
            if let Some(n) = meta[key]
                .as_u64()
                .filter(|&n| n > 0 && n <= i32::MAX as u64)
            {
                if key == "durationInFrames" {
                    self.export.duration_changed(*field, n as u32);
                }
                *field = n as u32;
            }
        }
        o.frame = o.frame.min(o.duration - 1);
        self.session.delivered = msg["frame"].as_u64().unwrap_or(0) as u32;
        self.session.ready = true;
        if kind != "frame" {
            self.tools.note(&format!("{kind} · {}", o.file.display()));
            self.error.clear();
            if msg["inputProps"].is_object() {
                o.props = msg["inputProps"].clone();
            }
            let current = self.submitted.take().is_none_or(|sent| sent == self.draft);
            if kind == "ready" || (current && self.apply_at.is_none() && !self.editors.open()) {
                self.draft = o.props.clone();
            }
            if kind == "ready" || kind == "reloaded" {
                self.view.side = msg["inputs"].as_object().is_some_and(|m| !m.is_empty());
                self.media = media::Media::new(&o.file);
            }
            self.audio = match Audio::prepare(o) {
                Ok(a) => Some(a),
                Err(e) => {
                    self.error = e.to_string();
                    None
                }
            };
            self.inspector = Value::Null;
        }
        self.info = json!({
            "inputs":msg["inputs"], "markers":msg["markers"],
            "sections":msg["timelineSections"], "metrics":msg["metrics"]
        });
        self.session.pending.push(msg);
    }
    fn poll(&mut self, ctx: &Context) {
        while !self.failed
            && let Some(event) = self.session.next_event(&mut self.opts, ctx)
        {
            match event {
                Event::Initialized(result) => {
                    if let Err(reason) = result {
                        self.tools
                            .note(&format!("Using software rendering. {reason}"));
                    }
                }
                Event::Failed(e) => {
                    if self.error.is_empty() {
                        self.error = e
                    }
                    self.failed = true;
                    if self.clock.is_some() {
                        self.toggle()
                    }
                }
                Event::Host(msg) => self.host(msg),
                Event::Frame(mut head, image) => {
                    self.session.rendering = false;
                    if let Some(image) = image {
                        let limit = ctx.input(|i| i.max_texture_side);
                        if image.width() > limit || image.height() > limit {
                            self.error = format!(
                                "Frame exceeds the {limit}px texture limit. Reduce Preview resolution."
                            );
                            if self.clock.is_some() {
                                self.toggle();
                            }
                            continue;
                        }
                        if let Some(texture) = &mut self.texture {
                            texture.set(image, TextureOptions::LINEAR);
                        } else {
                            self.texture = Some(ctx.load_texture(
                                "composition",
                                image,
                                TextureOptions::LINEAR,
                            ));
                        }
                        self.tools.record(&head);
                        self.view.metrics = head["metrics"].take();
                        if head["layers"].is_array() {
                            self.inspector = head;
                        }
                    } else {
                        self.error = head["error"]
                            .as_str()
                            .unwrap_or("Render failed")
                            .to_string();
                        if self.clock.is_some() {
                            self.toggle();
                        }
                    }
                }
            }
        }
        if let Some((start, base)) = self.clock {
            let elapsed = start.elapsed().as_secs_f64();
            let n = base as u64 + (elapsed * self.opts.fps as f64) as u64;
            self.opts.frame = (n % self.opts.duration as u64) as u32;
            if n >= self.opts.duration as u64 {
                self.clock = Some((Instant::now(), self.opts.frame));
                self.sync();
            }
            ctx.request_repaint_after(Duration::from_secs_f64(0.5 / self.opts.fps as f64));
        }
        if let Some(audio) = &mut self.audio
            && let Some(message) = audio.playback_error()
        {
            self.tools.note(&message);
        }
        if let Some(audio) = &mut self.audio
            && audio.pending()
        {
            if let Err(e) = audio.poll(&self.opts, self.clock.is_some()) {
                self.error = e.to_string();
            }
            ctx.request_repaint_after(Duration::from_millis(40));
        }
        if self.export.running() {
            self.export.poll();
            if !self.export.running() {
                self.tools.note(&self.export.status);
            }
            ctx.request_repaint_after(Duration::from_millis(80));
        }
    }
    fn screenshot(&mut self, ctx: &Context) {
        let Some(path) = &self.opts.screenshot else {
            return;
        };
        if !self.error.is_empty() && self.texture.is_none() {
            eprintln!("{}", self.error);
            ctx.send_viewport_cmd(ViewportCommand::Close);
            return;
        }
        if let Some(image) = ctx.input(|i| {
            i.events.iter().find_map(|e| match e {
                egui::Event::Screenshot { image, .. } => Some(image.clone()),
                _ => None,
            })
        }) {
            match save_png(path, &image) {
                Err(e) => eprintln!("Screenshot: {e}"),
                Ok(()) => self.captured.store(true, Ordering::Relaxed),
            }
            ctx.send_viewport_cmd(ViewportCommand::Close);
            return;
        }
        if let Some(start) = self.capture_started {
            if start.elapsed() >= Duration::from_secs(30) {
                eprintln!("Timed out reading the Preview screenshot from the graphics device");
                ctx.send_viewport_cmd(ViewportCommand::Close);
                return;
            }
        } else if self.texture.is_some() && !self.media.pending() {
            ctx.send_viewport_cmd(ViewportCommand::Screenshot(Default::default()));
            self.capture_started = Some(Instant::now());
        }
        // wgpu completes an asynchronous map on a later submit. A still
        // canvas may receive no other events, so keep driving the event
        // loop until the readback arrives without submitting another copy.
        ctx.request_repaint_after(Duration::from_millis(if self.capture_started.is_some() {
            16
        } else {
            100
        }));
    }
}

fn save_png(path: &Path, image: &egui::ColorImage) -> Result<(), Box<dyn std::error::Error>> {
    let mut encoder = png::Encoder::new(
        std::fs::File::create(path)?,
        image.width() as u32,
        image.height() as u32,
    );
    encoder.set_color(png::ColorType::Rgba);
    encoder.set_depth(png::BitDepth::Eight);
    let mut writer = encoder.write_header()?;
    let pixels: Vec<_> = image.pixels.iter().flat_map(|p| p.to_array()).collect();
    writer.write_image_data(&pixels)?;
    writer.finish()?;
    Ok(())
}

impl eframe::App for Preview {
    fn update(&mut self, ctx: &Context, _: &mut eframe::Frame) {
        self.update_screen(ctx);
    }
}
impl Preview {
    fn update_screen(&mut self, ctx: &Context) {
        self.poll(ctx);
        self.tools.note(&self.error);
        let previous = self.draft.clone();
        self.interface(ctx);
        self.editors.show(ctx, &mut self.draft, &mut self.media);
        self.export.show(
            ctx,
            &self.opts,
            &self.inspector["resources"],
            self.session.ready
                && !self.failed
                && !self.session.rendering
                && !self.recapture
                && self.session.pending.is_empty()
                && !self.session.busy
                && self.apply_at.is_none()
                && self.opts.props == self.draft,
        );
        ovenling_ui::show_toast(ctx);
        self.media.finish();
        if self.draft != previous {
            self.apply_at = Some(Instant::now() + Duration::from_millis(250));
        }
        if let Some(due) = self.apply_at {
            if due > Instant::now() || self.media.pending() {
                ctx.request_repaint_after(Duration::from_millis(40));
            } else if self.session.ready
                && !self.session.busy
                && !self.export.running()
                && !self.editors.open()
            {
                self.apply_at = None;
                if let Some(e) =
                    inputs::validate(&self.info["inputs"], &self.draft, self.media.root())
                        .or_else(|| self.media.error())
                {
                    self.error = e;
                } else {
                    self.submitted = Some(self.draft.clone());
                    self.session
                        .send(json!({"type":"props","props":self.draft}));
                }
            }
        }
        self.dispatch();
        self.screenshot(ctx);
    }

    fn dispatch(&mut self) {
        if !self.failed {
            let inspect = self.view.tab == "Layers" || self.export.open || self.inspector.is_null();
            if !self.session.rendering && self.session.ready {
                self.session
                    .dispatch(&self.opts, self.view.scale, inspect, self.recapture);
                self.recapture = false;
            }
        }
    }
}
fn app_icon() -> egui::IconData {
    eframe::icon_data::from_png_bytes(include_bytes!(
        "../../../assets/icons/64x64/ing.ovenl.layercake.png"
    ))
    .expect("valid bundled Layercake icon")
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let Some(opts) = Options::parse(std::env::args().skip(1))? else {
        return Ok(());
    };
    let viewport = egui::ViewportBuilder::default()
        .with_app_id("ing.ovenl.layercake")
        .with_icon(app_icon())
        .with_inner_size([1487., 1058.])
        .with_min_inner_size([1000., 700.]);
    let capture = opts.screenshot.is_some();
    let captured = Arc::new(AtomicBool::new(false));
    let result = captured.clone();
    eframe::run_native(
        "Layercake Preview",
        eframe::NativeOptions {
            viewport,
            ..Default::default()
        },
        Box::new(move |cc| {
            style::theme(&cc.egui_ctx);
            let mut preview = Preview::new(opts, &cc.egui_ctx)?;
            preview.captured = result;
            Ok(Box::new(preview))
        }),
    )?;
    if capture && !captured.load(Ordering::Relaxed) {
        return Err("Preview screenshot failed".into());
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn options(file: &Path) -> Options {
        Options::parse(
            [
                file.display().to_string(),
                "--backend".into(),
                "software".into(),
                "--duration".into(),
                "60".into(),
            ]
            .into_iter(),
        )
        .unwrap()
        .unwrap()
    }

    #[test]
    fn invalid_options() {
        for (flag, value) in [
            ("--props", "[]"),
            ("--backend", "bad"),
            ("--fps", "0"),
            ("--frame", "-1"),
        ] {
            assert!(Options::parse([flag.into(), value.into()].into_iter()).is_err());
        }
    }

    fn wait(p: &mut Preview, ctx: &Context, done: impl Fn(&Preview) -> bool) {
        let start = Instant::now();
        loop {
            p.poll(ctx);
            p.dispatch();
            if done(p) {
                return;
            }
            assert!(
                !p.failed && start.elapsed() < Duration::from_secs(15),
                "timeout or worker failure: {}",
                p.error
            );
            std::thread::sleep(Duration::from_millis(10));
        }
    }
    #[test]
    #[ignore = "requires Layercake backend executables"]
    fn native_session() {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("preview.lua");
        let source = r##"local lc=Layercake
return lc.composition{width=320,height=180,inputs={shade=lc.inputs.color{default="#ff5500"}},
setup=function(scene,p)
  scene:rectangle{x=0,y=0,width=120,height=90,fill=p.shade}
  scene.sfx:click{.2}
end}"##;
        std::fs::write(&path, source).unwrap();
        let ctx = Context::default();
        let mut p = Preview::new(options(&path), &ctx).unwrap();
        wait(&mut p, &ctx, |p| {
            p.texture.is_some() && p.audio.as_ref().is_some_and(|a| !a.pending())
        });
        assert!(p.error.is_empty(), "{}", p.error);
        assert_eq!(p.texture.as_ref().unwrap().size(), [160, 90]);
        assert!(p.inspector["layers"].is_array());
        assert!(p.audio.as_ref().unwrap().cues.is_array());
        p.toggle();
        wait(&mut p, &ctx, |p| p.session.delivered >= 3);
        p.toggle();
        p.seek(45);
        p.seek(9);
        wait(&mut p, &ctx, |p| {
            p.session.delivered == 9 && !p.session.rendering
        });
        p.session
            .send(json!({"type":"props","props":{"shade":"#42abcd"}}));
        wait(&mut p, &ctx, |p| {
            p.opts.props["shade"] == "#42abcd" && !p.session.rendering
        });
        p.view.scale = 100;
        p.recapture = true;
        wait(&mut p, &ctx, |p| {
            p.texture.as_ref().unwrap().size() == [320, 180]
        });
        std::fs::write(&path, "invalid source!").unwrap();
        wait(&mut p, &ctx, |p| !p.error.is_empty());
        assert!(p.texture.is_some());
        std::fs::write(&path, source.replace("width=320", "width=240")).unwrap();
        wait(&mut p, &ctx, |p| {
            p.texture.as_ref().unwrap().size() == [240, 180]
        });
        assert!(p.error.is_empty(), "{}", p.error);
    }
}
