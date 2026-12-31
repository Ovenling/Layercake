use super::{Export, Options, destination, reveal};
use crate::{
    controls::{check, combo, file_icon, line, spin},
    desktop,
    style::{TEXT, bold, elide_middle, icon, logo, rgb},
};
use eframe::egui::*;
use layercake_engine::export::{SCALES, pixel_size};
use serde_json::Value;
use std::{path::Path, sync::mpsc::TryRecvError, time::Duration};

const FORMATS: &[(&str, &str)] = &[
    ("h264", "H.264 video (.mp4)"),
    ("vp9", "VP9 video (.webm)"),
    ("h265", "H.265 / HEVC video (.mp4)"),
    ("prores", "ProRes HQ / 4444 video (.mov)"),
    ("gif", "Animated GIF (.gif)"),
    ("wav", "WAV audio (.wav)"),
    ("flac", "FLAC audio (.flac)"),
    ("mp3", "MP3 audio (.mp3)"),
    ("m4a", "M4A audio (.m4a)"),
    ("opus", "OPUS audio (.opus)"),
    ("frames", "PNG image sequence"),
];
const WORKERS: &[(Option<u32>, &str)] = &[
    (Some(0), "Automatic"),
    (Some(1), "1 worker"),
    (Some(2), "2 workers"),
    (Some(4), "4 workers"),
    (Some(8), "8 workers"),
    (None, "Custom…"),
];
const ENCODERS: &[(bool, &str)] = &[
    (false, "Automatic hardware encoder"),
    (true, "Software encoding"),
];
const MUTED: Color32 = rgb(0xa6b6d0);
const FIELD: f32 = 38.;
const SPIN: f32 = 41.;

fn modal(id: &str, bottom: i8) -> Modal {
    Modal::new(Id::new(id))
        .backdrop_color(Color32::TRANSPARENT)
        .frame(Frame::new().fill(rgb(0x101928)).inner_margin(Margin {
            left: 24,
            right: 24,
            top: 22,
            bottom,
        }))
}

fn body(ui: &Ui) -> FontId {
    TextStyle::Body.resolve(ui.style())
}

fn divider(ui: &mut Ui) {
    let (_, rect) = ui.allocate_space(vec2(ui.available_width(), 1.));
    ui.painter().rect_filled(rect, 0., rgb(0x304057));
}

fn heading(ui: &mut Ui) {
    let (_, rect) = ui.allocate_space(vec2(ui.available_width(), 44.));
    logo(
        ui,
        Rect::from_center_size(rect.left_center() + vec2(22., 0.), Vec2::splat(38.)),
    );
    ui.painter().text(
        rect.min + vec2(58., 13.),
        Align2::LEFT_CENTER,
        "Export Review",
        bold(22.),
        rgb(0xf1f4fc),
    );
    ui.painter().text(
        rect.min + vec2(58., 36.),
        Align2::LEFT_CENTER,
        "Review your export settings and output details.",
        body(ui),
        MUTED,
    );
}

fn button(ui: &mut Ui, text: &str, width: f32, primary: bool) -> Response {
    let (rect, response) = ui.allocate_exact_size(vec2(width, FIELD), Sense::click());
    response.widget_info(|| WidgetInfo::labeled(WidgetType::Button, ui.is_enabled(), text));
    let fill = match (
        primary,
        response.is_pointer_button_down_on(),
        response.hovered(),
    ) {
        (true, true, _) => 0x5030c7,
        (true, _, true) => 0x7651f2,
        (true, _, _) => 0x603be1,
        (false, true, _) => 0x3b5274,
        (false, _, true) => 0x334765,
        (false, _, _) => 0x26354d,
    };
    let border = if response.has_focus() {
        0xa68cff
    } else if primary {
        0x9a79ff
    } else {
        0x465b7a
    };
    ui.painter().rect(
        rect,
        5.,
        rgb(fill),
        Stroke::new(1.0_f32, rgb(border)),
        StrokeKind::Inside,
    );
    let font = body(ui);
    ui.painter().text(
        rect.center(),
        Align2::CENTER_CENTER,
        text,
        if primary { bold(font.size) } else { font },
        rgb(0xeef2fa),
    );
    response
}

