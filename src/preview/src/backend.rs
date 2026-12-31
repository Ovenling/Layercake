use eframe::egui::{ColorImage, Context};
use serde_json::{Value, json};
use std::{
    io::{self, BufRead, BufReader, Write},
    path::{Path, PathBuf},
    process::{Child, Command, Stdio},
    sync::mpsc::{self, Receiver, Sender},
    thread,
    time::{Duration, Instant},
};

pub fn binary(name: &str) -> PathBuf {
    #[cfg(test)]
    if let Some(dir) = std::env::var_os("LAYERCAKE_TEST_BIN") {
        return PathBuf::from(dir)
            .join(format!("layercake-{name}{}", std::env::consts::EXE_SUFFIX));
    }
    std::env::current_exe()
        .expect("Preview executable")
        .with_file_name(format!("layercake-{name}{}", std::env::consts::EXE_SUFFIX))
}

pub fn command(path: impl AsRef<std::ffi::OsStr>) -> Command {
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        let mut child = Command::new(path);
        // CREATE_NO_WINDOW keeps the console workers invisible when launched
        // from the Windows GUI, without interfering with their pipes.
        child.creation_flags(0x08000000);
        child
    }
    #[cfg(not(windows))]
    Command::new(path)
}

pub fn render_worker() -> Command {
    command(binary("render-worker"))
}

#[derive(Clone)]
pub struct Options {
    pub file: PathBuf,
    pub width: u32,
    pub height: u32,
    pub fps: u32,
    pub duration: u32,
    pub frame: u32,
    pub props: Value,
    pub backend: String,
    auto_backend: bool,
    pub renderer: PathBuf,
    pub screenshot: Option<PathBuf>,
}

impl Options {
    pub fn parse(args: impl Iterator<Item = String>) -> Result<Option<Self>, String> {
        let mut opts = Self {
            file: PathBuf::new(),
            width: 1920,
            height: 1080,
            fps: 60,
            duration: 300,
            frame: 0,
            props: json!({}),
            backend: "vulkan".into(),
            auto_backend: cfg!(windows),
            renderer: binary("render"),
            screenshot: None,
        };
        let mut args = args.peekable();
        let mut choose = args.peek().is_none();
        while let Some(arg) = args.next() {
            match arg.as_str() {
                "-h" | "--help" | "--help-all" => {
                    println!(
                        "layercake-preview [composition.lua | --choose-composition] [--width N --height N --fps N --duration N --frame N --props JSON --backend vulkan|opengl|egl|software --renderer PATH --screenshot PNG]"
                    );
                    return Ok(None);
                }
                "-v" | "-V" | "--version" => {
                    println!(
                        "layercake-preview {}",
                        option_env!("LAYERCAKE_BUILD_VERSION").unwrap_or(env!("CARGO_PKG_VERSION"))
                    );
                    return Ok(None);
                }
                "--choose-composition" => {
                    choose = true;
                    continue;
                }
                a if !a.starts_with('-') && opts.file.as_os_str().is_empty() => {
                    opts.file = PathBuf::from(a);
                    continue;
                }
                _ => {}
            }
            let (arg, inline) = if arg.starts_with("--")
                && let Some((key, value)) = arg.split_once('=')
            {
                (key.to_string(), Some(value.to_string()))
            } else {
                (arg, None)
            };
            let value = inline
                .or_else(|| args.next())
                .ok_or_else(|| format!("Missing value for {arg}"))?;
            let number = || {
                value
                    .parse::<u32>()
                    .ok()
                    .filter(|v| *v > 0 && *v <= i32::MAX as u32)
                    .ok_or_else(|| format!("Expected positive integer for {arg}"))
            };
            match arg.as_str() {
                "--width" => opts.width = number()?,
                "--height" => opts.height = number()?,
                "--duration" => opts.duration = number()?,
                "--fps" => opts.fps = number()?,
                "--frame" => opts.frame = value.parse().map_err(|_| "Invalid frame")?,
                "--props" => {
                    opts.props = serde_json::from_str(&value).map_err(|e| e.to_string())?;
                    if !opts.props.is_object() {
                        return Err("Expected JSON object".into());
                    }
                }
                "--renderer" => {
                    opts.renderer = std::path::absolute(value).map_err(|e| e.to_string())?
                }
                "--screenshot" => opts.screenshot = Some(value.into()),
                "--backend"
                    if matches!(value.as_str(), "vulkan" | "software" | "opengl" | "egl") =>
                {
                    opts.backend = value;
                    opts.auto_backend = false;
                }
                _ => return Err(format!("Invalid option or value: {arg} {value}")),
            }
        }
        if choose && opts.file.as_os_str().is_empty() {
            let Some(path) = crate::desktop::dialog("lua") else {
                return Ok(None);
            };
            opts.file = path;
        }
        opts.file = composition(&opts.file)?;
        opts.frame = opts.frame.min(opts.duration - 1);
        Ok(Some(opts))
    }
    pub fn host(&self) -> Command {
        let mut c = command(binary("lua-host"));
        c.current_dir(self.file.parent().unwrap())
            .arg(&self.file)
            .args([
                "--width",
                &self.width.to_string(),
                "--height",
                &self.height.to_string(),
                "--fps",
                &self.fps.to_string(),
                "--frame",
                &self.frame.to_string(),
                "--props",
                &self.props.to_string(),
            ]);
        c
    }
}

