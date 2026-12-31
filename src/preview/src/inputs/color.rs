//! Color inputs store straight ARGB. Keep RGB independent of opacity so an
//! entirely transparent swatch can be made opaque without losing its hue.
use super::{TEXT, button, controls, regular, rgb};
use eframe::egui::*;

fn parse(text: &str) -> Option<[u8; 4]> {
    let text = text.trim();
    if !text.is_empty() && text.bytes().all(|b| b.is_ascii_hexdigit()) {
        layercake_engine::parse_color(&format!("#{text}"))
    } else {
        layercake_engine::parse_color(text)
    }
}

fn hex([r, g, b, a]: [u8; 4]) -> String {
    if a == 255 {
        format!("#{r:02x}{g:02x}{b:02x}")
    } else {
        format!("#{a:02x}{r:02x}{g:02x}{b:02x}")
    }
}

pub(super) fn swatch(ui: &mut Ui, text: &mut String) {
    let (rect, response) = ui.allocate_exact_size(vec2(34., 32.), Sense::click());
    let response = response.on_hover_text("Choose color");
    response.widget_info(|| {
        WidgetInfo::labeled(WidgetType::ColorButton, ui.is_enabled(), "Choose color")
    });
    let fill = if response.is_pointer_button_down_on() {
        rgb(0x1c2432)
    } else if response.hovered() || response.has_focus() {
        rgb(0x303b50)
    } else {
        rgb(0x242c3b)
    };
    ui.painter().rect(
        rect,
        4,
        fill,
        Stroke::new(1f32, rgb(0x3b4659)),
        StrokeKind::Inside,
    );
    let current = parse(text);
    if let Some([r, g, b, a]) = current {
        ui.painter().rect_filled(
            Rect::from_center_size(rect.center(), Vec2::splat(22.)),
            0,
            Color32::from_rgba_unmultiplied(r, g, b, a),
        );
    }
    let id = response.id.with("picker");
    let popup = Popup::from_toggle_button_response(&response)
        .align(RectAlign::LEFT_START)
        .align_alternatives(&[RectAlign::RIGHT_START])
        .gap(8.)
        .close_behavior(PopupCloseBehavior::CloseOnClickOutside)
        .frame(
            Frame::new()
                .fill(rgb(0x101928))
                .corner_radius(10)
                .stroke(Stroke::new(1f32, rgb(0x62799e))),
        );
    popup.show(|ui| {
        let mut picker = ui
            .data(|m| m.get_temp::<Picker>(id))
            .filter(|_| !response.clicked())
            .unwrap_or_else(|| Picker::from_rgba(current.unwrap_or([255; 4])));
        let old = picker.rgba();
        picker.show(ui);
        let next = picker.rgba();
        if old != next {
            *text = hex(next);
        }
        ui.data_mut(|m| m.insert_temp(id, picker));
    });
}

#[derive(Clone)]
struct Picker {
    hsv: (f32, f32, f32),
    opacity: u8,
    html: String,
    selected: usize,
}

// The plane spans 360 hue steps horizontally and 256 saturation steps
// vertically. Sampling and painting share the same integer coordinate grid.
const PLANE: [usize; 2] = [220, 200];

fn plane_position(x: usize, y: usize) -> (f32, f32) {
    let [width, height] = PLANE;
    let hue = (360 - x.min(width - 1) * 360 / (width - 1)).min(359);
    let sat = 255 - y.min(height - 1) * 255 / (height - 1);
    (hue as f32 / 360., sat as f32 / 255.)
}

fn color_plane(ctx: &Context) -> TextureHandle {
    let id = Id::new("hue-saturation-plane");
    if let Some(texture) = ctx.data(|m| m.get_temp(id)) {
        return texture;
    }
    let [width, height] = PLANE;
    let mut pixels = Vec::with_capacity(width * height);
    for y in 0..height {
        for x in 0..width {
            let (h, s) = plane_position(x, y);
            let [r, g, b] =
                ecolor::rgb_from_hsv((h, s, 200. / 255.)).map(|x| (x * 255.).round() as u8);
            pixels.push(Color32::from_rgb(r, g, b));
        }
    }
    let texture = ctx.load_texture(
        "Hue and saturation",
        ColorImage::new(PLANE, pixels),
        TextureOptions::LINEAR,
    );
    ctx.data_mut(|m| m.insert_temp(id, texture.clone()));
    texture
}