fn choice<T: Copy + PartialEq, S: AsRef<str>>(
    ui: &mut Ui,
    width: f32,
    value: &mut T,
    options: &[(T, S)],
) -> Response {
    let index = options
        .iter()
        .position(|(key, _)| *key == *value)
        .expect("supported export setting");
    combo(
        ui,
        vec2(width, FIELD),
        options[index].1.as_ref(),
        index,
        |ui| {
            for (key, title) in options {
                ui.selectable_value(value, *key, title.as_ref());
            }
        },
    )
}

fn row(ui: &mut Ui, label: &str, height: f32, controls: impl FnOnce(&mut Ui)) {
    let (_, rect) = ui.allocate_space(vec2(ui.available_width(), height));
    ui.painter().text(
        rect.min + vec2(0., 11.),
        Align2::LEFT_CENTER,
        label,
        body(ui),
        TEXT,
    );
    let mut fields = ui.new_child(
        UiBuilder::new()
            .id_salt(label)
            .max_rect(rect.with_min_x(rect.left() + 121.))
            .layout(Layout::left_to_right(Align::Center)),
    );
    controls(&mut fields);
}

fn progress(ui: &mut Ui, value: f32) {
    let (rect, response) = ui.allocate_exact_size(vec2(ui.available_width(), 24.), Sense::hover());
    response.widget_info(|| {
        let mut info = WidgetInfo::new(WidgetType::ProgressIndicator);
        info.value = (value >= 0.).then_some(f64::from(value * 100.));
        info
    });
    ui.painter().rect(
        rect,
        4.,
        rgb(0x0e1725),
        Stroke::new(1.0_f32, rgb(0x30435c)),
        StrokeKind::Inside,
    );
    let mut fill = rect.shrink(1.);
    if value < 0. {
        let t = if ui.style().animation_time > 0. {
            ui.ctx().request_repaint_after(Duration::from_millis(33));
            ui.input(|i| 0.5 + 0.5 * (i.time * 3.).sin() as f32)
        } else {
            0.5
        };
        fill.min.x += fill.width() * 0.75 * t;
        fill.set_width((rect.width() - 2.) * 0.25);
    } else {
        fill.set_width(fill.width() * value);
    }
    if fill.is_positive() {
        ui.painter().rect_filled(fill, 3., rgb(0x7050eb));
    }
    if value >= 0. {
        ui.painter().text(
            rect.center(),
            Align2::CENTER_CENTER,
            format!("{:.0}%", value * 100.),
            body(ui),
            rgb(0xeef2fb),
        );
    }
}

impl Export {
    fn output(&mut self, ui: &mut Ui, o: &Options) {
        row(ui, "Format", FIELD, |ui| {
            let old = self.format;
            let response = choice(ui, 330., &mut self.format, FORMATS);
            if ui.is_enabled() && self.confirm.is_none() && ui.memory(|mem| mem.focused().is_none())
            {
                response.request_focus();
            }
            if old != self.format {
                if !self.custom {
                    self.path = destination(&o.file, self.format).display().to_string();
                }
                if !self.alpha() {
                    self.transparent = false;
                }
            }
        });
        row(ui, "Output", FIELD, |ui| {
            ui.spacing_mut().item_spacing.x = 10.;
            let size = vec2((ui.available_width() - 102.).max(1.), FIELD);
            if line(ui, size, &mut self.path, "").changed() {
                self.custom = true;
            }
            if button(ui, "Browse…", 92., false).clicked()
                && let Some(mut path) =
                    desktop::destination(Path::new(&self.path), self.format == "frames")
            {
                if self.format != "frames" && path.extension().is_none() {
                    path.set_extension(self.suffix());
                }
                self.path = path.display().to_string();
                self.custom = true;
            }
        });
        if !self.audio() {
            row(ui, "Resolution", FIELD, |ui| {
                let scales = SCALES.map(|s| (s, format!("{s}%")));
                choice(ui, 120., &mut self.scale, &scales).on_hover_text("Render the exported video or image sequence at this percentage of the composition’s dimensions.");
                match pixel_size(o.width, o.height, self.scale) {
                    Ok((w, h)) => ui.colored_label(MUTED, format!("{w} × {h} px")),
                    Err(e) => ui.colored_label(rgb(0xff668f), e),
                };
            });
        }
        row(ui, "Range (frames)", SPIN, |ui| {
            if spin(
                ui,
                90.,
                &mut self.start,
                0..=o.duration - 1,
                0,
                1.,
                "",
                None,
            )
            .changed()
            {
                self.end = self.end.max(self.start);
            }
            ui.colored_label(TEXT, "through");
            if spin(ui, 90., &mut self.end, 0..=o.duration - 1, 0, 1., "", None).changed() {
                self.start = self.start.min(self.end);
            }
        });
    }

