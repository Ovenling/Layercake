//! Line-delimited preview host protocol. Only promote a newly loaded
//! composition after its first frame has succeeded. This also keeps its
//! predecessor's shader files and retained scene alive across failed reloads.
use super::{Json, Session, json};
use std::{
    io::{self, BufRead, Write},
    path::{Path, PathBuf},
    sync::mpsc,
    time::{Duration, Instant, SystemTime},
};

struct Options {
    source: String,
    props: String,
    width: i32,
    height: i32,
    fps: f64,
    frame: i32,
    watch: bool,
    audio: String,
    start: i32,
    end: i32,
}
impl Options {
    fn parse(args: Vec<String>) -> Result<Self, String> {
        let mut args = args.into_iter();
        let source = args.next().ok_or("Expected a Lua composition")?;
        let mut result = Self {
            source,
            props: "{}".into(),
            width: 1920,
            height: 1080,
            fps: 60.,
            frame: 0,
            watch: true,
            audio: String::new(),
            start: 0,
            end: 0,
        };
        while let Some(key) = args.next() {
            if key == "--no-watch" {
                result.watch = false;
                continue;
            }
            let value = args
                .next()
                .ok_or_else(|| format!("Missing value after '{key}'."))?;
            let invalid = || format!("Invalid number for {key}.");
            let number = || value.trim().parse::<i32>().map_err(|_| invalid());
            match key.as_str() {
                "--props" => result.props = value,
                "--width" => result.width = number()?,
                "--height" => result.height = number()?,
                "--fps" => result.fps = value.trim().parse().map_err(|_| invalid())?,
                "--frame" => result.frame = number()?,
                "--audio-output" => result.audio = value,
                "--audio-start" => result.start = number()?,
                "--audio-end" => result.end = number()?,
                _ => return Err(format!("Unknown option '{key}'.")),
            }
        }
        Ok(result)
    }
}

type Watch = Vec<(PathBuf, Option<SystemTime>, u64)>;

fn watch(session: &Session) -> Watch {
    let mut files = vec![session.file.clone()];
    if let Ok(dir) = session.root.read_dir() {
        files.extend(
            dir.flatten()
                .map(|v| v.path())
                .filter(|p| p.extension().is_some_and(|e| e == "lua")),
        );
    }
    files.extend(session.ctx.shaders.borrow().watched.iter().cloned());
    files.extend(session.fonts.iter().cloned());
    files.sort_unstable();
    files.dedup();
    files
        .into_iter()
        .map(|path| {
            let metadata = path.metadata().ok();
            (
                path,
                metadata.as_ref().and_then(|m| m.modified().ok()),
                metadata.map_or(0, |m| m.len()),
            )
        })
        .collect()
}

fn send(message: Json) -> Result<(), String> {
    let mut out = io::stdout().lock();
    serde_json::to_writer(&mut out, &message).map_err(|e| e.to_string())?;
    out.write_all(b"\n")
        .and_then(|_| out.flush())
        .map_err(|e| e.to_string())
}
fn fail(kind: &str, message: &str, preserve: bool) -> Json {
    json!({"protocolVersion":1,"type":kind,"message":message,"preservingLastValidPreview":preserve})
}
impl Options {
    fn load(&self) -> Result<Session, String> {
        let props: Json = serde_json::from_str(&self.props).unwrap_or_default();
        Session::load(
            Path::new(&self.source),
            props,
            self.width,
            self.height,
            self.fps,
        )
    }
    fn first(&self, kind: &str) -> Result<(Session, Json), String> {
        let mut s = self.load()?;
        let f = s.frame(self.frame.into())?;
        let reply = s.message(f, kind);
        Ok((s, reply))
    }
    fn audio(&self) -> Result<bool, String> {
        let mut session = self.load()?;
        crate::media::mix_file(
            &mut session,
            self.fps,
            self.start,
            self.end,
            Path::new(&self.audio),
        )
    }
}
pub fn run(args: Vec<String>) -> Result<u8, String> {
    let mut opt = Options::parse(args)?;
    if !opt.audio.is_empty() {
        return match opt.audio() {
            Ok(has) => {
                send(json!({"protocolVersion":1,"type":"audio-rendered","hasAudio":has}))?;
                Ok(0)
            }
            Err(e) => {
                send(json!({"protocolVersion":1,"type":"audio-error","message":e}))?;
                Ok(1)
            }
        };
    }
    let (mut current, first) = match opt.first("ready") {
        Ok(data) => data,
        Err(e) => {
            send(fail("load-error", &e, false))?;
            return Ok(1);
        }
    };
    let mut observed = if opt.watch { watch(&current) } else { vec![] };
    send(first)?;
    let (tx, rx) = mpsc::sync_channel(4);
    std::thread::spawn(move || {
        for line in io::stdin().lock().lines() {
            let Ok(line) = line else { break };
            if tx.send(line).is_err() {
                break;
            }
        }
    });
    const WATCH_INTERVAL: Duration = Duration::from_millis(120);
    let mut next_watch = Instant::now() + WATCH_INTERVAL;
    loop {
        // A fresh relative timeout on every frame would postpone reloads
        // indefinitely while Preview plays at normal frame rates.
        let incoming = if !opt.watch {
            rx.recv().map_err(|_| mpsc::RecvTimeoutError::Disconnected)
        } else if let Some(delay) = next_watch.checked_duration_since(Instant::now()) {
            rx.recv_timeout(delay)
        } else {
            Err(mpsc::RecvTimeoutError::Timeout)
        };
        let cmd: Json = match incoming {
            Ok(line) => serde_json::from_str(&line).unwrap_or_default(),
            Err(mpsc::RecvTimeoutError::Disconnected) => break,
            Err(mpsc::RecvTimeoutError::Timeout) => {
                let fresh = watch(&current);
                next_watch = Instant::now() + WATCH_INTERVAL;
                if fresh == observed {
                    continue;
                }
                observed = fresh;
                json!({"type":"reload"})
            }
        };
        let reply = match cmd["type"].as_str().unwrap_or("") {
            "shutdown" => break,
            "frame" => {
                opt.frame = cmd["frame"].as_f64().unwrap_or(0.) as i32;
                match current.frame(opt.frame.into()) {
                    Ok(frame) => current.message(frame, "frame"),
                    Err(e) => fail("load-error", &e, true),
                }
            }
            action @ ("reload" | "props") => {
                let kind = if action == "props" {
                    opt.props = cmd["props"].to_string();
                    "props"
                } else {
                    "reloaded"
                };
                match crate::paint::text::try_reload(|| opt.first(kind)) {
                    Ok((session, reply)) => {
                        current = session;
                        if opt.watch {
                            observed = watch(&current)
                        }
                        reply
                    }
                    Err(e) => fail("reload-error", &e, true),
                }
            }
            _ => {
                json!({"protocolVersion":1,"type":"error","message":"Lua supports frame, reload, props and shutdown commands"})
            }
        };
        send(reply)?;
    }
    Ok(0)
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn parse_preserves_the_composition_and_props() {
        let options = Options::parse(
            [
                "/path/名.lua",
                "--props",
                "{\"n\":3}",
                "--frame",
                "9",
                "--no-watch",
            ]
            .map(str::to_owned)
            .into(),
        )
        .unwrap();
        assert_eq!(options.source, "/path/名.lua");
        assert_eq!(options.props, "{\"n\":3}");
        assert_eq!(options.frame, 9);
        assert!(!options.watch);
        assert!(Options::parse(vec![]).is_err());
    }
}
