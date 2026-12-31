use crate::{
    Preview,
    desktop::dialog,
    inputs,
    style::{self, ACCENT, LINE, MUTED, PANEL, TEXT, bold, icon, regular, rgb, text_width},
};
use eframe::egui::*;
use serde_json::{Value, json};

mod canvas;
mod toolbar;
mod transport;

const BACKGROUND: Color32 = rgb(0x080d17);

#[derive(Clone, Copy, PartialEq)]
enum Dock {
    Left,
    Right,
    Float,
}

pub struct View {
    dock: Dock,
    pub tab: &'static str,
    pub scale: u32,
    pub metrics: Value,
    full: bool,
    window_fullscreen: Option<bool>,
    about: bool,
    ruler: crate::timeline::Ruler,
    zoom: f32,
    pan: Vec2,
    center: bool,
    grid: bool,
    safe: bool,
    filter: String,
    changed: bool,
    pub side: bool,
}
impl Default for View {
    fn default() -> Self {
        Self {
            tab: "Inputs",
            dock: Dock::Right,
            scale: 50,
            metrics: Value::Null,
            full: false,
            window_fullscreen: None,
            about: false,
            ruler: Default::default(),
            zoom: -1.,
            pan: Vec2::ZERO,
            center: false,
            grid: false,
            safe: false,
            filter: String::new(),
            changed: false,
            side: false,
        }
    }
}
impl View {
    fn fit(&mut self) {
        self.zoom = 0.;
        self.pan = Vec2::ZERO;
    }
    fn fullscreen(&mut self, ctx: &Context) {
        self.full = !self.full;
        ctx.send_viewport_cmd(ViewportCommand::Fullscreen(self.full));
    }
}

fn licenses(ui: &mut Ui, version: &str) {
    ui.weak("Copyright © 2026 Yan Li");
    ui.strong("Third-party licenses");
    let source = format!(
        "https://github.com/Ovenling/Layercake/releases/download/v{version}/ffmpeg-source.tar.gz"
    );
    ovenling_ui::license_section(
        ui,
        include_str!("../../../packaging/FFmpeg-NOTICE.txt"),
        &[
            ("FFmpeg", "https://ffmpeg.org/"),
            ("LGPLv3", "https://www.gnu.org/licenses/lgpl-3.0.html"),
            ("GPLv3", "https://www.gnu.org/licenses/gpl-3.0.html"),
            ("FFmpeg source", &source),
        ],
    );
    #[cfg(windows)]
    {
        let windows_source = format!(
            "https://github.com/Ovenling/Layercake/releases/download/v{version}/windows-dependency-sources.tar.gz"
        );
        ovenling_ui::license_section(
            ui,
            include_str!("../../../packaging/windows/Windows-NOTICE.txt"),
            &[("Windows dependency sources", &windows_source)],
        );
    }
    if let Ok(exe) = std::env::current_exe()
        && let Some(bin) = exe.parent()
    {
        let path = bin.join(if cfg!(windows) {
            "licenses"
        } else {
            "../share/licenses/layercake"
        });
        if path.is_dir()
            && ui.button("Open licenses folder").clicked()
            && crate::desktop::open(&path).is_err()
        {
            ui.ctx().copy_text(path.display().to_string());
            ovenling_ui::toast(
                ui.ctx(),
                "Couldn’t open the licenses folder. Path copied.",
                ovenling_ui::Severity::Warning,
            );
        }
    }
}