pub fn composition(path: &Path) -> Result<PathBuf, String> {
    if !path.is_file() || path.extension().is_none_or(|s| s != "lua") {
        return Err("Choose an existing Lua composition".into());
    }
    std::path::absolute(path).map_err(|e| e.to_string())
}

pub struct Process(pub Child);
impl Drop for Process {
    fn drop(&mut self) {
        let _ = self.0.kill();
        let _ = self.0.wait();
    }
}

pub enum Event {
    Host(Value),
    Initialized(Result<(), String>),
    Frame(Value, Option<ColorImage>),
    Failed(String),
}

// JSON headers and binary payloads share one buffered reader. Never interpret
// newlines inside an image as a message boundary.
fn read_event(input: &mut impl BufRead, render: bool, buffers: &mut Buffers) -> io::Result<Event> {
    let mut line = String::new();
    if input.read_line(&mut line)? == 0 {
        return Err(io::Error::other("worker closed its output"));
    }
    let head: Value = serde_json::from_str(&line)?;
    if !render {
        return Ok(Event::Host(head));
    }
    if head["type"] == "initialized" {
        return Ok(Event::Initialized(match &head["error"] {
            Value::Null => Ok(()),
            Value::String(reason) => Err(reason.clone()),
            _ => return Err(io::Error::other("invalid graphics startup result")),
        }));
    }
    if head["error"].is_string() {
        return Ok(Event::Frame(head, None));
    }
    let image = if head["mapping"].is_string() {
        buffers.read(&head)?
    } else {
        read_image(input, &head)?
    };
    Ok(Event::Frame(head, Some(image)))
}

