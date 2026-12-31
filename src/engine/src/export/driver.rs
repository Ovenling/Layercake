//! Export lifecycle. Evaluation, rendering, readback and encoding share a
//! single ordered clock; only the encoder owns the final media container.
use super::{
    Codec, Output, ParseError, Request,
    sequence::{Picture, Plan, Rendered, Timeline},
    workers,
};
use crate::{
    files,
    gpu::Readbacks,
    media::{self, Mix},
    paint::{Backend, Raster},
};
use serde_json::{Value as Json, json};
use sha2::Sha256;
use std::{
    io::{self, Write},
    path::Path,
    sync::{
        atomic::{AtomicUsize, Ordering},
        mpsc::{self, Receiver, SyncSender},
    },
    time::{Duration, Instant},
};
type Result<T> = std::result::Result<T, String>;

struct Progress {
    first: i64,
    last: i64,
    clock: Instant,
    enabled: bool,
}
impl Progress {
    fn new(r: &Request, last: i64) -> Self {
        Self {
            first: r.first,
            last,
            clock: Instant::now(),
            enabled: std::env::var_os("LAYERCAKE_EXPORT_PROGRESS").is_some(),
        }
    }
    fn record(&mut self, frame: i64) {
        if !self.enabled
            || (frame != self.last && self.clock.elapsed() < Duration::from_millis(100))
        {
            return;
        }
        let mut out = io::stdout().lock();
        let _ = writeln!(
            out,
            "LAYERCAKE_PROGRESS {} {}",
            frame - self.first + 1,
            self.last - self.first + 1
        );
        let _ = out.flush();
        self.clock = Instant::now();
    }
}
fn resources(r: &Request, mix_hash: Option<String>) -> Result<()> {
    let mut entries = Vec::new();
    let mut add = |kind: &'static str, value: &str| -> Result<()> {
        if value.is_empty() {
            return Ok(());
        }
        let path = Path::new(value);
        if !path.is_file() {
            return Err(format!(
                "Preflight failed: {kind} resource does not exist: {value}."
            ));
        }
        let path = path.canonicalize().map_err(|e| e.to_string())?;
        let hash = files::hash_file(&path, Sha256::default())?;
        entries.push((path, kind, hash));
        Ok(())
    };
    if let Some(audio) = &r.audio {
        add("audio", audio)?
    }
    if let Some(font) = &r.font {
        add("font", font)?
    }
    for (kind, list) in [
        ("image", &r.images),
        ("video", &r.videos),
        ("shader", &r.shaders),
    ] {
        for entry in list {
            add(kind, entry)?
        }
    }
    if let Some(path) = &r.manifest {
        entries.sort_unstable();
        if let Some(hash) = mix_hash {
            entries.insert(0, ("memory:composition.wav".into(), "audio", hash))
        }
        let resources: Vec<_> = entries
            .into_iter()
            .map(|(path, kind, hash)| json!({"path":path,"kind":kind,"sha256":hash}))
            .collect();
        let mut data = serde_json::to_vec_pretty(&json!({"version":1,"resources":resources}))
            .map_err(|e| e.to_string())?;
        data.push(b'\n');
        files::save(Path::new(path), &data)?;
    }
    Ok(())
}

