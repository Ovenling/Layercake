//! Preview runs render and decode requests in private processes. Each frame
//! consists of a JSON line and either inline bytes or a complete mapped slot.
//! The next request acknowledges consumption of the previous frame.
use crate::{
    media,
    paint::{Backend, Raster, Renderer},
    scene::Scene,
};
use memmap2::MmapMut;
use serde_json::{Value as Json, json};
use std::{
    io::{self, BufRead, Write},
    path::{Path, PathBuf},
    time::Instant,
};
use tempfile::NamedTempFile;

struct Mapping {
    data: MmapMut,
    file: NamedTempFile,
}
#[derive(Default)]
struct Slot(Option<Mapping>);
impl Slot {
    fn publish(&mut self, dir: &Path, pixels: &[u8]) -> io::Result<&str> {
        if let Some(current) = &mut self.0
            && current.data.len() == pixels.len()
        {
            current.data.copy_from_slice(pixels);
        } else {
            // Never truncate a mapping held by the client. Allocate real backing
            // pages before mmap, so a full shared volume falls back to the pipe.
            let mut file = tempfile::Builder::new().prefix("frame-").tempfile_in(dir)?;
            file.write_all(pixels)?;
            file.flush()?;
            // SAFETY: the worker owns the only writable file handle and never
            // changes its length. The client is read-only and obeys the handshake.
            let data = unsafe { MmapMut::map_mut(file.as_file())? };
            self.0 = Some(Mapping { data, file });
        }
        self.0
            .as_ref()
            .unwrap()
            .file
            .path()
            .file_name()
            .and_then(|n| n.to_str())
            .ok_or_else(|| io::Error::other("Invalid slot filename"))
    }
}
#[derive(Default)]
struct Stream {
    scene: Scene,
    renderer: Option<Renderer>,
    size: (u32, u32),
    slots: [Slot; 2],
    next: usize,
    directory: Option<PathBuf>,
}
fn milliseconds(start: Instant) -> f64 {
    start.elapsed().as_secs_f64() * 1000.
}
fn dims(request: &Json) -> Result<(u32, u32, u32), String> {
    let w = request["width"].as_u64().unwrap_or(0);
    let h = request["height"].as_u64().unwrap_or(0);
    let percent = request["previewPercent"].as_u64().unwrap_or(0);
    if w == 0 || h == 0 || w.saturating_mul(h) > 64 * 1024 * 1024 {
        return Err("Invalid Preview frame dimensions".into());
    }
    if ![25, 50, 100, 200, 400].contains(&percent) {
        return Err("Invalid Preview render resolution".into());
    }
    let scale = |v: u64| ((v * percent + 50) / 100u64).max(1) as u32;
    let (w, h) = (scale(w), scale(h));
    Raster::validate(w, h)
        .map_err(|_| "Scaled Preview image exceeds the supported frame buffer size")?;
    Ok((w, h, percent as u32))
}
impl Stream {
    fn initialize(&mut self, backend: &str) -> Result<(), String> {
        let mut renderer = Renderer::new(Backend::parse(backend)?);
        renderer.initialize_device()?;
        self.renderer = Some(renderer);
        Ok(())
    }

