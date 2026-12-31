use super::*;
use crate::style::{BAR, scrollbar};
use layercake_engine::export::SCALES;

const GUTTER: f32 = 18.;

fn canvas_button(ui: &Ui, rect: Rect, id: &str, label: &str) -> Response {
    let response = ui.interact(rect, ui.id().with(id), Sense::click());
    response.widget_info(|| {
        WidgetInfo::labeled(
            if id == "fullscreen" {
                WidgetType::Button
            } else {
                WidgetType::ComboBox
            },
            true,
            label,
        )
    });
    let (fill, border) = if response.is_pointer_button_down_on() {
        (rgb(0x2b4770), rgb(0x49658c))
    } else if response.hovered() {
        (rgb(0x213653), rgb(0x49658c))
    } else {
        (rgb(0x121f30), rgb(0x30435e))
    };
    let border = if response.has_focus()
        || Popup::is_id_open(ui.ctx(), Popup::default_response_id(&response))
    {
        rgb(0xa68cff)
    } else {
        border
    };
    ui.painter().rect(
        rect,
        5.,
        fill,
        Stroke::new(1.0_f32, border),
        StrokeKind::Inside,
    );
    if id != "fullscreen" {
        ui.painter().text(
            rect.left_center() + vec2(11., 0.),
            Align2::LEFT_CENTER,
            label,
            regular(12.),
            TEXT,
        );
        icon(
            ui,
            "chevron-down",
            Rect::from_center_size(rect.right_center() - vec2(18., 0.), Vec2::splat(16.)),
            rgb(0xdbe4f4),
        );
    }
    response.on_hover_cursor(CursorIcon::PointingHand)
}

fn menu(response: &Response) -> Popup<'_> {
    Popup::menu(response).gap(4.).frame(
        Frame::new()
            .fill(rgb(0x101b2c))
            .stroke(Stroke::new(1.0_f32, rgb(0x30435e)))
            .corner_radius(6.)
            .inner_margin(3),
    )
}

impl View {
    fn sizing_menu(&mut self, ui: &mut Ui, rect: Rect, mode: &str) {
        let response = canvas_button(ui, rect, "canvas-view", mode).on_hover_text(
            "How the composition fits the canvas. Independent of preview render resolution.",
        );
        menu(&response).width(278.).show(|ui| {
            ui.spacing_mut().item_spacing.y = 0.;
            let over_menu = ui.rect_contains_pointer(ui.max_rect());
            for (value, label, help) in [
                (0., "Fit area", "Scale to fit the available area"),
                (1., "100%", "Original size; scroll if needed"),
                (
                    -1.,
                    "Fit up to 100%",
                    "Shrink to fit; otherwise center at original size",
                ),
            ] {
                let (rect, r) = ui.allocate_exact_size(vec2(270., 70.), Sense::click());
                r.widget_info(|| {
                    WidgetInfo::selected(
                        WidgetType::SelectableLabel,
                        true,
                        self.zoom == value,
                        label,
                    )
                });
                let p = ui.painter();
                if r.hovered() || r.has_focus() || (!over_menu && self.zoom == value) {
                    p.rect_filled(rect, 0., rgb(0x1a2a40));
                }
                p.text(
                    rect.min + vec2(14., 21.),
                    Align2::LEFT_CENTER,
                    label,
                    bold(12.),
                    TEXT,
                );
                let text = p.layout(help.into(), regular(12.), rgb(0x91a4c0), rect.width() - 32.);
                p.galley(rect.min + vec2(14., 33.), text, TEXT);
                if self.zoom == value {
                    icon(
                        ui,
                        "check",
                        Rect::from_min_size(rect.right_top() + vec2(-33., 12.), Vec2::splat(20.)),
                        rgb(0xb7a8ff),
                    );
                }
                if value >= 0. {
                    p.hline(
                        rect.left() + 14.0..=rect.right() - 14.,
                        rect.bottom() - 0.5,
                        Stroke::new(1.0_f32, rgb(0x26364b)),
                    );
                }
                if r.clicked() {
                    self.zoom = value;
                    self.pan = Vec2::ZERO;
                    ui.close();
                }
            }
        });
    }