fn save_image(path: &Path, image: &Raster) -> Result<()> {
    let format = image::ImageFormat::from_path(path)
        .map_err(|_| format!("Unsupported image extension: {}", path.display()))?;
    let pixels = image::RgbaImage::from_raw(image.w, image.h, image.rgba(false))
        .ok_or("Invalid image dimensions")?;
    let mut output = files::temp(path)?;
    let mut writer = io::BufWriter::new(output.as_file_mut());
    image::DynamicImage::ImageRgba8(pixels)
        .write_to(&mut writer, format)
        .map_err(|e| e.to_string())?;
    writer.flush().map_err(|e| e.to_string())?;
    drop(writer);
    output
        .persist(path)
        .map_err(|e| format!("Could not save image {}: {e}", path.display()))?;
    Ok(())
}
fn prepare_audio(timeline: &mut Timeline, plan: &Plan) -> Result<Mix> {
    let r = &plan.request;
    let fps = r.fps.value();
    let first = r
        .first
        .try_into()
        .map_err(|_| "Audio start frame is out of range")?;
    let last = plan
        .last
        .try_into()
        .map_err(|_| "Audio end frame is out of range")?;
    if let Some(file) = r.audio.as_ref().filter(|file| !file.is_empty()) {
        let mut mix = Mix::range(fps, first, last)?;
        mix.open_loop(Path::new(file))?;
        return Ok(mix);
    }
    if let Some(lua) = &mut timeline.lua {
        Mix::prepare(lua, fps, first, last)
    } else {
        Mix::range(fps, first, last)
    }
}
fn execute(request: Request, props: Json, timing: &mut ProcessProfile) -> Result<()> {
    timing.mark("configurationMs");
    let (mut plan, mut timeline) = Plan::new(request, props)?;
    timing.mark("compositionLaunchMs");
    let r = &plan.request;
    if let Output::Still(path) = &r.output {
        let frame = timeline.render(&plan, r.first)?;
        let Picture::Pixels(image) = frame.image else {
            return Err("Missing still image".into());
        };
        timing.mark("renderStillMs");
        save_image(Path::new(path), &image)?;
        timing.mark("saveImageMs");
        if let Some(report) = frame.profile {
            eprintln!("layercake-profile {report}")
        }
        println!(
            "Rendered frame {} ({:.6} s) to {path}",
            r.first,
            r.first as f64 / r.fps.value()
        );
        return Ok(());
    }
    let audio = matches!(r.output, Output::Audio(_))
        || matches!(r.output, Output::Video(_)) && r.codec != Codec::Gif;
    let mut mix = if audio {
        Some(prepare_audio(&mut timeline, &plan)?)
    } else {
        None
    };
    let precheck = r.directory.is_some()
        || r.manifest.is_some()
        || std::env::var_os("LAYERCAKE_DISABLE_AUDIO_OVERLAP").is_some();
    let hash = if precheck && let Some(m) = mix.as_mut() {
        m.preflight(r.manifest.is_some())?
    } else {
        None
    };
    resources(r, hash)?;
    timing.mark("preflightMs");
    if let Output::Audio(path) = &r.output {
        let mix = mix.ok_or("Missing audio mix")?;
        if mix.empty() {
            return Err("No audio track to export.".into());
        }
        media::encode::audio(Path::new(path), mix)?;
        timing.mark("audioExportMs");
        println!("Exported audio without rendering video frames.");
        return Ok(());
    }
    let (rendered, reused) = pipeline(&mut plan, &mut timeline, mix, timing)?;
    let r = &plan.request;
    println!(
        "Rendered frames {} through {} at {} fps.",
        r.first, plan.last, r.fps
    );
    if reused > 0 {
        println!(
            "Rasterized {rendered} unique frames and reused {reused} frames from declared still ranges."
        )
    }
    Ok(())
}
/// Wall-clock stages are exclusive. Per-frame timings, worker waits and
/// encoder metrics nest inside them and must not be added to the total.
struct ProcessProfile {
    start: Instant,
    previous: Instant,
    report: Option<Json>,
}
impl ProcessProfile {
    fn new(start: Instant, profile: bool) -> Self {
        let enabled = profile || std::env::var_os("LAYERCAKE_PROFILE_PROCESS").is_some();
        Self {
            start,
            previous: start,
            report: enabled.then(|| json!({"stages": {}})),
        }
    }
    fn mark(&mut self, stage: &str) {
        if let Some(report) = &mut self.report {
            let now = Instant::now();
            let ms = (now - self.previous).as_secs_f64() * 1000.;
            self.previous = now;
            report["stages"][stage] = ms.into();
            if stage == "frameLoopMs" {
                report[stage] = ms.into();
            }
        }
    }
}
impl Drop for ProcessProfile {
    fn drop(&mut self) {
        self.mark("remainingCleanupMs");
        if let Some(report) = &mut self.report {
            let lifetime = (self.previous - self.start).as_secs_f64() * 1000.;
            report["mainLifetimeMs"] = lifetime.into();
            report["totalMs"] = lifetime.into();
            let _ = writeln!(io::stderr().lock(), "layercake-process-profile {report}");
        }
    }
}

/// A block contains one rendered frame and the inclusive end of its hold.
/// Sending None is the only way to seal a movie. A disconnected channel
/// means the producer stopped early and the temporary file must be dropped.
type Message = Option<(Rendered, i64)>;