impl Picker {
    fn from_rgba([r, g, b, a]: [u8; 4]) -> Self {
        Self {
            hsv: ecolor::hsv_from_rgb([r, g, b].map(|v| v as f32 / 255.)),
            opacity: a,
            html: hex([r, g, b, 255]),
            selected: 0,
        }
    }
    fn rgba(&self) -> [u8; 4] {
        let [r, g, b] = ecolor::rgb_from_hsv(self.hsv).map(|v| (v * 255.).round() as u8);
        [r, g, b, self.opacity]
    }
    fn update(&mut self, [r, g, b]: [u8; 3]) {
        self.hsv = ecolor::hsv_from_rgb([r, g, b].map(|v| v as f32 / 255.));
    }
    fn show(&mut self, ui: &mut Ui) {
        let (_, rect) = ui.allocate_space(vec2(559., 425.));
        let origin = rect.min - vec2(1., 1.);
        let block = |x, y, w, h| Rect::from_min_size(origin + vec2(x, y), vec2(w, h));
        let before = self.rgba();
        self.palette(ui, origin);
        let square = block(250., 23., 222., 202.);
        let plane = square.shrink(1.);
        let response = ui.interact(square, ui.id().with("hue"), Sense::click_and_drag());
        if let Some(pos) = super::slider_pointer(&response) {
            let pos = pos - plane.min;
            (self.hsv.0, self.hsv.1) = plane_position(pos.x as usize, pos.y as usize);
        }
        let p = ui.painter();
        p.image(
            color_plane(ui.ctx()).id(),
            plane,
            Rect::from_min_max(Pos2::ZERO, pos2(1., 1.)),
            Color32::WHITE,
        );
        bevel(p, square);
        let (h, s, v) = self.hsv;
        let h = (h * 360.).floor() / 360.;
        let s = (s * 255.).round() / 255.;
        let cross = plane.min + ((plane.size() - Vec2::splat(1.)) * vec2(1. - h, 1. - s)).floor();
        let p = ui.painter_at(plane);
        p.hline(
            cross.x - 10.0..=cross.x + 10.,
            cross.y,
            Stroke::new(2f32, Color32::BLACK),
        );
        p.vline(
            cross.x,
            cross.y - 10.0..=cross.y + 10.,
            Stroke::new(2f32, Color32::BLACK),
        );
        let [r, g, b] = ecolor::rgb_from_hsv((h, s, 1.)).map(|x| (x * 255.).round() as u8);
        self.hsv.2 = bar(
            ui,
            block(474., 23., 15., 202.),
            v,
            Color32::from_rgb(r, g, b),
            false,
        );
        let [r, g, b, _] = self.rgba();
        self.opacity = (bar(
            ui,
            block(496., 23., 14., 202.),
            self.opacity as f32 / 255.,
            Color32::from_rgb(r, g, b),
            true,
        ) * 255.)
            .round() as u8;
        let preview = block(250., 246., 60., 161.);
        ui.painter()
            .rect_filled(preview, 0, Color32::from_rgb(r, g, b));
        bevel(ui.painter(), preview);
        let (h, s, v) = self.hsv;
        let mut hsv = [
            (h * 360.).floor() as i32,
            (s * 255.).round() as i32,
            (v * 255.).round() as i32,
        ];
        let mut channels = [i32::from(r), i32::from(g), i32::from(b)];
        for index in 0..3 {
            let y = 246. + index as f32 * 41.;
            let max = if index == 0 { 359 } else { 255 };
            if channel(
                ui,
                block(360., y, 64., 35.),
                ["Hu&e:", "&Sat:", "&Val:"][index],
                &mut hsv[index],
                max,
            ) {
                self.hsv = (
                    hsv[0] as f32 / 360.,
                    hsv[1] as f32 / 255.,
                    hsv[2] as f32 / 255.,
                );
            }
            if channel(
                ui,
                block(477., y, 64., 35.),
                ["&Red:", "&Green:", "Bl&ue:"][index],
                &mut channels[index],
                255,
            ) {
                self.update(channels.map(|n| n as u8));
            }
        }
        if self.rgba() != before {
            let [r, g, b, _] = self.rgba();
            self.html = hex([r, g, b, 255]);
        }
        let html = block(360., 375., 139., 32.);
        let response = line(ui, html, "&HTML:", &mut self.html);
        if response.changed()
            && let Some([r, g, b, _]) = parse(&self.html)
        {
            self.update([r, g, b]);
        }
        if response.lost_focus() {
            let [r, g, b, _] = self.rgba();
            self.html = hex([r, g, b, 255]);
        }
    }
    fn palette(&mut self, ui: &Ui, origin: Pos2) {
        let id = Id::new("custom-colors");
        let mut custom = ui
            .data(|m| m.get_temp::<[[u8; 3]; 16]>(id))
            .unwrap_or([[255; 3]; 16]);
        for (title, y, rows) in [("&Basic colors", 14., 6), ("&Custom colors", 302., 2)] {
            let focus = mnemonic(ui, origin + vec2(14., y), Align2::LEFT_TOP, title);
            for row in 0..rows {
                for col in 0..8 {
                    let i = row * 8 + col;
                    let value = if rows == 2 {
                        custom[i]
                    } else {
                        [
                            (col % 2 * 170 + row / 3 * 85) as u8,
                            (col / 2 * 85) as u8,
                            ((row % 3) * 255 / 2) as u8,
                        ]
                    };
                    let rect = Rect::from_min_size(
                        origin + vec2(17. + col as f32 * 28., y + 23. + row as f32 * 24.),
                        vec2(22., 18.),
                    );
                    let response =
                        ui.interact(rect.expand(2.), ui.id().with((title, i)), Sense::click());
                    if focus && i == 0 {
                        response.request_focus();
                    }
                    if response.clicked() {
                        self.update(value);
                        if rows == 2 {
                            self.selected = i;
                        }
                    }
                    let [r, g, b] = value;
                    ui.painter().rect(
                        rect,
                        0,
                        Color32::from_rgb(r, g, b),
                        Stroke::new(1f32, rgb(0x0d0f16)),
                        StrokeKind::Inside,
                    );
                    if response.hovered() || response.has_focus() {
                        ui.painter().rect_stroke(
                            rect.expand(2.),
                            0,
                            Stroke::new(1f32, TEXT),
                            StrokeKind::Inside,
                        );
                    }
                }
            }
        }
        let add = Rect::from_min_size(origin + vec2(14., 376.), vec2(224., 31.));
        if button(ui, add, "Add to Custom Colors", false).clicked() {
            let [r, g, b, _] = self.rgba();
            custom[self.selected] = [r, g, b];
            self.selected = (self.selected + 1) % custom.len();
            ui.data_mut(|m| m.insert_temp(id, custom));
        }
    }
}

