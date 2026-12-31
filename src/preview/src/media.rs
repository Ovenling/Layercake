use crate::{
    controls,
    decoder::{Decoder, Packet},
    desktop::dialog,
    playback::Player,
    style::{icon, regular, rgb},
};
use eframe::egui::*;
use std::{
    collections::HashMap,
    io,
    path::{Path, PathBuf},
    time::{Duration, Instant},
};

#[derive(Default)]
struct Clip {
    elapsed: Duration,
    playing_since: Option<Instant>,
    finished: bool,
    play_on_ready: bool,
    next: Option<Packet>,
    has_audio: bool,
    player: Option<Player>,
    audio_error: String,
}

impl Clip {
    fn position(&self) -> Duration {
        self.elapsed + self.playing_since.map_or(Duration::ZERO, |t| t.elapsed())
    }

    fn toggle(&mut self, path: &Path) {
        let playing = self.playing_since.is_none();
        if playing {
            if self.has_audio && self.player.is_none() {
                self.audio_error.clear();
                match Player::clip(path) {
                    Ok(player) => self.player = Some(player),
                    Err(e) => self.audio_error = e.to_string(),
                }
            }
            self.playing_since = Some(Instant::now());
        } else {
            self.elapsed = self.position();
            self.playing_since = None;
        }
        if let Some(player) = &self.player
            && let Err(e) = player.control(playing, None)
        {
            self.audio_error = e.to_string();
            self.player = None;
        }
    }
}