fn write_block(
    r: &Request,
    writer: Option<&mut media::encode::Movie>,
    directory: Option<&Path>,
    block: Rendered,
    last: i64,
) -> Result<()> {
    let first = block.frame;
    let pts = first - r.first;
    let duration = last - first + 1;
    let mut profile = block.profile;
    match block.image {
        Picture::Pixels(image) => {
            if let Some(folder) = directory {
                for frame in first..=last {
                    save_image(&folder.join(format!("frame-{frame:06}.png")), &image)?;
                }
            }
            if let Some(encoder) = writer {
                if r.cfr {
                    for offset in 0..duration {
                        encoder.write(&image, pts + offset, 1)?;
                    }
                } else {
                    encoder.write(&image, pts, duration)?;
                }
            }
        }
        Picture::Device(batch) => {
            let start = Instant::now();
            let encoder = writer.ok_or("Missing hardware encoder")?;
            encoder.submit(&batch, pts, duration, r.cfr)?;
            if let Some(report) = &mut profile {
                let submit = start.elapsed().as_secs_f64() * 1000.;
                encoder.video_stats(report);
                report["gpuSubmitMs"] = submit.into();
                report["renderTotalMs"] =
                    (report["renderTotalMs"].as_f64().unwrap_or(0.) + submit).into();
            }
        }
    }
    if let Some(report) = profile {
        eprintln!("layercake-profile {report}");
    }
    Ok(())
}

struct Pending {
    first: i64,
    last: i64,
    profile: Option<Json>,
    submitted: Instant,
}

fn receive_pixels(queue: &mut Readbacks<Pending>) -> Result<(Rendered, i64)> {
    let start = Instant::now();
    let (mut item, image) = queue.read()?;
    if let Some(report) = &mut item.profile {
        let wait = start.elapsed().as_secs_f64() * 1000.;
        // Queue time includes work on other frames. Only the host wait and
        // submit times count towards the cost of this individual frame.
        report["readbackMs"] = wait.into();
        report["transferLatencyMs"] = (item.submitted.elapsed().as_secs_f64() * 1000.).into();
        report["textureReadbacks"] = queue.completed().into();
        let host = report["gpuSubmitMs"].as_f64().unwrap_or(0.) + wait;
        report["gpuMs"] = host.into();
        report["renderTotalMs"] = (report["renderTotalMs"].as_f64().unwrap_or(0.) + host).into();
    }
    Ok((
        Rendered {
            frame: item.first,
            image: Picture::Pixels(image),
            profile: item.profile,
        },
        item.last,
    ))
}

fn consume(
    plan: Plan,
    mix: Option<Mix>,
    ready: SyncSender<bool>,
    rx: Receiver<Message>,
    timing: &mut ProcessProfile,
    received: &AtomicUsize,
) -> Result<(i64, i64)> {
    let r = &plan.request;
    let mut writer = if let Output::Video(path) = &r.output {
        Some(media::encode::Movie::new(
            Path::new(path),
            r,
            plan.w,
            plan.h,
            mix.filter(|m| !m.empty()),
        )?)
    } else {
        None
    };
    let direct = writer.as_ref().is_some_and(media::encode::Movie::direct);
    let mut transfers = if plan.queued && !direct {
        Some(Readbacks::new(Backend::parse(&r.backend)?, plan.depth)?)
    } else {
        None
    };
    let directory = r
        .directory
        .as_deref()
        .map(Path::new)
        .or_else(|| matches!(r.output, Output::Frames).then(|| Path::new("frames")));
    let mut progress = Progress::new(r, plan.last);
    let (mut rendered, mut reused) = (0i64, 0i64);
    timing.mark("encoderOpenMs");
    ready.send(direct).map_err(|_| "Render worker stopped")?;
    drop(ready);
    let mut emit = |(block, last): (Rendered, i64)| -> Result<()> {
        reused += last - block.frame;
        write_block(r, writer.as_mut(), directory, block, last)?;
        progress.record(last);
        rendered += 1;
        Ok(())
    };
    while let Some((block, last)) = rx.recv().map_err(|_| "Frame preparation stopped")? {
        received.fetch_add(1, Ordering::Relaxed);
        if let Some(queue) = &mut transfers {
            let Picture::Device(batch) = block.image else {
                return Err("Expected a device frame for readback".into());
            };
            let capacity = queue.capacity_for(&batch);
            while queue.pending() >= capacity {
                emit(receive_pixels(queue)?)?;
            }
            let mut item = Pending {
                first: block.frame,
                last,
                profile: block.profile,
                submitted: Instant::now(),
            };
            if let Some(report) = &mut item.profile {
                report["readbackDepth"] = capacity.into();
                report["pendingReadbacks"] = (queue.pending() + 1).into();
            }
            let staged = queue.submit(&batch, item)?;
            if let Some(report) = &mut staged.profile {
                report["gpuSubmitMs"] = (staged.submitted.elapsed().as_secs_f64() * 1000.).into();
            }
        } else {
            emit((block, last))?;
        }
    }
    if let Some(queue) = &mut transfers {
        while queue.pending() != 0 {
            emit(receive_pixels(queue)?)?;
        }
    }
    timing.mark("frameLoopMs");
    if rendered + reused != plan.last - r.first + 1 {
        return Err("Frame preparation ended before the requested range was complete".into());
    }
    if let Some(encoder) = writer {
        encoder.finish()?;
    }
    timing.mark("encoderFinishMs");
    if let Some(report) = timing.report.as_mut() {
        report["renderedFrames"] = rendered.into();
        report["reusedFrames"] = reused.into();
        report["workers"] = plan.workers.into();
        report["readbackDepth"] = if direct { 0 } else { plan.depth }.into();
        report["peakReadbacks"] = transfers.as_ref().map_or(0, Readbacks::peak).into();
    }
    Ok((rendered, reused))
}

