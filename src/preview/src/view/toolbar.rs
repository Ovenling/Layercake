use super::*;

fn action(ui: &Ui, rect: Rect, glyph: &str, label: &str, primary: bool) -> Response {
    let response = ui.interact(rect, ui.id().with(glyph), Sense::click());
    response.widget_info(|| WidgetInfo::labeled(WidgetType::Button, ui.is_enabled(), label));
    let hover = response.hovered() || response.has_focus();
    let (fill, border) = match (primary, hover) {
        (true, true) => (rgb(0x6849ec), rgb(0x927dff)),
        (true, false) => (rgb(0x5638d6), rgb(0x927dff)),
        (false, true) => (rgb(0x17263c), rgb(0x2e486b)),
        (false, false) => (Color32::TRANSPARENT, Color32::TRANSPARENT),
    };
    let p = ui.painter();
    p.rect(
        rect,
        5.,
        fill,
        Stroke::new(1.0_f32, border),
        StrokeKind::Inside,
    );
    let start = rect.left_center() + vec2(if primary { 17. } else { 13. }, 0.);
    let tint = match glyph {
        "power" => rgb(0xff6b72),
        "file-output" => Color32::WHITE,
        _ => TEXT,
    };
    icon(
        ui,
        glyph,
        Rect::from_center_size(start + vec2(11., 0.), Vec2::splat(22.)),
        tint,
    );
    p.text(
        start + vec2(24., 0.),
        Align2::LEFT_CENTER,
        label,
        if primary { bold(12.) } else { regular(12.) },
        if primary || hover {
            Color32::WHITE
        } else {
            rgb(0xc7d2e8)
        },
    );
    response.on_hover_cursor(CursorIcon::PointingHand)
}

impl Preview {
    pub(super) fn header(&mut self, ui: &mut Ui, ctx: &Context) {
        let bar = ui.max_rect();
        ui.painter().hline(
            bar.x_range(),
            bar.bottom() - 0.5,
            Stroke::new(1.0_f32, LINE),
        );
        let y = bar.top() + 28.;
        let left = bar.left() + 28.;
        let brand = "Layercake Preview";
        let brand_right = left + 41. + text_width(ui, brand, &bold(16.));
        let brand_rect = Rect::from_x_y_ranges(left..=brand_right, y - 22.0..=y + 22.);
        let response = ui
            .interact(brand_rect, ui.id().with("app-menu"), Sense::click())
            .on_hover_cursor(CursorIcon::PointingHand)
            .on_hover_text("Project, inspector, guides and About");
        response.widget_info(|| WidgetInfo::labeled(WidgetType::Button, true, brand));
        style::logo(
            ui,
            Rect::from_center_size(pos2(left + 14., y), Vec2::splat(28.)),
        );
        ui.painter().text(
            pos2(left + 41., y),
            Align2::LEFT_CENTER,
            brand,
            bold(16.),
            if response.hovered() {
                Color32::WHITE
            } else {
                rgb(0xeef3ff)
            },
        );
        Popup::menu(&response)
            .width(202.)
            .show(|ui| self.app_menu(ui));

        let mut x = brand_right + 38.;
        let mut commands = ui.new_child(UiBuilder::new().max_rect(bar));
        if self.export.running() {
            commands.disable();
        }
        for (glyph, label, key) in [
            ("folder-open", "Open composition…", "Ctrl+O"),
            ("refresh-cw", "Reload", "F5"),
            ("power", "Quit", "Ctrl+Q"),
        ] {
            commands.painter().vline(
                x + 0.5,
                y - 15.0..=y + 15.,
                Stroke::new(1.0_f32, rgb(0x263a58)),
            );
            x += 9.;
            let width = text_width(ui, label, &regular(12.)).ceil() + 52.;
            let rect = Rect::from_min_size(pos2(x, y - 22.), vec2(width, 44.));
            if action(&commands, rect, glyph, label, false)
                .on_hover_text(key)
                .clicked()
            {
                match glyph {
                    "folder-open" => {
                        if let Some(path) = dialog("lua") {
                            self.open(path, ctx);
                        }
                    }
                    "refresh-cw" => self.reload(ctx),
                    _ => ctx.send_viewport_cmd(ViewportCommand::Close),
                }
            }
            x += width + 8.;
        }
        let label = if self.export.running() {
            "Exporting…"
        } else {
            "Export…"
        };
        let right = bar.right() - 8.;
        let rect = Rect::from_x_y_ranges(
            right - text_width(ui, label, &bold(12.)) - 61.0..=right,
            y - 22.0..=y + 22.,
        );
        if action(ui, rect, "file-output", label, true).clicked() {
            if self.clock.is_some() {
                self.toggle();
            }
            self.export.open = true;
            self.recapture = true;
        }
    }