fn bevel(p: &Painter, rect: Rect) {
    p.rect_stroke(
        rect,
        0,
        Stroke::new(1f32, rgb(0x9f9f9f)),
        StrokeKind::Inside,
    );
    p.vline(
        rect.right() - 0.5,
        rect.y_range(),
        Stroke::new(1f32, Color32::WHITE),
    );
    p.hline(
        rect.x_range(),
        rect.bottom() - 0.5,
        Stroke::new(1f32, Color32::WHITE),
    );
}

fn bar(ui: &Ui, rect: Rect, value: f32, color: Color32, alpha: bool) -> f32 {
    if !alpha {
        ui.painter()
            .rect_filled(rect.with_max_x(rect.right() + 5.), 0, rgb(0x11141d));
    }
    let response = ui.interact(
        rect.with_max_x(rect.right() + 6.),
        ui.id().with(("bar", alpha)),
        Sense::click_and_drag(),
    );
    let value = if let Some(pos) = super::slider_pointer(&response) {
        ((rect.bottom() - pos.y) / rect.height()).clamp(0., 1.)
    } else {
        value
    };
    let p = ui.painter_at(rect);
    let bottom = if alpha {
        for row in 0..34 {
            for column in 0..3 {
                let cell = Rect::from_min_size(
                    rect.min + vec2(column as f32 * 6., row as f32 * 6.),
                    Vec2::splat(6.),
                );
                p.rect_filled(
                    cell,
                    0,
                    if (row + column) % 2 == 0 {
                        Color32::WHITE
                    } else {
                        rgb(0xb8bdc6)
                    },
                );
            }
        }
        response.on_hover_text(format!("Opacity: {:.0}%", value * 100.));
        Color32::TRANSPARENT
    } else {
        Color32::BLACK
    };
    let mut mesh = Mesh::default();
    mesh.colored_vertex(rect.left_top(), color);
    mesh.colored_vertex(rect.right_top(), color);
    mesh.colored_vertex(rect.left_bottom(), bottom);
    mesh.colored_vertex(rect.right_bottom(), bottom);
    mesh.add_triangle(0, 1, 2);
    mesh.add_triangle(1, 2, 3);
    p.add(Shape::mesh(mesh));
    if alpha {
        let edge = Stroke::new(1f32, Color32::from_rgba_unmultiplied(119, 127, 140, 128));
        p.rect_stroke(rect, 0, edge, StrokeKind::Inside);
        p.vline(rect.right() - 1.5, rect.y_range(), edge);
        p.hline(rect.x_range(), rect.bottom() - 1.5, edge);
    } else {
        bevel(&p, rect);
    }
    let marker = pos2(
        rect.right(),
        (rect.bottom() - value * rect.height()).clamp(rect.top() + 3., rect.bottom() - 3.),
    );
    ui.painter().add(Shape::convex_polygon(
        vec![marker, marker + vec2(6., -5.), marker + vec2(6., 5.)],
        Color32::WHITE,
        Stroke::NONE,
    ));
    value
}