/// The output thread chooses hardware submission or ordinary pixels before
/// evaluation starts. A failed send must surface the specific encoder error,
/// while a producer failure must survive the receiver's disconnect.
fn pipeline(
    plan: &mut Plan,
    timeline: &mut Timeline,
    mix: Option<Mix>,
    timing: &mut ProcessProfile,
) -> Result<(i64, i64)> {
    let depth = if std::env::var_os("LAYERCAKE_DISABLE_FRAME_PIPELINE").is_some() {
        0
    } else {
        plan.depth.min(4)
    };
    let (tx, rx) = mpsc::sync_channel::<Message>(depth);
    let (ready, result) = mpsc::sync_channel(1);
    let spec = plan.clone();
    let received = AtomicUsize::new(0);
    let mut sent = 0usize;
    let mut peak = 0usize;
    let result = std::thread::scope(|scope| {
        let job = std::thread::Builder::new()
            .name("layercake-output".into())
            .stack_size(8 << 20)
            .spawn_scoped(scope, || consume(spec, mix, ready, rx, timing, &received))
            .map_err(|e| format!("Cannot start encoder: {e}"))?;
        let mut disconnected = false;
        let mut status = Ok(());
        if let Ok(direct) = result.recv() {
            plan.direct = direct;
            status = workers::run(plan, timeline, |block, last| {
                tx.send(Some((block, last))).map_err(|_| {
                    disconnected = true;
                    "Frame output failed".to_owned()
                })?;
                sent += 1;
                // Sampling after a successful send can race with the reader.
                // An accepted buffered message has occupied at least one slot.
                let queued = sent.saturating_sub(received.load(Ordering::Relaxed));
                peak = peak.max(queued.max(1).min(depth));
                Ok(())
            });
            if status.is_ok() {
                let _ = tx.send(None);
            }
        }
        drop(tx);
        let output = job.join().map_err(|_| "Frame output thread failed")?;
        if !disconnected {
            status?;
        }
        output
    });
    if let Some(report) = timing.report.as_mut() {
        report["preparationPipeline"] = json!({
            "capacity": depth, "peakQueued": peak, "frames": sent,
            "consumedFrames": received.into_inner(),
        });
    }
    result
}

pub fn run(args: Vec<String>) -> u8 {
    if args == ["--check-ffmpeg"] {
        if let Err(error) = crate::media::distribution::check() {
            eprintln!("{error}");
            return 1;
        }
        return 0;
    }
    let start = Instant::now();
    let r = match Request::parse_with_backend(&args, Backend::default_name) {
        Ok(r) => r,
        Err(ParseError::Help { .. }) => {
            print!(
                "Usage: layercake-render [options]\n{}",
                include_str!("help.txt")
            );
            return 0;
        }
        Err(ParseError::Rejected(e)) => {
            eprintln!("{e}");
            return 1;
        }
        Err(ParseError::Usage(e)) => {
            eprintln!("{e}");
            return 2;
        }
    };
    if r.encoder == "h264_vulkan"
        && (r.backend != "vulkan" || r.directory.is_some() || r.workers != Some(1))
    {
        eprintln!(
            "h264_vulkan requires --workers 1 --backend vulkan --encoder native --codec h264 --video-output, without --frames-dir."
        );
        return 2;
    }
    let props = match serde_json::from_str::<Json>(r.props.as_deref().unwrap_or("{}")) {
        Ok(value @ Json::Object(_)) => value,
        _ => {
            eprintln!("--props must be a JSON object.");
            return 2;
        }
    };
    let mut timing = ProcessProfile::new(start, r.profile);
    match execute(r, props, &mut timing) {
        Ok(()) => 0,
        Err(e) => {
            eprintln!("{e}");
            1
        }
    }
}