    fn alpha(&self) -> bool {
        matches!(self.format, "vp9" | "frames" | "gif" | "prores")
    }

    fn parallelism(&mut self, ui: &mut Ui) {
        let mut preset = (!self.custom_workers).then_some(self.workers);
        choice(ui, 190., &mut preset, WORKERS);
        self.custom_workers = preset.is_none();
        self.workers = preset.unwrap_or_else(|| self.workers.max(1));
        if self.custom_workers {
            spin(ui, 90., &mut self.workers, 1..=64, 0, 1., "", None);
        }
    }

    fn encoder(&mut self, ui: &mut Ui) {
        let bitrate = self.bitrate();
        let use_hardware = bitrate && !self.transparent;
        let width = if bitrate {
            (ui.available_width() - 268.).clamp(120., 300.)
        } else {
            300.
        };
        ui.add_enabled_ui(use_hardware, |ui| {
            choice(ui, width, &mut self.software, ENCODERS);
        });
        if bitrate {
            ui.allocate_ui_with_layout(
                vec2(90., SPIN),
                Layout::left_to_right(Align::Center),
                |ui| {
                    ui.set_min_width(90.);
                    ui.colored_label(TEXT, "Video bitrate");
                },
            );
            spin(
                ui,
                ui.available_width().max(100.),
                &mut self.mbps,
                0.0..=1000.,
                3,
                1.,
                " Mbps",
                Some("Auto"),
            )
            .on_hover_text(
                "Target video bitrate in megabits per second. Enter 0 to restore encoder defaults.",
            );
        }
    }

    fn settings(&mut self, ui: &mut Ui, o: &Options, height: f32) {
        // Let a second line of export status borrow space from the form gaps.
        let gap = ((height - 396.) / 11.).floor().clamp(8., 10.);
        ui.spacing_mut().item_spacing = vec2(12., gap);
        self.output(ui, o);
        if self.audio() {
            return;
        }
        divider(ui);
        let (rect, toggle) = ui.allocate_exact_size(vec2(184., 35.), Sense::click());
        if toggle.clicked() {
            self.advanced = !self.advanced;
        }
        let label = "Additional export settings";
        toggle.widget_info(|| {
            WidgetInfo::selected(
                WidgetType::CollapsingHeader,
                ui.is_enabled(),
                self.advanced,
                label,
            )
        });
        icon(
            ui,
            if self.advanced {
                "chevron-down"
            } else {
                "chevron-right"
            },
            Rect::from_center_size(rect.left_center() + vec2(11., 0.), Vec2::splat(18.)),
            TEXT,
        );
        ui.painter().text(
            rect.left_center() + vec2(22., 0.),
            Align2::LEFT_CENTER,
            label,
            body(ui),
            if toggle.hovered() || toggle.has_focus() {
                Color32::WHITE
            } else {
                rgb(0xc6d4e9)
            },
        );
        if !self.advanced {
            return;
        }
        row(ui, "Parallelism", FIELD, |ui| self.parallelism(ui));
        row(ui, "Encoder", SPIN, |ui| self.encoder(ui));
        row(ui, "Transparency", 22., |ui| {
            ui.add_enabled_ui(self.alpha(), |ui| {
                check(ui, &mut self.transparent, "Preserve transparent background")
                    .on_hover_text("Preserves unpainted areas and partial opacity. Remove any full-frame opaque background from the composition. GIF supports binary alpha only.");
            });
        });
        row(ui, "Motion blur", 22., |ui| {
            check(ui, &mut self.blur, "Enable global temporal motion blur")
                .on_hover_text("Blurs the whole composition except explicit node opt-outs. When unchecked, nodes with motion_blur=true still use 8 samples. GPU video export accumulates on the GPU.");
        });
        row(ui, "Blur samples", SPIN, |ui| {
            ui.add_enabled_ui(self.blur, |ui| {
                spin(ui, 100., &mut self.samples, 2..=64, 0, 1., "", None);
            });
        });
        row(ui, "Shutter angle", SPIN, |ui| {
            ui.add_enabled_ui(self.blur, |ui| {
                spin(ui, 100., &mut self.shutter, 0..=360, 0, 1., "°", None);
            });
        });
    }

