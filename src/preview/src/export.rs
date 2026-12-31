use crate::{
    backend::{Options, Process, command},
    desktop,
};
use layercake_engine::export::{Codec, Fps, Output, Request};
use serde_json::Value;
use std::{collections::VecDeque, path::Path, time::Instant};
use std::{
    io::{BufRead, BufReader},
    path::PathBuf,
    process::Stdio,
    sync::mpsc::{Receiver, channel},
    thread,
};

mod dialog;

fn destination(file: &Path, format: &str) -> PathBuf {
    let base = file.file_stem().unwrap().to_string_lossy();
    let stem = base.strip_suffix(".motion").unwrap_or(&base);
    let suffix = match format {
        "h264" | "h265" => ".mp4",
        "prores" => ".mov",
        "vp9" => ".webm",
        "frames" => "-frames",
        other => &format!(".{other}"),
    };
    file.with_file_name(format!("{stem}{suffix}"))
}
fn frames(path: &Path) -> usize {
    path.read_dir()
        .into_iter()
        .flatten()
        .flatten()
        .filter(|e| {
            let name = e.file_name();
            let s = name.to_string_lossy();
            s.starts_with("frame-")
                && (s.ends_with(".png") || s.ends_with(".jpg"))
                && e.metadata().is_ok_and(|m| m.is_file() && m.len() > 0)
        })
        .count()
}
struct ResultPath {
    path: PathBuf,
    format: &'static str,
}

struct Job {
    process: Process,
    output: Receiver<String>,
    result: ResultPath,
    expected: usize,
    stage: String,
    since: Instant,
    log: VecDeque<String>,
}
pub struct Export {
    format: &'static str,
    path: String,
    start: u32,
    end: u32,
    scale: u32,
    workers: u32,
    custom_workers: bool,
    software: bool,
    transparent: bool,
    blur: bool,
    samples: u32,
    shutter: u32,
    mbps: f64,
    pub open: bool,
    advanced: bool,
    custom: bool,
    completed: Option<ResultPath>,
    job: Option<Job>,
    pub status: String,
    progress: f32,
    confirm: Option<PathBuf>,
    opening: Option<Receiver<std::io::Result<()>>>,
}

fn reveal(path: &Path) -> Receiver<std::io::Result<()>> {
    let (tx, rx) = channel();
    let path = path.to_owned();
    thread::spawn(move || {
        let _ = tx.send(desktop::open(&path));
    });
    rx
}