    fn resolution_menu(&mut self, ui: &Ui, rect: Rect) -> bool {
        let old = self.scale;
        let display = |n| format!("Preview resolution: {n}%");
        let response = canvas_button(ui, rect, "resolution", &display(old))
            .on_hover_text(format!("Render previews at {old}% of the composition's dimensions. Export resolution is unchanged."));
        // Open over the button with the current resolution under the cursor.
        const ROW: f32 = 22.;
        let index = SCALES.iter().position(|n| *n == old).unwrap_or_default();
        let start = (rect.top() - index as f32 * ROW).max(ui.ctx().content_rect().top());
        Popup::menu(&response)
            .at_position(pos2(rect.left(), start))
            .align_alternatives(&[])
            .frame(
                Frame::new()
                    .inner_margin(3)
                    .fill(rgb(0x101b2c))
                    .stroke(Stroke::new(1.0_f32, rgb(0x30435e))),
            )
            .width(rect.width())
            .show(|ui| {
                ui.spacing_mut().item_spacing.y = 0.;
                for scale in SCALES {
                    let (r, choice) =
                        ui.allocate_exact_size(vec2(rect.width() - 8., ROW), Sense::click());
                    let label = display(scale);
                    let selected = old == scale;
                    choice.widget_info(|| {
                        WidgetInfo::selected(WidgetType::SelectableLabel, true, selected, &label)
                    });
                    if choice.hovered() || choice.has_focus() {
                        ui.painter().rect_filled(r, 0., rgb(0x1a2a40));
                    } else if selected {
                        ui.painter().rect(
                            r,
                            0.,
                            rgb(0x121f30),
                            Stroke::new(1.0_f32, rgb(0x0e1926)),
                            StrokeKind::Inside,
                        );
                    }
                    ui.painter().text(
                        r.left_center() + vec2(7., 0.),
                        Align2::LEFT_CENTER,
                        label,
                        regular(12.),
                        TEXT,
                    );
                    if choice.clicked() {
                        self.scale = scale;
                        ui.close();
                    }
                }
            });
        self.scale != old
    }

    fn guides(&self, p: &Painter, r: Rect) {
        for (on, t) in [
            (self.center, 0.5),
            (self.grid, 1. / 3.),
            (self.grid, 2. / 3.),
        ] {
            if on {
                let stroke = Stroke::new(
                    1.0_f32,
                    if t == 0.5 {
                        Color32::from_rgba_unmultiplied(72, 220, 255, 175)
                    } else {
                        Color32::from_rgba_unmultiplied(122, 105, 255, 115)
                    },
                );
                p.vline(r.left() + t * r.width(), r.y_range(), stroke);
                p.hline(r.x_range(), r.top() + t * r.height(), stroke);
            }
        }
        if self.safe {
            let stroke = Stroke::new(1.0_f32, Color32::from_rgba_unmultiplied(255, 210, 76, 160));
            for f in [0.8, 0.9] {
                let a = Rect::from_center_size(r.center(), r.size() * f);
                p.extend(Shape::dashed_line(
                    &[a.min, a.right_top(), a.max, a.left_bottom(), a.min],
                    stroke,
                    4.,
                    2.,
                ));
            }
        }
    }
}

impl Preview {
    pub(super) fn canvas_toolbar(&mut self, ui: &mut Ui, row: Rect) {
        let fullscreen = row.with_min_x(row.right() - 36.);
        let (glyph, hint) = if self.view.full {
            ("minimize", "Exit canvas fullscreen (F11 or Esc)")
        } else {
            ("maximize", "Enter canvas fullscreen (F11)")
        };
        let toggle = canvas_button(ui, fullscreen, "fullscreen", hint).on_hover_text(hint);
        icon(ui, glyph, fullscreen.shrink(8.), TEXT);
        if toggle.clicked() {
            self.view.fullscreen(ui.ctx());
        }

        let width = text_width(ui, "Preview resolution: 400%", &regular(12.)).round() + 45.;
        let right = fullscreen.left() - 8.;
        let resolution = row.with_min_x(right - width).with_max_x(right);
        self.recapture |= self.view.resolution_menu(ui, resolution);

        let mode = match self.view.zoom {
            z if z < 0. => "View: Fit up to 100%".to_owned(),
            0. => "View: Fit".to_owned(),
            z => format!("View: {:.0}%", z * 100.),
        };
        let width = (text_width(ui, &mode, &regular(12.)).round() + 45.).max(120.);
        let right = resolution.left() - 8.;
        let sizing = row.with_min_x(right - width).with_max_x(right);
        self.view.sizing_menu(ui, sizing, &mode);

        let name = row.with_max_x(sizing.left() - 8.).shrink2(vec2(8., 0.));
        if name.is_positive() {
            let file = self.opts.file.file_name().unwrap().to_string_lossy();
            let title = style::elide_middle(ui, &file, &bold(14.), name.width());
            ui.painter_at(name).text(
                name.left_center(),
                Align2::LEFT_CENTER,
                title,
                bold(14.),
                rgb(0xedf2fa),
            );
            ui.interact(name, ui.id().with("filename"), Sense::hover())
                .on_hover_text(self.opts.file.display().to_string());
        }
    }