#[derive(Default)]
struct Buffers {
    slots: [Option<(String, memmap2::MmapRaw)>; 2],
    directory: Option<tempfile::TempDir>,
}
impl Buffers {
    fn setup(command: &mut Command) -> Self {
        command.env_remove("LAYERCAKE_FRAME_DIRECTORY");
        let mut buffers = Self::default();
        if std::env::var_os("LAYERCAKE_PREVIEW_PIPE").is_some() {
            return buffers;
        }
        let mut builder = tempfile::Builder::new();
        builder.prefix("layercake-");
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            builder.permissions(std::fs::Permissions::from_mode(0o700));
        }
        #[cfg(target_os = "linux")]
        let dir = builder.tempdir_in("/dev/shm");
        #[cfg(not(target_os = "linux"))]
        let dir = builder.tempdir();
        if let Ok(dir) = dir {
            command.env("LAYERCAKE_FRAME_DIRECTORY", dir.path());
            buffers.directory = Some(dir);
        }
        buffers
    }
    fn read(&mut self, head: &Value) -> io::Result<ColorImage> {
        let (dims, size) = dimensions(head)?;
        let invalid = || io::Error::other("invalid shared frame");
        let index = head["slot"]
            .as_u64()
            .filter(|i| *i < 2)
            .ok_or_else(invalid)? as usize;
        let name = head["mapping"]
            .as_str()
            .filter(|s| s.starts_with("frame-") && Path::new(s).file_name() == Some(s.as_ref()))
            .ok_or_else(invalid)?;
        let slot = &mut self.slots[index];
        if slot.as_ref().is_none_or(|(key, _)| key != name) {
            let file = std::fs::File::open(
                self.directory
                    .as_ref()
                    .ok_or_else(invalid)?
                    .path()
                    .join(name),
            )?;
            if file.metadata()?.len() != size as u64 {
                return Err(invalid());
            }
            *slot = Some((
                name.into(),
                memmap2::MmapOptions::new()
                    .len(size)
                    .map_raw_read_only(&file)?,
            ));
        }
        let map = &slot.as_ref().unwrap().1;
        if map.len() != size {
            return Err(invalid());
        }
        // SAFETY: the worker owns a fixed-length file in our private directory.
        // Its stdout header publishes a finished frame. No new render can be
        // dispatched until this copy has been delivered through Event::Frame.
        let pixels = unsafe { std::slice::from_raw_parts(map.as_ptr(), size) };
        Ok(ColorImage::from_rgba_premultiplied(dims, pixels))
    }
}
fn dimensions(head: &Value) -> io::Result<([usize; 2], usize)> {
    let w = head["width"].as_u64().unwrap_or_default();
    let h = head["height"].as_u64().unwrap_or_default();
    let size = w
        .checked_mul(h)
        .and_then(|n| n.checked_mul(4))
        .filter(|&s| s > 0 && s <= i32::MAX as u64 && Some(s) == head["bytes"].as_u64())
        .ok_or_else(|| io::Error::other("invalid worker frame dimensions"))?;
    Ok(([w as usize, h as usize], size as usize))
}
pub fn read_image(input: &mut impl BufRead, head: &Value) -> io::Result<ColorImage> {
    let (dims, size) = dimensions(head)?;
    let mut pixels = vec![0; size];
    input.read_exact(&mut pixels)?;
    Ok(ColorImage::from_rgba_premultiplied(dims, &pixels))
}

struct Worker {
    child: Process,
    commands: Sender<Value>,
    events: Receiver<Event>,
}

impl Drop for Worker {
    fn drop(&mut self) {
        // Allow the host to remove its shader directory and the renderer to
        // release its mappings. Process still kills and reaps a stuck child.
        if self.commands.send(json!({"type": "shutdown"})).is_err() {
            return;
        }
        let until = Instant::now() + Duration::from_millis(200);
        while Instant::now() < until && matches!(self.child.0.try_wait(), Ok(None)) {
            thread::sleep(Duration::from_millis(4));
        }
    }
}

impl Worker {
    fn renderer(ctx: &Context, initialize: bool) -> io::Result<Self> {
        let worker = Self::start(render_worker().arg("--render-stream"), true, ctx.clone())?;
        if initialize {
            worker
                .commands
                .send(json!({"type":"initialize", "backend":"vulkan"}))
                .map_err(|_| io::Error::other("Renderer stopped during startup"))?;
        }
        Ok(worker)
    }

    fn start(command: &mut Command, render: bool, ctx: Context) -> io::Result<Self> {
        // Replacing a blocked renderer also disconnects its event stream.
        // Its late exit must not invalidate a healthy replacement.
        let (events, inbox) = mpsc::channel();
        let mut buffers = if render {
            Buffers::setup(command)
        } else {
            Buffers::default()
        };
        let mut child = Process(
            command
                .stdin(Stdio::piped())
                .stdout(Stdio::piped())
                .spawn()?,
        );
        let mut stdin = child.0.stdin.take().unwrap();
        let mut output = BufReader::new(child.0.stdout.take().unwrap());
        let (commands, rx) = mpsc::channel::<Value>();
        thread::spawn(move || {
            for cmd in rx {
                if writeln!(stdin, "{cmd}").is_err() {
                    break;
                }
            }
        });
        thread::spawn(move || {
            loop {
                let event = read_event(&mut output, render, &mut buffers).unwrap_or_else(|e| {
                    Event::Failed(format!(
                        "{}: {e}",
                        if render { "Renderer" } else { "Lua host" }
                    ))
                });
                let done = matches!(event, Event::Failed(_));
                if events.send(event).is_err() {
                    break;
                }
                ctx.request_repaint();
                if done {
                    break;
                }
            }
        });
        Ok(Self {
            child,
            commands,
            events: inbox,
        })
    }
}