#[derive(Default)]
struct Slot {
    path: PathBuf,
    kind: String,
    due: Option<Instant>,
    decoder: Option<Decoder>,
    image: Option<TextureHandle>,
    peaks: Vec<f32>,
    duration: String,
    metadata: String,
    file_info: String,
    ready: bool,
    started: Option<Instant>,
    error: String,
    clip: Clip,
    seen: bool,
}
impl Slot {
    fn start(&mut self, ctx: &Context) -> io::Result<()> {
        if !self.path.is_file() || std::fs::File::open(&self.path).is_err() {
            return Err(io::Error::other("File does not exist or is not readable."));
        }
        let size = self.path.metadata()?.len();
        let ext = self
            .path
            .extension()
            .unwrap_or_default()
            .to_string_lossy()
            .to_uppercase();
        let bytes = match size {
            0..1024 => format!("{size} B"),
            1024..1048576 => format!("{:.1} KB", size as f64 / 1024.),
            _ => format!("{:.1} MB", size as f64 / (1024. * 1024.)),
        };
        self.file_info = if ext.is_empty() {
            bytes
        } else {
            format!("{ext} · {bytes}")
        };
        self.metadata = self.file_info.clone();
        if matches!(self.kind.as_str(), "image" | "video" | "audio") {
            self.started = Some(Instant::now());
            self.decoder = Some(Decoder::start(&self.path, &self.kind, ctx.clone())?);
        }
        Ok(())
    }
    fn toggle_clip(&mut self, ctx: &Context) -> io::Result<()> {
        if self.clip.finished {
            // Reopening a decoder can take longer than a short clip. Keep
            // the last frame visible and start both clocks with the first
            // new frame, using the same loading timeout as the first play.
            self.start(ctx)?;
            self.ready = false;
            self.clip = Clip {
                play_on_ready: true,
                ..Clip::default()
            };
        } else {
            self.clip.toggle(&self.path);
        }
        ctx.request_repaint();
        Ok(())
    }
    fn poll(&mut self, ctx: &Context) -> io::Result<()> {
        if let Some(due) = self.due {
            if due > Instant::now() {
                ctx.request_repaint_after(due.saturating_duration_since(Instant::now()));
                return Ok(());
            }
            self.due = None;
            self.start(ctx)?;
        }
        let Some(decoder) = &self.decoder else {
            return Ok(());
        };
        if !self.ready
            && self
                .started
                .is_some_and(|t| t.elapsed() > Duration::from_secs(30))
        {
            return Err(io::Error::other("Timed out reading media"));
        }
        if !self.ready {
            ctx.request_repaint_after(Duration::from_millis(250));
        }
        if let Some(player) = &self.clip.player
            && let Some(error) = player.take_error()
        {
            self.clip.audio_error = error;
            self.clip.player = None;
        }
        // Deliver the poster immediately. Thereafter present frames on
        // their own timestamps, retaining just the next early frame.
        for _ in 0..4 {
            if self.kind == "video" && self.ready && self.clip.playing_since.is_none() {
                break;
            }
            let (header, image) = match self.clip.next.take() {
                Some(packet) => packet,
                None => match decoder.rx.try_recv() {
                    Ok(packet) => packet?,
                    Err(std::sync::mpsc::TryRecvError::Empty) => break,
                    Err(std::sync::mpsc::TryRecvError::Disconnected) => {
                        return Err(io::Error::other("Media decoder stopped"));
                    }
                },
            };
            if let Some(error) = header["error"].as_str() {
                return Err(io::Error::other(error.to_owned()));
            }
            let pts = Duration::from_micros(header["ptsUs"].as_u64().unwrap_or_default());
            if self.kind == "video"
                && self.ready
                && let Some(wait) = pts.checked_sub(self.clip.position())
                && !wait.is_zero()
            {
                ctx.request_repaint_after(wait);
                self.clip.next = Some((header, image));
                break;
            }
            if header["end"] == true {
                self.clip.playing_since = None;
                self.clip.finished = true;
                self.clip.player = None;
                self.decoder = None;
                break;
            }
            self.ready = true;
            self.clip.has_audio = header["audio"] == true;
            if let Some(image) = image {
                if let Some(tex) = &mut self.image {
                    tex.set(image, TextureOptions::LINEAR);
                } else {
                    self.image = Some(ctx.load_texture("media", image, TextureOptions::LINEAR));
                }
            }
            if let Some(peaks) = header["peaks"].as_array() {
                self.peaks = peaks
                    .iter()
                    .filter_map(|v| v.as_f64().map(|n| n as f32))
                    .collect();
            }
            if header["ms"].is_number() || header["originalWidth"].is_number() {
                let mut parts = vec![];
                if header["originalWidth"].is_number() {
                    parts.push(format!(
                        "{} × {}",
                        header["originalWidth"], header["originalHeight"]
                    ));
                }
                if let Some(ms) = header["ms"].as_u64() {
                    let seconds = (ms + 500) / 1000;
                    self.duration = format!("{:02}:{:02}", seconds / 60, seconds % 60);
                    parts.push(self.duration.clone());
                }
                parts.push(self.file_info.clone());
                self.metadata = parts.join(" · ");
            }
            if self.kind != "video" {
                self.decoder = None;
                break;
            }
            if std::mem::take(&mut self.clip.play_on_ready) {
                self.clip.toggle(&self.path);
                ctx.request_repaint();
                break;
            }
            if self.clip.playing_since.is_some() {
                ctx.request_repaint();
            }
        }
        Ok(())
    }
    fn surface(&mut self, ui: &mut Ui) {
        let width = ui.available_width();
        let height = if self.kind == "audio" {
            44.
        } else {
            (width / 5.).floor().clamp(72., 140.)
        };
        let (_, rect) = ui.allocate_space(vec2(width, height));
        let p = ui.painter_at(rect);
        p.rect_filled(rect, 5, rgb(0x111c2c));
        if let Some(tex) = &self.image {
            let size = tex.size_vec2();
            let scale = (rect.size() / size).max_elem();
            let uv = Rect::from_center_size(pos2(0.5, 0.5), rect.size() / (size * scale));
            p.add(epaint::RectShape::filled(rect, 5, Color32::WHITE).with_texture(tex.id(), uv));
            if self.kind == "video" && self.ready && self.error.is_empty() {
                let play = Rect::from_center_size(rect.center(), Vec2::splat(36.));
                let playing = self.clip.playing_since.is_some();
                let hint = if playing {
                    "Pause preview"
                } else {
                    "Play preview"
                };
                let button = ui
                    .interact(play, ui.id().with("play"), Sense::click())
                    .on_hover_text(hint);
                button
                    .widget_info(|| WidgetInfo::labeled(WidgetType::Button, ui.is_enabled(), hint));
                let fill = if button.is_pointer_button_down_on() {
                    rgb(0x4b3e76)
                } else if button.hovered() || button.has_focus() {
                    rgb(0x39445c)
                } else {
                    Color32::from_rgba_unmultiplied(13, 22, 36, 210)
                };
                let border = if button.hovered() {
                    rgb(0xb7a2ff)
                } else {
                    rgb(0xcad6e8)
                };
                p.circle(play.center(), 17.5, fill, Stroke::new(1.0_f32, border));
                icon(
                    ui,
                    if playing { "pause" } else { "play" },
                    play.shrink(9.),
                    rgb(0xeef2fb),
                );
                if button.clicked()
                    && let Err(e) = self.toggle_clip(ui.ctx())
                {
                    self.error = e.to_string();
                }
            }
        } else if !self.peaks.is_empty() {
            let space = (width - 76.).max(1.);
            let n = (space as usize / 5).max(1);
            let len = self.peaks.len();
            let peak = self.peaks.iter().copied().fold(0.01, f32::max);
            for i in 0..n {
                let first = i * len / n;
                let value = self.peaks[first..((i + 1) * len / n).max(first + 1)]
                    .iter()
                    .copied()
                    .fold(0., f32::max);
                let h = (13. * value / peak).max(1.) + 1.;
                let x = rect.left() + 13. + (i as f32 + 0.5) * space / n as f32;
                let bar = Rect::from_center_size(pos2(x, rect.center().y), vec2(2., 2. * h));
                p.add(
                    epaint::RectShape::filled(bar, 0, crate::style::ACCENT)
                        .with_round_to_pixels(false),
                );
            }
            p.text(
                rect.right_center() - vec2(10., 0.),
                Align2::RIGHT_CENTER,
                &self.duration,
                regular(12.),
                rgb(0x91a4c0),
            );
        } else if self.path.as_os_str().is_empty() {
            p.text(
                rect.center(),
                Align2::CENTER_CENTER,
                "No file selected",
                regular(12.),
                rgb(0x91a4c0),
            );
        }
        p.rect_stroke(
            rect,
            5,
            Stroke::new(1.0_f32, rgb(0x34465e)),
            StrokeKind::Inside,
        );
    }