impl Preview {
    pub fn interface(&mut self, ctx: &Context) {
        // A window manager can also enter or leave fullscreen on its own.
        if let Some(full) = ctx.input(|i| i.viewport().fullscreen)
            && self.view.window_fullscreen.replace(full) != Some(full)
        {
            self.view.full = full;
        }
        let key = |k| ctx.input(|i| i.key_pressed(k));
        let command = |k| ctx.input_mut(|i| i.consume_key(Modifiers::COMMAND, k));
        let shortcuts = !self.editors.open()
            && !self.export.open
            && !self.view.about
            && !Popup::is_any_open(ctx);
        if shortcuts {
            if !self.export.running() {
                if let Some(path) =
                    ctx.input(|i| i.raw.dropped_files.first().and_then(|f| f.path.clone()))
                {
                    self.open(path, ctx);
                }
                if command(Key::O)
                    && let Some(path) = dialog("lua")
                {
                    self.open(path, ctx);
                }
                if key(Key::F5) {
                    self.reload(ctx);
                }
            }
            let toggle = ctx.input(|i| {
                i.events.iter().any(|event| {
                    matches!(
                        event,
                        Event::Key {
                            key: Key::F11,
                            pressed: true,
                            repeat: false,
                            ..
                        }
                    )
                })
            });
            if toggle || (self.view.full && key(Key::Escape)) {
                self.view.fullscreen(ctx);
            }
            if command(Key::Q) && !self.export.running() {
                ctx.send_viewport_cmd(ViewportCommand::Close);
            }
            if !ctx.wants_keyboard_input() || self.view.ruler.focused(ctx) {
                if key(Key::Space) {
                    self.toggle();
                }
                let n = self.opts.frame as i64;
                let fps = self.opts.fps as i64;
                for (k, to) in [
                    (Key::ArrowLeft, n - 1),
                    (Key::ArrowRight, n + 1),
                    (Key::J, n - fps),
                    (Key::K, n + fps),
                    (Key::Home, 0),
                    (Key::End, self.opts.duration as i64 - 1),
                ] {
                    if key(k) && !ctx.input(|i| i.modifiers.alt) {
                        self.seek(to);
                    }
                }
                if key(Key::F) {
                    self.view.fit();
                }
                if key(Key::Num1) {
                    self.view.zoom = 1.;
                    self.view.pan = Vec2::ZERO;
                }
            }
        }
        if self.view.about {
            let version =
                option_env!("LAYERCAKE_BUILD_VERSION").unwrap_or(env!("CARGO_PKG_VERSION"));
            if ovenling_ui::about_dialog_with_licenses(
                ctx,
                "Layercake",
                version,
                option_env!("OVENLING_REVISION").unwrap_or("Local build"),
                Some(style::logo_texture(ctx).id()),
                true,
                |ui| licenses(ui, version),
            ) {
                self.view.about = false;
            }
        }
        if !self.view.full {
            TopBottomPanel::top("header")
                .exact_height(58.)
                .show_separator_line(false)
                .frame(Frame::new().fill(PANEL))
                .show(ctx, |ui| self.header(ui, ctx));
            TopBottomPanel::bottom("shortcuts")
                .exact_height(38.)
                .show_separator_line(false)
                .frame(Frame::new().fill(rgb(0x0d1622)))
                .show(ctx, |ui| self.footer(ui));
            if self.view.side {
                self.inspector_panel(ctx, shortcuts && command(Key::Enter));
            }
        }
        CentralPanel::default()
            .frame(Frame::new().fill(BACKGROUND).inner_margin(Margin {
                left: 16,
                top: 8,
                right: 12,
                bottom: 16,
            }))
            .show(ctx, |ui| {
                ui.spacing_mut().item_spacing.y = 14.;
                if !self.error.is_empty() {
                    self.error_banner(ui);
                }
                let body = ui.available_rect_before_wrap();
                let toolbar = body.with_max_y(body.top() + 36.);
                let transport = body.with_min_y(body.bottom() - 150.);
                let canvas = body
                    .with_min_y(toolbar.bottom() + 14.)
                    .with_max_y(transport.top() - 14.);
                self.canvas_toolbar(ui, toolbar);
                self.canvas(ui, canvas);
                self.transport(ui, transport);
            });
    }

    fn error_banner(&mut self, ui: &mut Ui) {
        let banner = ScrollArea::vertical()
            .id_salt("preview-errors")
            .max_height(88.)
            .auto_shrink([false, true])
            .show(ui, |ui| {
                ui.set_max_width((ui.available_width() - 28.).max(1.));
                ui.colored_label(rgb(0xffdbe7), &self.error);
            });
        let rect = banner.inner_rect;
        let close = ui.interact(
            Rect::from_min_size(
                rect.right_top() - vec2(22., 0.),
                vec2(22., rect.height().min(22.)),
            ),
            ui.id().with("dismiss-error"),
            Sense::click(),
        );
        close.widget_info(|| WidgetInfo::labeled(WidgetType::Button, true, "Dismiss"));
        if ui.rect_contains_pointer(rect) || close.has_focus() {
            ui.painter().text(
                close.rect.center(),
                Align2::CENTER_CENTER,
                "×",
                regular(16.),
                TEXT,
            );
        }
        if close.on_hover_text("Dismiss").clicked() {
            self.error.clear();
        }
    }