    fn app_menu(&mut self, ui: &mut Ui) {
        ui.add_enabled_ui(!self.export.running(), |ui| {
            if let Some(path) = self.tools.project(ui, &self.opts.file) {
                self.open(path, ui.ctx());
            }
        });
        ui.menu_button("Inspector", |ui| {
            ui.checkbox(&mut self.view.side, "Show inspector");
            ui.separator();
            for tab in ["Inputs", "Layers", "Stats", "Log"] {
                if ui
                    .selectable_label(self.view.side && self.view.tab == tab, tab)
                    .clicked()
                {
                    self.view.tab = tab;
                    self.view.side = true;
                    self.recapture |= tab == "Layers";
                    ui.close();
                }
            }
        });
        ui.menu_button("Layout", |ui| {
            for (dock, title) in [
                (Dock::Left, "Dock left"),
                (Dock::Right, "Dock right"),
                (Dock::Float, "Float inspector"),
            ] {
                if ui
                    .selectable_value(&mut self.view.dock, dock, title)
                    .clicked()
                {
                    self.view.side = true;
                    ui.close();
                }
            }
        });
        ui.menu_button("Guides", |ui| {
            ui.checkbox(&mut self.view.center, "Center");
            ui.checkbox(&mut self.view.grid, "Thirds");
            ui.checkbox(&mut self.view.safe, "Safe areas");
        });
        if self.info["inputs"]
            .as_object()
            .is_some_and(|m| !m.is_empty())
        {
            ui.separator();
            ui.menu_button("Filter inputs", |ui| {
                ui.set_width(200.);
                ui.add(
                    TextEdit::singleline(&mut self.view.filter)
                        .hint_text("Filter inputs")
                        .desired_width(f32::INFINITY),
                );
                ui.checkbox(&mut self.view.changed, "Overrides only");
                if ui.button("Clear filter").clicked() {
                    self.view.filter.clear();
                    self.view.changed = false;
                }
            });
            if ui
                .add_enabled(!self.export.running(), Button::new("Reset all"))
                .clicked()
            {
                self.draft = json!({});
                ui.close();
            }
        }
        ui.separator();
        if ui.button("About Layercake").clicked() {
            self.view.about = true;
            ui.close();
        }
    }

    pub(super) fn footer(&self, ui: &Ui) {
        let bar = ui.max_rect();
        let p = ui.painter();
        p.hline(bar.x_range(), bar.top() + 0.5, Stroke::new(1.0_f32, LINE));
        let y = bar.center().y + 0.5;
        let mut x = bar.left() + 18.;
        // Reserve the desktop label widths, allowing wider fallback faces to grow.
        for (keys, caption, min_width) in [
            (&["Space"][..], "Play/Pause", 65.),
            (&["←", "→"], "Step", 28.),
            (&["J", "K"], "Seek", 30.),
            (&["F"], "Fit", 15.),
            (&["1"], "Actual Size", 66.),
        ] {
            for &key in keys {
                let width = if key == "Space" { 44. } else { 20. };
                let r = Rect::from_min_size(pos2(x, y - 10.5), vec2(width, 21.));
                p.rect(
                    r,
                    4.,
                    rgb(0x172337),
                    Stroke::new(1.0_f32, rgb(0x31445f)),
                    StrokeKind::Inside,
                );
                p.text(
                    r.center(),
                    Align2::CENTER_CENTER,
                    key,
                    regular(11.),
                    rgb(0xb9c8dd),
                );
                x += width + 4.;
            }
            let bounds = p.text(
                pos2(x, y),
                Align2::LEFT_CENTER,
                caption,
                regular(12.),
                MUTED,
            );
            x += bounds.width().ceil().max(min_width) + 14.;
        }
        let o = &self.opts;
        let format = format!("{:.2} fps | {} × {}", o.fps as f64, o.width, o.height);
        p.text(
            pos2(bar.right() - 24., y),
            Align2::RIGHT_CENTER,
            format,
            regular(12.),
            MUTED,
        );
    }
}