    fn actions(&mut self, ui: &mut Ui, ready: bool) -> bool {
        let running = self.running();
        ui.horizontal(|ui| {
            if ui
                .add_enabled_ui(!running, |ui| button(ui, "Close", 116., false))
                .inner
                .clicked()
            {
                ui.close();
            }
            ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                let start = ui
                    .add_enabled_ui(ready && !running, |ui| button(ui, "Export", 116., true))
                    .inner;
                if running {
                    if button(ui, "Cancel export", 126., false).clicked() {
                        self.cancel();
                    }
                } else if let Some(done) = &self.completed {
                    let frames = done.format == "frames";
                    if button(ui, "Open directory", 126., false).clicked() {
                        self.opening = Some(reveal(if frames {
                            &done.path
                        } else {
                            done.path.parent().unwrap()
                        }));
                    }
                    if !frames {
                        let audio = matches!(done.format, "mp3" | "wav" | "m4a" | "opus" | "flac");
                        if button(
                            ui,
                            if audio { "Open audio" } else { "Open video" },
                            105.,
                            false,
                        )
                        .clicked()
                        {
                            self.opening = Some(reveal(&done.path));
                        }
                    }
                }
                start.clicked()
            })
            .inner
        })
        .inner
    }

    fn review(&mut self, ui: &mut Ui, o: &Options, ready: bool) -> bool {
        let size = ui.ctx().content_rect().size().min(Vec2::splat(760.));
        ui.set_width(size.x - 48.);
        ui.set_height(size.y - 40.);
        ui.spacing_mut().item_spacing = vec2(14., 14.);
        heading(ui);
        divider(ui);
        ui.add_space(8.);
        let (status, color) = if self.status.is_empty() {
            ("Ready to export.".to_owned(), MUTED)
        } else if self.running() || self.status == "Export canceled." {
            (self.status.clone(), rgb(0xffd84a))
        } else if let Some(done) = &self.completed
            && self.status == "Export complete"
        {
            (format!("Export complete · {}", done.path.display()), MUTED)
        } else {
            (self.status.clone(), rgb(0xff668f))
        };
        let status = ui
            .painter()
            .layout(status, body(ui), color, ui.available_width());
        let status_height = status.size().y.clamp(14., 70.);
        // Keep the footer stationary when sections are closed, and reachable
        // even on short screens or when the renderer reports a long error.
        let form_height = (size.y - 240. - status_height).max(80.);
        ScrollArea::vertical()
            .id_salt("settings")
            .auto_shrink([false, false])
            .max_height(form_height)
            .show(ui, |ui| {
                // Each form control already draws its own disabled colors.
                ui.visuals_mut().disabled_alpha = 1.;
                ui.add_enabled_ui(!self.running(), |ui| self.settings(ui, o, form_height));
            });
        divider(ui);
        ScrollArea::vertical()
            .id_salt("status")
            .max_height(status_height)
            .min_scrolled_height(14.)
            .show(ui, |ui| {
                let (_, area) = ui.allocate_space(status.size());
                ui.painter().galley(area.min, status, color);
            });
        progress(ui, self.progress.max(if self.running() { -1. } else { 0. }));
        self.actions(ui, ready)
    }

    pub fn show(&mut self, ctx: &Context, o: &Options, resources: &Value, ready: bool) {
        if !self.open {
            return;
        }
        if let Some(job) = &self.opening {
            match job.try_recv() {
                Ok(Err(error)) => {
                    self.status = format!("Could not open export: {error}");
                    self.opening = None;
                }
                Ok(Ok(())) | Err(TryRecvError::Disconnected) => self.opening = None,
                Err(TryRecvError::Empty) => ctx.request_repaint_after(Duration::from_millis(100)),
            }
        }
        if self.running() && ctx.input(|i| i.viewport().close_requested()) {
            ctx.send_viewport_cmd(ViewportCommand::CancelClose);
        }
        let response = modal("export", 18).show(ctx, |ui| self.review(ui, o, ready));
        let replacement = if let Some(path) = &self.confirm {
            let prompt = modal("replace", 20).show(ctx, |ui| replace_dialog(ui, path, ready));
            if prompt.should_close() {
                self.confirm = None;
                return;
            }
            if !prompt.inner {
                return;
            }
            self.confirm.take()
        } else {
            if !self.running() && response.should_close() {
                self.open = false;
            }
            if !response.inner {
                return;
            }
            None
        };
        if let Err(error) = self.start(o, resources, replacement.as_deref()) {
            self.status = error;
        }
        ctx.request_repaint();
    }
}