    fn inspector_panel(&mut self, ctx: &Context, apply: bool) {
        if self.view.dock == Dock::Float {
            let mut visible = true;
            Window::new("Inspector")
                .open(&mut visible)
                .default_size(vec2(390., 500.))
                .min_width(320.)
                .show(ctx, |ui| self.sidebar(ui, apply));
            self.view.side = visible;
            return;
        }
        let left = self.view.dock == Dock::Left;
        let side = if left {
            SidePanel::left("sidebar-left")
        } else {
            SidePanel::right("sidebar")
        };
        // Leave room for the 560-point canvas, its margins, and the dock splitter.
        let max = (ctx.content_rect().width() - 588.).clamp(396., 526.);
        side.default_width(396.)
            .width_range(396.0..=max)
            .frame(Frame::new().fill(PANEL))
            .show_separator_line(false)
            .show(ctx, |ui| {
                let area = ui.max_rect();
                let (grip, panel) = if left {
                    (
                        area.with_min_x(area.right() - 6.),
                        area.with_max_x(area.right() - 7.),
                    )
                } else {
                    (
                        area.with_max_x(area.left() + 6.),
                        area.with_min_x(area.left() + 7.),
                    )
                };
                ui.painter().rect_filled(grip, 0., BACKGROUND);
                let x = if left {
                    grip.left() - 0.5
                } else {
                    grip.right() + 0.5
                };
                ui.painter()
                    .vline(x, area.y_range(), Stroke::new(1.0_f32, LINE));
                for n in -2..=2 {
                    ui.painter().circle_filled(
                        grip.center() + vec2(0., n as f32 * 3.),
                        0.8,
                        rgb(0x65738a),
                    );
                }
                let mut panel_ui =
                    ui.new_child(UiBuilder::new().max_rect(panel.with_min_y(panel.top() + 14.)));
                self.sidebar(&mut panel_ui, apply);
            });
    }

    fn sidebar(&mut self, ui: &mut Ui, apply: bool) {
        let inputs = self.view.tab == "Inputs";
        let scroll = ScrollArea::vertical()
            .id_salt(self.view.tab)
            .auto_shrink([false, false]);
        style::scroll_list(ui, scroll, |ui| {
            Frame::new()
                .inner_margin(Margin {
                    top: 0,
                    left: 12,
                    right: 12,
                    bottom: 12,
                })
                .show(ui, |ui| {
                    ui.set_width(ui.available_width());
                    if inputs {
                        ui.spacing_mut().item_spacing.y = 0.;
                    }
                    self.sidebar_contents(ui, apply);
                });
        });
    }

    fn sidebar_contents(&mut self, ui: &mut Ui, apply: bool) {
        match self.view.tab {
            "Layers" => {
                self.recapture |=
                    crate::inspector::layers(ui, &self.inspector, &mut self.session.selected);
            }
            "Log" => self.tools.diagnostics(ui),
            "Stats" => {
                self.tools.stats(ui, self.opts.fps);
                ui.heading("Frame timings");
                for (k, v) in self.view.metrics.as_object().into_iter().flatten() {
                    if [
                        "apply",
                        "polish",
                        "resolve",
                        "composite",
                        "gpu",
                        "readback",
                        "total",
                    ]
                    .contains(&k.as_str())
                    {
                        let ms = v.as_f64().unwrap_or(-1.);
                        if ms >= 0. {
                            ui.label(format!("{k}  {ms:.2} ms"));
                            ui.add(
                                ProgressBar::new((ms * self.opts.fps as f64 / 1000.) as f32)
                                    .fill(ACCENT)
                                    .desired_height(4.),
                            );
                        }
                    }
                }
                ui.collapsing("Renderer counters", |ui| {
                    for (k, v) in self.view.metrics.as_object().into_iter().flatten() {
                        ui.label(format!("{k}  {v}"));
                    }
                });
                ui.collapsing("Lua host", |ui| {
                    for (k, v) in self.info["metrics"].as_object().into_iter().flatten() {
                        ui.label(format!("{k}  {v}"));
                    }
                });
            }
            _ => {
                if self.info["inputs"].as_object().is_none_or(|m| m.is_empty()) {
                    ui.strong("Composition");
                    ui.label(format!(
                        "{} × {}   ·   {} fps",
                        self.opts.width, self.opts.height, self.opts.fps
                    ));
                    ui.label(format!(
                        "{} frames   ·   {:.2} s",
                        self.opts.duration,
                        self.opts.duration as f64 / self.opts.fps as f64
                    ));
                    ui.separator();
                    ui.weak("This composition has no editable inputs.");
                } else {
                    ui.add_enabled_ui(!self.export.running(), |ui| {
                        if apply {
                            self.apply_at = Some(std::time::Instant::now());
                        }
                        inputs::Form {
                            media: &mut self.media,
                            editors: &mut self.editors,
                            filter: &self.view.filter.to_lowercase(),
                            changed: self.view.changed,
                        }
                        .fields(
                            ui,
                            &self.info["inputs"],
                            &mut self.draft,
                            &Value::Null,
                            "",
                        );
                    });
                }
            }
        }
    }
}