    pub(super) fn canvas(&mut self, ui: &mut Ui, area: Rect) {
        if !area.is_positive() {
            return;
        }
        let size = vec2(self.opts.width as f32, self.opts.height as f32);
        let response = ui.interact(area, ui.id().with("canvas"), Sense::click_and_drag());
        if response.double_clicked() {
            self.view.fit();
        }
        let fit = ((area.size() - Vec2::splat(2. * GUTTER)) / size)
            .min_elem()
            .max(0.001);
        let scale = match self.view.zoom {
            z if z < 0. => fit.min(1.),
            0. => fit,
            z => z,
        };
        let mut extent = size * scale;
        if response.dragged() {
            self.view.pan -= response.drag_delta();
        }
        if let Some(pos) = response.hover_pos() {
            let factor = ui.input(|i| i.zoom_delta() * (i.smooth_scroll_delta.y * 0.003).exp());
            if factor != 1. {
                let next = (scale * factor).clamp(0.005, 64.);
                let anchor = pos - area.min;
                let origin =
                    ((area.size() - extent) * 0.5).max(Vec2::splat(GUTTER)) - self.view.pan;
                self.view.pan = (anchor - origin) * (next / scale) - anchor + Vec2::splat(GUTTER);
                self.view.zoom = next;
                extent = size * next;
            }
        }
        let content = extent + Vec2::splat(2. * GUTTER);
        let mut viewport = area;
        if self.view.zoom > 0. {
            // Each bar can reduce the opposite dimension enough to need the other.
            for _ in 0..2 {
                if content.y > viewport.height() {
                    viewport.max.x = area.right() - BAR;
                }
                if content.x > viewport.width() {
                    viewport.max.y = area.bottom() - BAR;
                }
            }
        }
        self.view.pan = self
            .view
            .pan
            .clamp(Vec2::ZERO, (content - viewport.size()).max(Vec2::ZERO));
        if viewport.width() < area.width() {
            let rail = viewport
                .with_min_x(viewport.right())
                .with_max_x(area.right());
            scrollbar(ui, rail, 1, content.y, &mut self.view.pan.y);
        }
        if viewport.height() < area.height() {
            let rail = viewport
                .with_min_y(viewport.bottom())
                .with_max_y(area.bottom());
            scrollbar(ui, rail, 0, content.x, &mut self.view.pan.x);
        }
        let start = viewport.min + ((viewport.size() - extent) * 0.5).max(Vec2::splat(GUTTER))
            - self.view.pan;
        let r = Rect::from_min_size(start, extent);
        let p = ui.painter_at(viewport);
        p.rect_filled(viewport, 0., rgb(0x090c13));
        p.rect(
            r.expand(1.),
            3.,
            rgb(0x05070b),
            Stroke::new(1.0_f32, rgb(0x343b50)),
            StrokeKind::Middle,
        );
        if let Some(texture) = &self.texture {
            p.image(
                texture.id(),
                r,
                Rect::from_min_max(Pos2::ZERO, pos2(1., 1.)),
                Color32::WHITE,
            );
            self.view.guides(&p.with_clip_rect(r), r);
        } else {
            let message = if self.failed && self.error.starts_with("Compilation failed") {
                "Lua Preview host stopped."
            } else if self.failed && self.error.is_empty() {
                "Preview stopped. Reload to restart."
            } else if self.error.is_empty() {
                "Compiling Lua preview…"
            } else {
                self.error
                    .split_once('\n')
                    .map_or(self.error.as_str(), |(_, s)| s)
            };
            let text = p.layout(
                message.into(),
                regular(12.),
                rgb(0x8790a6),
                (r.width() - 80.).max(1.),
            );
            p.with_clip_rect(r)
                .galley(r.center() - text.size() / 2., text, TEXT);
        }
    }
}