fn replace_dialog(ui: &mut Ui, path: &Path, ready: bool) -> bool {
    ui.set_width(512.);
    ui.set_height(198.);
    ui.spacing_mut().item_spacing = vec2(12., 12.);
    let (_, title) = ui.allocate_space(vec2(ui.available_width(), 26.));
    ui.painter().text(
        title.left_center(),
        Align2::LEFT_CENTER,
        "Replace existing file?",
        bold(22.),
        rgb(0xf1f4fc),
    );
    let name = path.file_name().unwrap_or_default().to_string_lossy();
    let (_, subtitle) = ui.allocate_space(vec2(ui.available_width(), 14.));
    let description = format!("{name} is already at this location.");
    ui.painter().text(
        subtitle.left_center(),
        Align2::LEFT_CENTER,
        elide_middle(ui, &description, &body(ui), subtitle.width()),
        body(ui),
        MUTED,
    );
    let (area, file) = ui.allocate_exact_size(vec2(ui.available_width(), 76.), Sense::hover());
    ui.painter().rect(
        area,
        6.,
        rgb(0x172235),
        Stroke::new(1.0_f32, rgb(0x34465e)),
        StrokeKind::Inside,
    );
    file_icon(
        ui,
        Rect::from_center_size(area.left_center() + vec2(41., 0.), vec2(32., 36.)),
    );
    let name_font = bold(body(ui).size);
    ui.painter().text(
        area.left_center() + vec2(78., -13.),
        Align2::LEFT_CENTER,
        elide_middle(ui, &name, &name_font, 416.),
        name_font,
        TEXT,
    );
    let directory = path.parent().unwrap_or(Path::new("")).to_string_lossy();
    ui.painter().text(
        area.left_center() + vec2(78., 13.),
        Align2::LEFT_CENTER,
        elide_middle(ui, &directory, &body(ui), 416.),
        body(ui),
        MUTED,
    );
    file.on_hover_text(path.display().to_string());
    ui.add_space(8.);
    ui.allocate_ui_with_layout(
        vec2(ui.available_width(), FIELD),
        Layout::right_to_left(Align::Center),
        |ui| {
            let replace = ui
                .add_enabled_ui(ready, |ui| button(ui, "Replace file", 138., true))
                .inner;
            let cancel = button(ui, "Cancel", 138., false);
            if !cancel.has_focus() && !replace.has_focus() {
                cancel.request_focus();
            }
            if cancel.clicked() {
                ui.close();
            }
            replace.clicked()
        },
    )
    .inner
}