    fn draw(&mut self, ui: &mut Ui, value: &mut String) {
        let is_file = self.kind == "file";
        let mut column = ui.available_rect_before_wrap();
        if is_file {
            let rect = Rect::from_min_size(column.min, vec2(40., 44.));
            ui.painter().rect(
                rect,
                5,
                rgb(0x172235),
                Stroke::new(1.0_f32, rgb(0x34465e)),
                StrokeKind::Inside,
            );
            controls::file_icon(ui, Rect::from_center_size(rect.center(), vec2(21., 24.)));
            column.min.x += 50.;
        }
        let mut body = ui.new_child(
            UiBuilder::new()
                .max_rect(column)
                .layout(Layout::top_down(Align::Min)),
        );
        body.spacing_mut().item_spacing = vec2(6., 7.);
        if is_file {
            body.set_min_height(44.);
            if self.error.is_empty() && self.metadata.is_empty() {
                body.add_space(6.);
            }
        } else {
            self.surface(&mut body);
        }
        body.horizontal(|ui| {
            let width = (ui.available_width() - 84.).max(24.);
            controls::line(ui, vec2(width, 32.), value, "Choose a file…")
                .on_hover_text(value.as_str());
            let (button, response) = ui.allocate_exact_size(vec2(78., 32.), Sense::click());
            response.widget_info(|| {
                WidgetInfo::labeled(WidgetType::Button, ui.is_enabled(), "Browse…")
            });
            let (fill, border) = if response.is_pointer_button_down_on() {
                (0x454069, 0xac92ff)
            } else if response.hovered() || response.has_focus() {
                (0x343353, 0xac92ff)
            } else {
                (0x252844, 0x7767b4)
            };
            ui.painter().rect(
                button,
                5,
                rgb(fill),
                Stroke::new(1.0_f32, rgb(border)),
                StrokeKind::Inside,
            );
            ui.painter().text(
                button.center(),
                Align2::CENTER_CENTER,
                "Browse…",
                regular(12.),
                rgb(0xc9baff),
            );
            if response.clicked()
                && let Some(path) = dialog(&self.kind)
            {
                *value = path.display().to_string();
            }
        });
        let (message, color) = if !self.error.is_empty() {
            (self.error.clone(), 0xefa886)
        } else if !self.clip.audio_error.is_empty() {
            (
                format!("Audio unavailable · {}", self.clip.audio_error),
                0xefa886,
            )
        } else {
            (self.metadata.clone(), 0x91a4c0)
        };
        if !message.is_empty() {
            let text =
                body.painter()
                    .layout(message, regular(12.), rgb(color), body.available_width());
            let (_, rect) = body.allocate_space(text.size());
            body.painter().galley(rect.min, text, rgb(color));
        }
        ui.advance_cursor_after_rect(body.min_rect());
    }
}
pub struct Media {
    root: PathBuf,
    slots: HashMap<Id, Slot>,
}
impl Media {
    pub fn root(&self) -> &Path {
        &self.root
    }
    pub fn new(file: &Path) -> Self {
        Self {
            root: file.parent().unwrap().to_owned(),
            slots: HashMap::new(),
        }
    }
    pub fn field(&mut self, ui: &mut Ui, kind: &str, value: &mut String) {
        let slot = self.slots.entry(ui.id()).or_default();
        slot.seen = true;
        let empty = value.trim().is_empty();
        let path = if empty {
            PathBuf::new()
        } else {
            self.root.join(value.trim())
        };
        if slot.path != path || slot.kind != kind {
            let keep_preview = slot.kind == kind && !empty;
            *slot = Slot {
                path,
                kind: kind.to_owned(),
                image: if keep_preview {
                    slot.image.take()
                } else {
                    None
                },
                peaks: if keep_preview {
                    std::mem::take(&mut slot.peaks)
                } else {
                    vec![]
                },
                duration: if keep_preview {
                    std::mem::take(&mut slot.duration)
                } else {
                    String::new()
                },
                seen: true,
                due: (!empty).then(|| Instant::now() + Duration::from_millis(200)),
                ..Default::default()
            };
        }
        if let Err(e) = slot.poll(ui.ctx()) {
            slot.decoder = None;
            slot.clip = Clip::default();
            slot.error = e.to_string();
        }
        slot.draw(ui, value);
    }
    pub fn finish(&mut self) {
        self.slots.retain(|_, slot| std::mem::take(&mut slot.seen));
    }
    pub fn error(&self) -> Option<String> {
        self.slots
            .values()
            .find(|slot| !slot.error.is_empty())
            .map(|slot| format!("{} · {}", slot.path.display(), slot.error))
    }
    pub fn pending(&self) -> bool {
        self.slots
            .values()
            .any(|s| s.due.is_some() || (s.decoder.is_some() && !s.ready))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::process::Command;
    fn packet(decoder: &Decoder) -> Packet {
        decoder
            .rx
            .recv_timeout(Duration::from_secs(10))
            .unwrap()
            .unwrap()
    }
    #[test]
    #[ignore = "requires Layercake backend executables and ffmpeg"]
    fn native_media() {
        let ctx = Context::default();
        let dir = tempfile::tempdir().unwrap();
        let clip = dir.path().join("clip.mp4");
        let audio = dir.path().join("audio.wav");
        for (path, source) in [
            (&clip, "testsrc2=size=320x180:rate=10:duration=2"),
            (
                &audio,
                "aevalsrc=0.125*sin(2*PI*440*t)|0.25*sin(2*PI*880*t):s=44100:d=2",
            ),
        ] {
            assert!(
                Command::new("ffmpeg")
                    .args(["-v", "error", "-f", "lavfi", "-i", source])
                    .arg(path)
                    .status()
                    .unwrap()
                    .success()
            );
        }
        let path = Path::new(env!("CARGO_MANIFEST_DIR"))
            .join("../../tests/fixtures/images/filter_source.png");
        let image = Decoder::start(&path, "image", ctx.clone()).unwrap();
        let (info, image) = packet(&image);
        assert_eq!(info["originalWidth"], 400);
        assert_eq!(info["originalHeight"], 225);
        assert_eq!(image.unwrap().size, [640, 360]);
        let waveform = Decoder::start(&audio, "audio", ctx.clone()).unwrap();
        let (data, _) = packet(&waveform);
        assert!(data["peaks"].as_array().is_some_and(|a| a.len() > 10));
        // The picker displays whole seconds. Losing the resampler tail
        // must not turn a two-second WAV into a one-second preview.
        assert!((2000..2025).contains(&data["ms"].as_i64().unwrap()));
        let bad_audio = dir.path().join("unreadable.wav");
        std::fs::write(&bad_audio, b"invalid audio").unwrap();
        let broken = Decoder::start(&bad_audio, "audio", ctx.clone()).unwrap();
        assert!(
            broken
                .rx
                .recv_timeout(Duration::from_secs(10))
                .unwrap()
                .is_err()
        );
        let invalid = Decoder::start(&audio, "video", ctx.clone()).unwrap();
        assert!(packet(&invalid).0["error"].is_string());
        let invalid = Decoder::start(&bad_audio, "image", ctx.clone()).unwrap();
        assert!(packet(&invalid).0["error"].is_string());

        // Check timestamps and the display matrix on a clip with a stereo
        // soundtrack. No output device or desktop session is needed.
        let rotated = dir.path().join("portrait with audio.mov");
        assert!(
            Command::new("ffmpeg")
                .args(["-v", "error", "-display_rotation", "90", "-i"])
                .arg(&clip)
                .arg("-i")
                .arg(&audio)
                .args(["-map", "0:v", "-map", "1:a", "-c", "copy"])
                .arg(&rotated)
                .status()
                .unwrap()
                .success()
        );
        let video = Decoder::start(&rotated, "video", ctx.clone()).unwrap();
        for n in 0..20 {
            let (header, pixels) = packet(&video);
            assert_eq!(header["audio"], true);
            assert_eq!(header["originalWidth"], 180);
            assert_eq!(header["originalHeight"], 320);
            assert_eq!(header["ptsUs"], n * 100_000);
            let size = pixels.unwrap().size;
            assert!(size[0] < size[1] && size[1] <= 360);
        }
        let (end, _) = packet(&video);
        assert_eq!(end["end"], true);
        assert_eq!(end["ptsUs"], 2_000_000);
        let (mut audio_job, mut pipe) = crate::playback::pcm(&rotated, true).unwrap();
        let mut samples = Vec::new();
        loop {
            let block = crate::playback::pcm_block(&mut pipe).unwrap();
            if block.is_empty() {
                break;
            }
            samples.extend(block);
        }
        assert!(audio_job.0.wait().unwrap().success());
        assert_eq!(samples.len(), 2 * 48_000 * 2);
        assert!(
            samples
                .chunks_exact(2)
                .any(|s| s[0].abs() > 0.1 && (s[1] - s[0]).abs() > 0.1)
        );
        // Dropping a paused reader must kill and reap its blocked worker.
        let paused = Decoder::start(&rotated, "video", ctx.clone()).unwrap();
        assert!(packet(&paused).1.is_some());
        let start = Instant::now();
        drop(paused);
        assert!(start.elapsed() < Duration::from_secs(5));
        let mut slot = Slot {
            path: clip,
            kind: "video".into(),
            ..Default::default()
        };
        slot.start(&ctx).unwrap();
        let wait = |slot: &mut Slot, done: fn(&Slot) -> bool| {
            let start = Instant::now();
            while !done(slot) {
                slot.poll(&ctx).unwrap();
                assert!(
                    start.elapsed() < Duration::from_secs(10),
                    "clip did not advance (ready={}, playing={}, position={:?}, finished={})",
                    slot.ready,
                    slot.clip.playing_since.is_some(),
                    slot.clip.position(),
                    slot.clip.finished
                );
                std::thread::sleep(Duration::from_millis(5));
            }
        };
        wait(&mut slot, |s| s.ready);
        assert!(slot.image.is_some() && slot.metadata.contains("320 × 180"));
        assert!(slot.clip.playing_since.is_none());
        slot.toggle_clip(&ctx).unwrap();
        wait(&mut slot, |s| {
            s.clip.next.is_some() && s.clip.position() >= Duration::from_millis(175)
        });
        slot.toggle_clip(&ctx).unwrap();
        let paused = slot.clip.position();
        std::thread::sleep(Duration::from_millis(50));
        slot.poll(&ctx).unwrap();
        assert_eq!(slot.clip.position(), paused);
        slot.toggle_clip(&ctx).unwrap();
        wait(&mut slot, |s| s.clip.finished);
        slot.toggle_clip(&ctx).unwrap();
        // Delay presentation by several frame intervals. Waiting for the
        // decoder and the next UI poll must consume none of the clip.
        std::thread::sleep(Duration::from_millis(225));
        assert!(!slot.ready && slot.clip.play_on_ready);
        assert_eq!(slot.clip.position(), Duration::ZERO);
        wait(&mut slot, |s| s.ready);
        assert!(!slot.clip.finished && slot.clip.playing_since.is_some());
        wait(&mut slot, |s| s.clip.next.is_some());
    }
}