fn mnemonic(ui: &Ui, at: Pos2, align: Align2, label: &str) -> bool {
    let (prefix, rest) = label.split_once('&').unwrap();
    let font = regular(12.);
    let rect = ui
        .painter()
        .text(at, align, format!("{prefix}{rest}"), font.clone(), TEXT);
    let letter = &rest[..1];
    let x = rect.left() + crate::style::text_width(ui, prefix, &font);
    ui.painter().hline(
        x..=x + crate::style::text_width(ui, letter, &font),
        rect.bottom() - 1.5,
        Stroke::new(1f32, TEXT),
    );
    let key = Key::from_name(&letter.to_ascii_uppercase()).unwrap();
    ui.input_mut(|input| input.consume_key(Modifiers::ALT, key))
}

fn line(ui: &mut Ui, rect: Rect, label: &str, text: &mut String) -> Response {
    let focus = mnemonic(
        ui,
        rect.left_center() - vec2(6., 0.),
        Align2::RIGHT_CENTER,
        label,
    );
    let mut editor = ui.new_child(UiBuilder::new().max_rect(rect).id_salt(label));
    let response = controls::line(&mut editor, rect.size(), text, "");
    if focus {
        response.request_focus();
    }
    response
}

fn channel(ui: &mut Ui, rect: Rect, label: &str, value: &mut i32, max: i32) -> bool {
    let id = ui.id().with(("channel", label));
    let mut text = ui
        .data_mut(|m| m.remove_temp::<String>(id))
        .unwrap_or_else(|| value.to_string());
    let response = line(ui, rect, label, &mut text);
    let before = *value;
    if response.changed()
        && let Ok(n) = text.parse::<i32>()
    {
        *value = n.clamp(0, max);
    }
    if response.has_focus() {
        let delta = ui.input_mut(|input| {
            i32::from(input.consume_key(Modifiers::NONE, Key::ArrowUp))
                - i32::from(input.consume_key(Modifiers::NONE, Key::ArrowDown))
        });
        if delta != 0 {
            *value = (*value + delta).clamp(0, max);
            text = value.to_string();
        }
        ui.data_mut(|m| m.insert_temp(id, text));
    }
    *value != before
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn palette_and_opacity_preserve_straight_argb() {
        for color in ["#64e4ce", "#00ff00aa", "#80c74bed", "#000000", "#ffffff"] {
            let picker = Picker::from_rgba(parse(color).unwrap());
            assert_eq!(hex(picker.rgba()), color);
        }
        let mut picker = Picker::from_rgba(parse("#0064e4ce").unwrap());
        picker.update([170, 85, 255]);
        assert_eq!(hex(picker.rgba()), "#00aa55ff");
        picker.opacity = 255;
        assert_eq!(hex(picker.rgba()), "#aa55ff");
        assert_eq!(parse("#abc"), Some([170, 187, 204, 255]));
        assert_eq!(parse(" 80ff0011 "), Some([255, 0, 17, 128]));
        assert_eq!(parse("navy"), Some([0, 0, 128, 255]));
        assert_eq!(parse("transparent"), Some([0; 4]));
        assert!(parse("#ffe-").is_none());
    }
}