    fn render(&mut self, req: &Json, result: &mut Json) -> Result<Raster, String> {
        let start = Instant::now();
        let (w, h, scale) = dims(req)?;
        let backend = Backend::parse(
            req["backend"]
                .as_str()
                .unwrap_or_else(|| Backend::default_name()),
        )?;
        let mut reset = self.size != (w, h);
        for message in req["messages"].as_array().into_iter().flatten() {
            self.scene.message(message)?;
            reset |= message["reset"] == true;
        }
        self.size = (w, h);
        if self
            .renderer
            .as_ref()
            .is_none_or(|current| current.backend != backend)
        {
            self.renderer = Some(Renderer::new(backend));
        }
        let renderer = self.renderer.as_mut().unwrap();
        if reset {
            renderer.reset()
        }
        let apply = milliseconds(start);
        let resolve = Instant::now();
        self.scene.frame = req["frame"].as_f64().unwrap_or(self.scene.frame);
        let (layers, stats) = self.scene.prepare()?;
        let resolve = milliseconds(resolve);
        let paint = Instant::now();
        let frame = renderer.render(
            &self.scene,
            &layers,
            w,
            h,
            scale as f64,
            req["fps"].as_f64().unwrap_or(60.),
        )?;
        let composite = milliseconds(paint);
        let mut metrics = stats.json();
        metrics.as_object_mut().unwrap().extend(
            json!({
                "apply":apply,"composite":composite,"resolve":resolve,"total":milliseconds(start),
                "preparedRecordsBuilt":stats.built,"preparedRecordsReused":stats.shared,
                "textLayoutDecodes":stats.layouts,"textLayoutBuilds":stats.layouts,
            })
            .as_object()
            .unwrap()
            .clone(),
        );
        if let Some(counters) = renderer.counters.as_object() {
            metrics.as_object_mut().unwrap().extend(counters.clone())
        }
        result["metrics"] = metrics;
        if req["inspect"] == true
            && let Err(e) = self
                .scene
                .inspect(req["selected"].as_str().unwrap_or(""), result)
        {
            result["inspectionError"] = e.into()
        }
        Ok(frame)
    }
    fn respond(&mut self, req: &Json, out: &mut dyn Write) -> io::Result<()> {
        let mut result = json!({"frame":req["frame"],"serial":req["serial"],"previewPercent":req["previewPercent"],
            "bytes":0,"width":0,"height":0});
        let mut inline = None;
        match self.render(req, &mut result) {
            Ok(image) => {
                let bytes = image.rgba(true);
                result["width"] = image.w.into();
                result["height"] = image.h.into();
                result["bytes"] = bytes.len().into();
                if let Some(directory) = &self.directory
                    && let Ok(name) = self.slots[self.next].publish(directory, &bytes)
                {
                    result["mapping"] = name.into();
                    result["slot"] = self.next.into();
                    self.next ^= 1;
                } else {
                    inline = Some(bytes)
                }
            }
            Err(e) => result["error"] = e.into(),
        }
        writeln!(out, "{result}")?;
        if let Some(bytes) = inline {
            out.write_all(&bytes)?
        }
        out.flush()
    }
}
fn stream(input: impl BufRead, out: &mut dyn Write) -> io::Result<()> {
    let mut server = Stream {
        directory: std::env::var_os("LAYERCAKE_FRAME_DIRECTORY")
            .filter(|d| !d.is_empty())
            .map(PathBuf::from),
        ..Default::default()
    };
    for line in input.lines() {
        let line = line?;
        let req = serde_json::from_str::<Json>(&line).unwrap_or_default();
        if req["type"] == "shutdown" {
            return Ok(());
        }
        if req["type"] == "initialize" {
            // Open the device once and keep it for the first real frame.
            let result = server.initialize(req["backend"].as_str().unwrap_or_default());
            writeln!(
                out,
                "{}",
                json!({"type":"initialized","error":result.err()})
            )?;
            out.flush()?;
            continue;
        }
        server.respond(&req, out)?;
    }
    Ok(())
}

fn publish(out: &mut dyn Write, mut header: Json, image: &Raster) -> Result<(), String> {
    header["width"] = image.w.into();
    header["height"] = image.h.into();
    header["bytes"] = image.bytes().len().into();
    writeln!(out, "{header}")
        .and_then(|_| out.write_all(&image.rgba(true)))
        .and_then(|_| out.flush())
        .map_err(|e| e.to_string())
}
fn decode_image(out: &mut dyn Write, path: &Path) -> Result<(), String> {
    let img = Raster::from_rgba(&media::assets::load_image(path, None)?);
    let scale = (640. / img.w as f64).min(360. / img.h as f64);
    let w = ((img.w as f64 * scale).round() as u32).max(1);
    let h = ((img.h as f64 * scale).round() as u32).max(1);
    publish(
        out,
        json!({"originalWidth":img.w,"originalHeight":img.h}),
        &img.resized(w, h),
    )
}