impl Export {
    pub fn new(opts: &Options) -> Self {
        Self {
            format: "h264",
            path: destination(&opts.file, "h264").display().to_string(),
            open: false,
            advanced: true,
            custom: false,
            completed: None,
            start: 0,
            end: opts.duration - 1,
            scale: 100,
            workers: 0,
            custom_workers: false,
            software: false,
            transparent: false,
            blur: false,
            samples: 8,
            shutter: 180,
            mbps: 0.,
            job: None,
            status: String::new(),
            progress: 0.,
            confirm: None,
            opening: None,
        }
    }
    pub fn running(&self) -> bool {
        self.job.is_some()
    }
    pub fn duration_changed(&mut self, old: u32, new: u32) {
        self.end = if self.end == old - 1 {
            new - 1
        } else {
            self.end.min(new - 1)
        };
        self.start = self.start.min(self.end);
    }
    fn suffix(&self) -> &str {
        match self.format {
            "h264" | "h265" => "mp4",
            "vp9" => "webm",
            "prores" => "mov",
            x => x,
        }
    }
    fn audio(&self) -> bool {
        matches!(self.format, "mp3" | "wav" | "m4a" | "flac" | "opus")
    }
    fn bitrate(&self) -> bool {
        self.format
            .parse::<Codec>()
            .is_ok_and(Codec::supports_bitrate)
    }
    fn request(&self, o: &Options, resources: &Value, path: &Path) -> Result<Request, String> {
        if self.bitrate() && self.mbps != 0. && !(0.001..=1000.).contains(&self.mbps) {
            return Err("Bitrate must be 0.001–1000 Mbps or Auto".into());
        }
        let target = path.display().to_string();
        let audio = self.audio();
        let mut request = Request {
            lua: Some(o.file.display().to_string()),
            props: Some(o.props.to_string()),
            width: o.width,
            height: o.height,
            fps: Fps {
                num: o.fps as i32,
                den: 1,
            },
            duration: Some(o.duration),
            first: self.start as i64,
            last: Some(self.end as i64),
            backend: o.backend.clone(),
            workers: (self.workers != 0).then_some(self.workers),
            output: if audio {
                Output::Audio(target.clone())
            } else if self.format == "frames" {
                Output::Frames
            } else {
                Output::Video(target.clone())
            },
            directory: (self.format == "frames").then_some(target),
            codec: if audio || self.format == "frames" {
                Codec::H264
            } else {
                self.format.parse()?
            },
            scale: if audio { 100 } else { self.scale },
            encoder: if self.software || self.transparent || !self.bitrate() {
                "none"
            } else {
                "auto"
            }
            .into(),
            transparent: self.transparent && !audio,
            samples: (self.blur && !audio).then_some(self.samples),
            shutter: self.shutter as f64,
            bitrate: (self.bitrate() && self.mbps > 0.).then(|| (self.mbps * 1e6).round() as i32),
            ..Default::default()
        };
        for r in resources.as_array().into_iter().flatten() {
            let path = r["path"].as_str().unwrap_or_default();
            if matches!(r["status"].as_str(), Some("Missing" | "Remote")) {
                return Err(format!("Resolve resource: {path}"));
            }
            if r["status"] != "Ready" {
                continue;
            }
            match r["kind"].as_str() {
                Some("image") => request.images.push(path.into()),
                Some("video") => request.videos.push(path.into()),
                Some("shader") => request.shaders.push(path.into()),
                Some("font") if request.font.is_none() => request.font = Some(path.into()),
                _ => {}
            }
        }
        request.validate()?;
        Ok(request)
    }
    fn start(
        &mut self,
        o: &Options,
        resources: &Value,
        replace: Option<&Path>,
    ) -> Result<(), String> {
        if self.running() {
            return Err("Export already running".into());
        }
        self.confirm = None;
        if self.start > self.end || self.end >= o.duration {
            return Err("Invalid frame range".into());
        }
        let dir = o.file.parent().unwrap();
        if self.path.trim().is_empty() {
            return Err("Choose an output path first.".into());
        }
        let path = dir.join(self.path.trim());
        if self.format == "frames" {
            if path.exists()
                && path
                    .read_dir()
                    .map_or(true, |mut iter| iter.next().is_some())
            {
                return Err("Choose a new or empty directory for the image sequence.".into());
            }
        } else if !path
            .extension()
            .is_some_and(|v| v.eq_ignore_ascii_case(std::ffi::OsStr::new(self.suffix())))
        {
            return Err(format!(
                "The selected format requires a .{} output path.",
                self.suffix()
            ));
        }
        let request = self.request(o, resources, &path)?;
        // Only the exact file named in the confirmation prompt can be replaced.
        if self.format != "frames" && path.exists() && replace != Some(&path) {
            self.confirm = Some(path);
            return Ok(());
        }
        let mut c = command(&o.renderer);
        c.current_dir(dir)
            .env("LAYERCAKE_EXPORT_PROGRESS", "1")
            .args(request.arguments());
        let mut child = Process(
            c.stdout(Stdio::piped())
                .stderr(Stdio::piped())
                .spawn()
                .map_err(|e| e.to_string())?,
        );
        let (tx, output) = channel();
        for pipe in [
            Box::new(child.0.stdout.take().unwrap()) as Box<dyn std::io::Read + Send>,
            Box::new(child.0.stderr.take().unwrap()),
        ] {
            let tx = tx.clone();
            thread::spawn(move || {
                for line in BufReader::new(pipe).lines().map_while(Result::ok) {
                    if tx.send(line).is_err() {
                        break;
                    }
                }
            });
        }
        self.completed = None;
        self.progress = -1.;
        self.status = if self.audio() {
            "Mixing and encoding audio…".into()
        } else {
            format!("Rendering frames 0 / {}…", self.end - self.start + 1)
        };
        self.job = Some(Job {
            process: child,
            output,
            result: ResultPath {
                path,
                format: self.format,
            },
            expected: (self.end - self.start + 1) as usize,
            stage: String::new(),
            since: Instant::now(),
            log: VecDeque::new(),
        });
        Ok(())
    }
    pub fn poll(&mut self) {
        let Some(job) = &mut self.job else { return };
        let status = job.process.0.try_wait();
        for line in job.output.try_iter() {
            if let Some(values) = line.strip_prefix("LAYERCAKE_PROGRESS ") {
                let mut parts = values
                    .split_whitespace()
                    .filter_map(|s| s.parse::<u32>().ok());
                if let (Some(n), Some(total)) = (parts.next(), parts.next())
                    && total > 0
                    && n <= total
                {
                    self.progress = (n as f32 / total as f32).min(0.99);
                    self.status = if n == total && job.result.format != "frames" {
                        "Finalizing video…".into()
                    } else {
                        format!("Rendering frames {n} / {total}…")
                    };
                }
            } else if let Some(data) = line.strip_prefix("LAYERCAKE_EXPORT_STAGE ")
                && let Ok(v) = serde_json::from_str::<Value>(data)
                && let (Some(stage), Some(n)) = (v["stage"].as_str(), v["percent"].as_i64())
                && !stage.is_empty()
                && (-1..=100).contains(&n)
            {
                if job.stage != stage {
                    job.stage = stage.into();
                    job.since = Instant::now();
                }
                self.progress = n as f32 / 100.;
            } else if !line.is_empty() {
                if job.log.len() == 30 {
                    job.log.pop_front();
                }
                job.log.push_back(line.chars().take(600).collect());
            }
        }
        if !job.stage.is_empty() {
            let elapsed = job.since.elapsed().as_secs();
            self.status = if self.progress < 0. {
                format!("{}… · {elapsed}s", job.stage)
            } else {
                format!("{}… · {:.0}% · {elapsed}s", job.stage, self.progress * 100.)
            };
        }
        if matches!(status, Ok(None)) {
            return;
        }
        let job = self.job.take().unwrap();
        let valid = if job.result.format == "frames" {
            frames(&job.result.path) >= job.expected
        } else {
            job.result
                .path
                .metadata()
                .is_ok_and(|m| m.is_file() && m.len() > 0)
        };
        if matches!(status, Ok(Some(s)) if s.success()) && valid {
            self.progress = 1.;
            self.status = "Export complete".into();
            self.completed = Some(job.result);
        } else {
            let detail = job.log.into_iter().collect::<Vec<_>>().join("\n");
            self.status = format!("Export failed · {}\n{detail}", job.result.path.display());
        }
    }
    fn cancel(&mut self) {
        self.job = None;
        self.status = "Export canceled.".into();
        self.progress = 0.;
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use eframe::egui;

    fn fixture() -> (tempfile::TempDir, Options, Export) {
        let dir = tempfile::tempdir().unwrap();
        let file = dir.path().join("test.motion.lua");
        std::fs::write(&file, "").unwrap();
        let opts = Options::parse([file.display().to_string()].into_iter())
            .unwrap()
            .unwrap();
        let export = Export::new(&opts);
        (dir, opts, export)
    }

    #[test]
    fn only_image_sequences_request_rendered_frame_files() {
        let (_dir, opts, mut export) = fixture();
        for format in ["gif", "frames", "h264", "wav"] {
            export.format = format;
            let output = destination(&opts.file, format);
            let request = export.request(&opts, &Value::Null, &output).unwrap();
            let args = request.arguments();
            assert_eq!(args.iter().any(|a| a == "--frames-dir"), format == "frames");
            if format == "gif" {
                assert_eq!(request.codec, Codec::Gif);
                assert_eq!(request.output, Output::Video(output.display().to_string()));
            }
        }
    }

    #[test]
    fn replacement_is_limited_to_the_reviewed_file() {
        let (dir, opts, mut export) = fixture();
        let first = dir.path().join("test.mp4");
        let second = dir.path().join("second.mp4");
        for path in [&first, &second] {
            std::fs::write(path, b"original").unwrap();
        }
        export.start(&opts, &Value::Null, None).unwrap();
        assert_eq!(export.confirm.as_ref(), Some(&first));
        assert!(!export.running());
        export.path = "second.mp4".into();
        export.start(&opts, &Value::Null, Some(&first)).unwrap();
        assert_eq!(export.confirm.as_ref(), Some(&second));
        assert!(!export.running());
        for path in [first, second] {
            assert_eq!(std::fs::read(path).unwrap(), b"original");
        }
    }

    #[test]
    #[ignore = "requires the native worker and Lua host"]
    fn review_dialog_and_replacement_prompt() {
        let mut screen = crate::ui_tests::Window::new();
        let output = screen.dir.path().join("Interactive.mp4");
        std::fs::write(&output, b"original").unwrap();
        screen.click("Export…");
        screen.wait(|app| app.export.open && !app.session.rendering && !app.recapture);
        for text in [
            "Export Review",
            "960 × 540 px",
            "Range (frames)",
            "Automatic hardware encoder",
            "Video bitrate",
            "Shutter angle",
            "Ready to export.",
        ] {
            assert!(screen.label(text).is_some(), "{text}");
        }
        let footer = screen.label("Close").unwrap().center();
        screen.click("Additional export settings");
        assert!(screen.label("Shutter angle").is_none());
        assert_eq!(screen.label("Close").unwrap().center(), footer);
        screen.click("Additional export settings");
        screen.click("Enable global temporal motion blur");
        assert!(screen.app.export.blur);
        screen.click("H.264 video (.mp4)");
        screen.click("VP9 video (.webm)");
        screen.click("Preserve transparent background");
        assert!(screen.app.export.transparent);
        assert!(screen.app.export.path.ends_with("Interactive.webm"));
        screen.click("VP9 video (.webm)");
        screen.click("WAV audio (.wav)");
        assert!(!screen.app.export.transparent);
        assert!(screen.label("Resolution").is_none());
        assert!(screen.label("Additional export settings").is_none());
        screen.click("WAV audio (.wav)");
        screen.click("H.264 video (.mp4)");
        screen.click("Export");
        screen.draw(vec![]);
        assert!(screen.label("Replace existing file?").is_some());
        assert!(screen.label("Interactive.mp4").is_some());
        screen.click("Cancel");
        assert!(screen.app.export.open && !screen.app.export.running());
        assert!(screen.app.export.confirm.is_none());
        screen.size = egui::vec2(780., 520.);
        screen.click("Export");
        screen.draw(vec![]);
        screen.key(egui::Key::Escape);
        assert!(screen.app.export.open && screen.app.export.confirm.is_none());
        assert_eq!(std::fs::read(&output).unwrap(), b"original");
        screen.click("Close");
        assert!(!screen.app.export.open);
    }

    fn probe(path: &Path, format: &str) {
        let output = std::process::Command::new("ffprobe")
            .args([
                "-v",
                "error",
                "-show_entries",
                "stream=codec_name,width,height",
                "-of",
                "json",
            ])
            .arg(path)
            .output()
            .unwrap();
        assert!(
            output.status.success(),
            "{:?}",
            String::from_utf8_lossy(&output.stderr)
        );
        let info: Value = serde_json::from_slice(&output.stdout).unwrap();
        let streams = info["streams"].as_array().unwrap();
        let codec = match format {
            "wav" => "pcm_s16le",
            "m4a" => "aac",
            "h265" => "hevc",
            f => f,
        };
        let actual = streams
            .iter()
            .find(|s| {
                s["codec_name"] == codec
                    || (format == "wav"
                        && s["codec_name"]
                            .as_str()
                            .is_some_and(|v| v.starts_with("pcm_")))
            })
            .unwrap_or_else(|| panic!("{format} {info}"));
        if matches!(format, "h264" | "h265" | "prores" | "vp9" | "gif") {
            let (w, h) = if format == "h264" {
                (320, 180)
            } else {
                (160, 90)
            };
            assert_eq!(
                (actual["width"].as_u64(), actual["height"].as_u64()),
                (Some(w), Some(h)),
                "{format}"
            );
        }
        if format == "h264" {
            assert!(streams.iter().any(|s| s["codec_name"] == "aac"), "{info}");
        }
    }
    #[test]
    #[ignore = "requires Layercake backend executables and ffprobe"]
    fn native_export() {
        let dir = tempfile::tempdir().unwrap();
        let file = dir.path().join("export.lua");
        std::fs::write(
            &file,
            r#"return Layercake.composition{
            width=320, height=180, duration_in_frames=3,
            setup=function(scene)
                scene.sfx:click{0}
                scene:text{text='Export'}
            end
        }"#,
        )
        .unwrap();
        let o = Options::parse(
            [
                file.display().to_string(),
                "--backend".into(),
                "software".into(),
                "--duration".into(),
                "3".into(),
            ]
            .into_iter(),
        )
        .unwrap()
        .unwrap();
        // Let the real host override the CLI defaults before exporting.
        let ctx = egui::Context::default();
        let mut preview = crate::Preview::new(o, &ctx).unwrap();
        let start = Instant::now();
        while preview.texture.is_none() {
            preview.poll(&ctx);
            preview.dispatch();
            assert!(start.elapsed().as_secs() < 15, "{}", preview.error);
            thread::sleep(std::time::Duration::from_millis(15));
        }
        let o = preview.opts;
        let mut export = preview.export;
        assert_eq!((o.width, o.height, export.end), (320, 180, 2));
        export.workers = 1;
        export.software = true;
        export.start(&o, &Value::Null, None).unwrap();
        let start = std::time::Instant::now();
        while export.running() {
            assert!(start.elapsed().as_secs() < 25, "{}", export.status);
            export.poll();
            thread::sleep(std::time::Duration::from_millis(25));
        }
        assert_eq!(export.status, "Export complete");
        assert!(file.with_extension("mp4").metadata().unwrap().len() > 1000);
        probe(&file.with_extension("mp4"), "h264");
        export.start(&o, &Value::Null, None).unwrap();
        assert!(!export.running());
        assert_eq!(export.confirm.take(), Some(file.with_extension("mp4")));
        for format in [
            "frames", "gif", "wav", "flac", "mp3", "m4a", "opus", "vp9", "prores", "h265",
        ] {
            let path = destination(&dir.path().join(format!("{format}.motion.lua")), format);
            export.path = path.display().to_string();
            export.format = format;
            export.scale = 50;
            export.start(&o, &Value::Null, None).unwrap();
            let start = Instant::now();
            while export.running() {
                assert!(start.elapsed().as_secs() < 25, "{}", export.status);
                export.poll();
                thread::sleep(std::time::Duration::from_millis(20));
            }
            assert_eq!(export.status, "Export complete", "{format}");
            assert_eq!(export.completed.as_ref().unwrap().path, path);
            if format != "frames" {
                probe(&path, format);
            }
            if format == "frames" {
                assert_eq!(frames(&path), 3);
                assert!(export.start(&o, &Value::Null, None).is_err());
            }
        }
        export.path = dir.path().join("canceled.mp4").display().to_string();
        export.format = "h264";
        export.start(&o, &Value::Null, None).unwrap();
        assert!(export.completed.is_none());
        export.cancel();
        assert!(!export.running());
    }
}