pub struct Session {
    // Stop rendering before the host releases the scene's shader files.
    render: Worker,
    host: Worker,
    startup: Option<DeviceStartup>,
    pub busy: bool,
    pub rendering: bool,
    pub ready: bool,
    pub pending: Vec<Value>,
    pub delivered: u32,
    pub selected: String,
}
struct DeviceStartup {
    deadline: Instant,
    retried: bool,
}

impl DeviceStartup {
    fn new(retried: bool) -> Self {
        Self {
            deadline: Instant::now() + Duration::from_secs(10),
            retried,
        }
    }
}

impl Session {
    pub fn start(opts: &Options, ctx: &Context) -> io::Result<Self> {
        // Probe in the actual renderer, without blocking egui or running Lua
        // twice. Only device initialization is timed, never a user's frame.
        let initialize = cfg!(windows) && opts.backend == "vulkan";
        let render = Worker::renderer(ctx, initialize)?;
        let host = Worker::start(&mut opts.host(), false, ctx.clone())?;
        Ok(Self {
            host,
            render,
            startup: initialize.then(|| DeviceStartup::new(false)),
            busy: true,
            rendering: initialize,
            ready: false,
            pending: vec![],
            delivered: opts.frame,
            selected: String::new(),
        })
    }

    pub fn next_event(&mut self, opts: &mut Options, ctx: &Context) -> Option<Event> {
        if let Some(start) = self.startup.take() {
            let failure = match self.render.events.try_recv() {
                Ok(Event::Initialized(Ok(()))) => {
                    self.rendering = false;
                    return Some(Event::Initialized(Ok(())));
                }
                Ok(Event::Initialized(Err(e)) | Event::Failed(e)) => e,
                Ok(_) => "Unexpected message during Vulkan initialization".into(),
                Err(mpsc::TryRecvError::Disconnected) => "Renderer stopped during startup".into(),
                Err(mpsc::TryRecvError::Empty) => {
                    let remaining = start.deadline.saturating_duration_since(Instant::now());
                    if !remaining.is_zero() {
                        ctx.request_repaint_after(remaining);
                        self.startup = Some(start);
                        return self.host.events.try_recv().ok();
                    }
                    if !start.retried {
                        match Worker::renderer(ctx, true) {
                            Ok(worker) => {
                                self.render = worker;
                                self.startup = Some(DeviceStartup::new(true));
                                ctx.request_repaint();
                                return self.host.events.try_recv().ok();
                            }
                            Err(e) => return Some(Event::Failed(e.to_string())),
                        }
                    }
                    "Timed out initializing Vulkan".into()
                }
            };
            self.rendering = false;
            if !opts.auto_backend {
                let _ = self.render.child.0.kill();
                return Some(Event::Failed(format!("{failure}. Try --backend software.")));
            }
            match Worker::renderer(ctx, false) {
                Ok(worker) => {
                    self.render = worker;
                    opts.backend = "software".into();
                    return Some(Event::Initialized(Err(failure)));
                }
                Err(e) => return Some(Event::Failed(e.to_string())),
            }
        }
        self.render
            .events
            .try_recv()
            .ok()
            .or_else(|| self.host.events.try_recv().ok())
    }
    pub fn send(&mut self, cmd: Value) {
        self.busy = self.host.commands.send(cmd).is_ok();
    }
    // Every Lua mutation must reach the retained scene, including deltas
    // from unsolicited file reloads arriving while a frame is in flight.
    pub fn dispatch(&mut self, opts: &Options, scale: u32, inspect: bool, refresh: bool) {
        if !self.ready || self.rendering {
            return;
        }
        if !self.pending.is_empty() || refresh {
            let messages = std::mem::take(&mut self.pending);
            let mut request = json!({
                "frame": self.delivered, "width": opts.width, "height": opts.height,
                "fps": opts.fps, "duration": opts.duration, "backend": opts.backend,
                "previewPercent": scale, "inspect": inspect, "selected":self.selected,
            });
            request["messages"] = Value::Array(messages);
            self.rendering = self.render.commands.send(request).is_ok();
        } else if !self.busy && self.delivered != opts.frame {
            self.send(json!({"type":"frame","frame":opts.frame}));
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn initialization_messages_do_not_consume_frame_pixels() {
        let mut stream = &b"{\"type\":\"initialized\",\"error\":null}\n{\"type\":\"initialized\",\"error\":\"driver\"}\n{\"width\":1,\"height\":1,\"bytes\":4}\n\x01\x02\x03\xff"[..];
        let mut buffers = Buffers::default();
        assert!(matches!(
            read_event(&mut stream, true, &mut buffers),
            Ok(Event::Initialized(Ok(())))
        ));
        assert!(
            matches!(read_event(&mut stream, true, &mut buffers), Ok(Event::Initialized(Err(e))) if e == "driver")
        );
        let Event::Frame(_, Some(image)) = read_event(&mut stream, true, &mut buffers).unwrap()
        else {
            panic!("missing frame")
        };
        assert_eq!(image.pixels[0].to_array(), [1, 2, 3, 255]);
    }

    #[test]
    #[ignore = "requires the native renderer and Lua host"]
    fn stalled_device_retries_without_losing_the_scene() {
        let file =
            Path::new(env!("CARGO_MANIFEST_DIR")).join("../../tests/fixtures/lua/auto_layout.lua");
        let mut opts =
            Options::parse([file.display().to_string(), "--backend=software".into()].into_iter())
                .unwrap()
                .unwrap();
        let ctx = Context::default();
        let mut session = Session::start(&opts, &ctx).unwrap();
        let Event::Host(ready) = session
            .host
            .events
            .recv_timeout(Duration::from_secs(20))
            .unwrap()
        else {
            panic!("host failed to start")
        };
        assert_eq!(ready["type"], "ready");
        session.pending.push(ready);
        session.ready = true;
        session.busy = false;
        let host = session.host.child.0.id();
        let render = session.render.child.0.id();

        // Leave the first device unanswered, with an already expired clock.
        // No real timeout or graphics hardware is required for this test.
        opts.backend = "vulkan".into();
        opts.auto_backend = true;
        session.rendering = true;
        let expired = |retried| DeviceStartup {
            deadline: Instant::now(),
            retried,
        };
        session.startup = Some(expired(false));
        session.dispatch(&opts, 25, false, false);
        assert!(session.next_event(&mut opts, &ctx).is_none());
        assert_ne!(session.render.child.0.id(), render);
        assert!(session.startup.as_ref().unwrap().retried);
        assert!(session.rendering);

        // Simulate another stuck attempt. Automatic selection can fall back
        // and render the original host message without re-evaluating the Lua.
        session.render = Worker::renderer(&ctx, false).unwrap();
        session.startup = Some(expired(true));
        assert!(matches!(
            session.next_event(&mut opts, &ctx),
            Some(Event::Initialized(Err(_)))
        ));
        assert_eq!(opts.backend, "software");
        assert_eq!(session.host.child.0.id(), host);
        assert_eq!(session.pending.len(), 1);
        session.dispatch(&opts, 25, false, false);
        let frame = session
            .render
            .events
            .recv_timeout(Duration::from_secs(20))
            .unwrap();
        assert!(matches!(frame, Event::Frame(_, Some(_))));

        // An explicit backend must never switch silently.
        opts.auto_backend = false;
        opts.backend = "vulkan".into();
        session.startup = Some(expired(true));
        assert!(
            matches!(session.next_event(&mut opts, &ctx),Some(Event::Failed(e)) if e.contains("Vulkan"))
        );
        assert_eq!(opts.backend, "vulkan");
    }
    #[test]
    fn binary_framing() {
        let mut stream =
            &b"{\"width\":1,\"height\":1,\"bytes\":4}\n\n\0\r\xff{\"error\":\"bad\"}\n"[..];
        let Event::Frame(_, Some(image)) =
            read_event(&mut stream, true, &mut Buffers::default()).unwrap()
        else {
            panic!()
        };
        assert_eq!(image.pixels[0].to_array(), [10, 0, 13, 255]);
        assert!(matches!(
            read_event(&mut stream, true, &mut Buffers::default()),
            Ok(Event::Frame(_, None))
        ));
    }
    #[test]
    fn reject_bad_frame() {
        for mut data in [
            &b"{\"width\":1,\"height\":1,\"bytes\":44}\n"[..],
            &b"{\"width\":1,\"height\":1,\"bytes\":4}\nabc"[..],
        ] {
            assert!(read_event(&mut data, true, &mut Buffers::default()).is_err());
        }
    }
}

#[cfg(test)]
mod transport_tests {
    use super::*;

    #[test]
    #[ignore = "requires the native Lua host"]
    fn closing_preview_releases_host_files() {
        let folder = tempfile::tempdir().unwrap();
        let file = Path::new(env!("CARGO_MANIFEST_DIR"))
            .join("../../tests/fixtures/lua/shadertoy_uniforms.lua");
        let opts =
            Options::parse([file.display().to_string(), "--backend=software".into()].into_iter())
                .unwrap()
                .unwrap();
        let mut host = opts.host();
        for key in ["TEMP", "TMP", "TMPDIR"] {
            host.env(key, folder.path());
        }
        let worker = Worker::start(&mut host, false, Context::default()).unwrap();
        let Event::Host(ready) = worker.events.recv_timeout(Duration::from_secs(20)).unwrap()
        else {
            panic!("host terminated before loading the scene");
        };
        assert_eq!(ready["type"], "ready", "{}", ready["message"]);
        let shader_dirs = || {
            folder
                .path()
                .read_dir()
                .unwrap()
                .flatten()
                .filter(|f| {
                    f.file_name()
                        .to_string_lossy()
                        .starts_with("layercake-lua-host-")
                })
                .count()
        };
        assert!(shader_dirs() > 0);
        drop(worker);
        assert_eq!(shader_dirs(), 0);
    }

    #[test]
    #[ignore = "requires the native worker and Lua host"]
    fn mapped_and_inline_pixels_match() {
        let path = Path::new(env!("CARGO_MANIFEST_DIR"))
            .join("../../tests/fixtures/lua/preview_canvas.lua");
        let o = Options::parse(
            [
                path.display().to_string(),
                "--backend".into(),
                "software".into(),
            ]
            .into_iter(),
        )
        .unwrap()
        .unwrap();
        let host = o.host().arg("--no-watch").output().unwrap();
        let msg: Value = serde_json::from_slice(&host.stdout).unwrap();
        assert_eq!(msg["type"], "ready");
        let mut commands = [render_worker(), render_worker()];
        let dir = tempfile::tempdir().unwrap();
        let mut buffers = Buffers {
            directory: Some(dir),
            ..Default::default()
        };
        commands[0].env(
            "LAYERCAKE_FRAME_DIRECTORY",
            buffers.directory.as_ref().unwrap().path(),
        );
        commands[1].env_remove("LAYERCAKE_FRAME_DIRECTORY");
        let mut workers = commands.map(|mut command| {
            let mut child = Process(
                command
                    .arg("--render-stream")
                    .stdin(Stdio::piped())
                    .stdout(Stdio::piped())
                    .spawn()
                    .unwrap(),
            );
            let reader = BufReader::new(child.0.stdout.take().unwrap());
            (child, reader)
        });
        let mut names = vec![];
        for (i, scale) in [50, 50, 50, 25, 100].into_iter().enumerate() {
            let mut request = json!({"width":960,"height":540,"frame":0,"fps":60,"duration":300,"backend":"software","previewPercent":scale,"messages":[]});
            if i == 0 {
                request["messages"] = json!([msg]);
            }
            let mut pair = vec![];
            for (n, (child, reader)) in workers.iter_mut().enumerate() {
                writeln!(child.0.stdin.as_mut().unwrap(), "{request}").unwrap();
                let Event::Frame(header, Some(image)) =
                    read_event(reader, true, &mut buffers).unwrap()
                else {
                    panic!("expected frame")
                };
                if n == 0 {
                    assert_eq!(header["slot"], i % 2);
                    names.push(header["mapping"].clone());
                } else {
                    assert!(header["slot"].is_null());
                }
                assert_eq!(image.size, [960 * scale / 100, 540 * scale / 100]);
                pair.push(image);
            }
            assert!(pair[0].pixels == pair[1].pixels);
        }
        assert_ne!(names[0], names[1]);
        assert_eq!(names[0], names[2]);
        assert_ne!(names[1], names[3]);
    }
}