pub fn run(args: Vec<String>) -> u8 {
    let mut out = io::stdout().lock();
    let result = match args.as_slice() {
        [mode] if mode == "--render-stream" => {
            stream(io::stdin().lock(), &mut out).map_err(|e| e.to_string())
        }
        [mode, file] if Path::new(file).is_file() => {
            let path = Path::new(file);
            match mode.as_str() {
                "--decode-image" => decode_image(&mut out, path),
                "--decode-video" => {
                    media::video::preview(path, |header, raster| publish(&mut out, header, raster))
                        .and_then(|next| {
                            writeln!(out, "{}", json!({"end":true,"ptsUs":next}))
                                .map_err(|e| e.to_string())
                        })
                }
                "--decode-audio" | "--decode-waveform" => {
                    decode_audio(&mut out, path, mode == "--decode-audio")
                }
                _ => return 2,
            }
        }
        _ => {
            eprintln!("This is the private rendering worker. Run layercake-preview.");
            return 2;
        }
    };
    if let Err(e) = result {
        if matches!(
            args.first().map(String::as_str),
            Some("--decode-image" | "--decode-video")
        ) {
            let _ = writeln!(out, "{}", json!({"error":e}));
        } else {
            eprintln!("{e}")
        }
        1
    } else {
        0
    }
}
fn decode_audio(out: &mut dyn Write, path: &Path, stereo: bool) -> Result<(), String> {
    media::samples(path, if stereo { 48000 } else { 8000 }, stereo, |block| {
        out.write_all(&(block.len() as u32).to_le_bytes())
            .and_then(|_| out.write_all(bytemuck::cast_slice(block)))
            .map_err(|e| e.to_string())
    })?;
    out.write_all(&0u32.to_le_bytes())
        .and_then(|_| out.flush())
        .map_err(|e| e.to_string())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn device_selection_precedes_rendering_and_can_be_retried() {
        let input = br#"{"type":"initialize","backend":"invalid"}
{"type":"initialize","backend":"software"}
{"type":"shutdown"}
"#;
        let mut output = Vec::new();
        stream(&input[..], &mut output).unwrap();
        let messages: Vec<Json> = output
            .lines()
            .map(|line| serde_json::from_str(&line.unwrap()).unwrap())
            .collect();
        assert_eq!(messages.len(), 2);
        assert!(messages[0]["error"].as_str().unwrap().contains("invalid"));
        assert_eq!(messages[1], json!({"type":"initialized","error":null}));
    }

    #[test]
    fn malformed_requests_do_not_end_the_stream() {
        let mut out = vec![];
        let input =
            b"bad json\n{\"height\":1,\"width\":1,\"previewPercent\":0}\n{\"type\":\"shutdown\"}\n";
        stream(&input[..], &mut out).unwrap();
        let headers: Vec<Json> = out
            .lines()
            .map(|s| serde_json::from_str(&s.unwrap()).unwrap())
            .collect();
        assert_eq!(headers.len(), 2);
        assert_eq!(headers[0]["bytes"], 0);
        assert!(headers[1]["error"].as_str().unwrap().contains("resolution"));
    }
    #[test]
    fn limits_are_checked_before_allocating() {
        assert!(dims(&json!({"width":1u64<<40,"height":1u64<<40,"previewPercent":100})).is_err());
        assert!(dims(&json!({"width":8192,"height":8192,"previewPercent":400})).is_err());
        assert_eq!(
            dims(&json!({"width":9,"height":1,"previewPercent":50})).unwrap(),
            (5, 1, 50)
        );
    }
}
