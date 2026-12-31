//! Form controls shared by the input inspector and the export dialog.
use crate::style::{icon, rgb};
use eframe::egui::{emath::Numeric, *};
use std::ops::RangeInclusive;

pub fn file_icon(ui: &Ui, rect: Rect) {
    let fold = rect.width() / 3.;
    let a = rect.right_top() - vec2(fold, 0.);
    let b = rect.right_top() + vec2(0., fold);
    let c = a + vec2(0., fold);
    let mut page = Mesh::default();
    for (point, shade) in [
        (rect.left_top(), 255),
        (a, 246),
        (b, 248),
        (rect.right_bottom(), 248),
        (rect.left_bottom(), 243),
        (c, 235),
        (rect.center(), 253),
    ] {
        page.colored_vertex(point, Color32::from_gray(shade));
    }
    for i in 0..5 {
        page.add_triangle(i, (i + 1) % 5, 6);
    }
    page.add_triangle(1, 2, 5);
    ui.painter().add(Shape::mesh(page));
}

fn ink(ui: &Ui, size: Vec2) -> Color32 {
    if !ui.is_enabled() {
        rgb(0x8290a8)
    } else if size.y >= 38. {
        rgb(0xf0f3fa)
    } else {
        rgb(0xe8edf7)
    }
}

fn field(rect: Rect, enabled: bool, hover: bool, focus: bool) -> epaint::RectShape {
    let border = if focus {
        rgb(0xa68cff)
    } else if hover {
        rgb(0x62799e)
    } else {
        rgb(0x34465e)
    };
    epaint::RectShape::new(
        rect,
        if rect.height() >= 38. { 5 } else { 4 },
        if enabled {
            rgb(0x172235)
        } else {
            rgb(0x121b2a)
        },
        Stroke::new(1.0_f32, border),
        StrokeKind::Inside,
    )
}

fn editor(ui: &mut Ui, id: Id, rect: Rect, text: &mut String, hint: &str) -> Response {
    let padding = if rect.height() >= 41. {
        13
    } else if rect.height() >= 38. {
        11
    } else {
        10
    };
    let margin = Margin::symmetric(padding, 0);
    let mut bounds = rect;
    let mut clip = ui.clip_rect().intersect(rect);
    // Leave the file name in view for long paths. While the editor has focus,
    // its built-in scrolling follows the insertion point instead.
    if !ui.memory(|mem| mem.has_focus(id)) && text.contains(['/', '\\']) {
        let galley = ui.painter().layout_no_wrap(
            text.clone(),
            TextStyle::Body.resolve(ui.style()),
            ink(ui, rect.size()),
        );
        if galley.size().x > rect.width() - margin.sum().x {
            bounds.min.x = rect.right() - galley.size().x - margin.sum().x;
            clip.min.x = clip.min.x.max(rect.left() + f32::from(padding));
        }
    }
    let mut child = ui.new_child(
        UiBuilder::new()
            .max_rect(bounds)
            .layout(Layout::top_down(Align::Min)),
    );
    child.set_clip_rect(clip);
    child.visuals_mut().selection.bg_fill = rgb(0x6650dc);
    let mut response = child.add(
        TextEdit::singleline(text)
            .id(id)
            .frame(false)
            .text_color(ink(ui, rect.size()))
            .hint_text(RichText::new(hint).color(rgb(0x7488a5)))
            .vertical_align(Align::Center)
            .margin(margin)
            .min_size(bounds.size())
            .desired_width((bounds.width() - margin.sum().x).max(0.)),
    );
    response.rect = rect;
    response
}

pub fn line(ui: &mut Ui, size: Vec2, text: &mut String, hint: &str) -> Response {
    let (id, rect) = ui.allocate_space(size);
    let bg = ui.painter().add(Shape::Noop);
    let response = editor(ui, id, rect, text, hint);
    ui.painter().set(
        bg,
        field(
            rect,
            ui.is_enabled(),
            response.hovered(),
            response.has_focus(),
        ),
    );
    response
}

fn chevron(ui: &Ui, name: &str, center: Pos2, size: f32) {
    icon(
        ui,
        name,
        Rect::from_center_size(center, Vec2::splat(size)),
        if ui.is_enabled() {
            rgb(0xdbe4f4)
        } else {
            rgb(0x68778e)
        },
    );
}

pub fn combo(
    ui: &mut Ui,
    size: Vec2,
    text: impl Into<String>,
    selected_index: usize,
    items: impl FnOnce(&mut Ui),
) -> Response {
    let (rect, response) = ui.allocate_exact_size(size, Sense::click());
    const ROW: f32 = 22.;
    let max_height = (ui.ctx().content_rect().height() - 30.).clamp(ROW, ROW * 16.);
    let offset = (selected_index as f32 * ROW).min(max_height - ROW);
    let popup = Popup::menu(&response)
        .at_position(rect.left_top() - vec2(0., offset))
        .align_alternatives(&[])
        .frame(
            Frame::new()
                .fill(rgb(0x11141c))
                .stroke(Stroke::new(1.0_f32, rgb(0x050810))),
        )
        .width(rect.width());
    let text = text.into();
    response.widget_info(|| WidgetInfo::labeled(WidgetType::ComboBox, ui.is_enabled(), &text));
    let selected = popup.is_open() || response.has_focus();
    ui.painter()
        .add(field(rect, ui.is_enabled(), response.hovered(), selected));
    let padding = if size.y >= 38. { 11. } else { 8. };
    let galley = WidgetText::from(text).into_galley(
        ui,
        Some(TextWrapMode::Truncate),
        (rect.width() - padding - 30.).max(1.),
        TextStyle::Body,
    );
    let start = pos2(
        rect.left() + padding,
        rect.center().y - galley.size().y * 0.5,
    );
    ui.painter().galley(start, galley, ink(ui, size));
    chevron(ui, "chevron-down", rect.right_center() - vec2(18., 0.), 16.);
    popup.show(|ui| {
        ui.set_width((rect.width() - 2.).max(1.));
        ui.style_mut().wrap_mode = Some(TextWrapMode::Extend);
        ui.spacing_mut().item_spacing.y = 0.;
        ui.spacing_mut().button_padding = vec2(7., 2.);
        ui.spacing_mut().interact_size.y = ROW;
        let v = ui.visuals_mut();
        v.selection.bg_fill = rgb(0x6650dc);
        for item in [
            &mut v.widgets.inactive,
            &mut v.widgets.hovered,
            &mut v.widgets.active,
        ] {
            item.bg_stroke = Stroke::NONE;
            item.corner_radius = CornerRadius::ZERO;
            item.expansion = 0.;
        }
        v.widgets.hovered.weak_bg_fill = rgb(0x6650dc);
        ScrollArea::vertical()
            .max_height(max_height)
            .show(ui, items);
    });
    response
}

/// Keep partial numeric text (for example a leading minus) while editing.
/// Only finite, in-range values reach the model, including via the step buttons.
#[allow(clippy::too_many_arguments)]
pub fn spin<T: Numeric>(
    ui: &mut Ui,
    width: f32,
    value: &mut T,
    range: RangeInclusive<T>,
    decimals: usize,
    step: f64,
    suffix: &str,
    zero_label: Option<&str>,
) -> Response {
    let (id, rect) = ui.allocate_space(vec2(width, 41.));
    let bg = ui.painter().add(Shape::Noop);
    let entry = rect.with_max_x(rect.right() - 30.);
    let number = value.to_f64();
    let format_number = |n| {
        if n == 0.
            && let Some(label) = zero_label
        {
            label.to_owned()
        } else {
            format!("{n:.decimals$}{suffix}")
        }
    };
    let mut text = ui
        .data_mut(|m| m.remove_temp::<String>(id))
        .unwrap_or_else(|| format_number(number));
    let mut response = editor(ui, id, entry, &mut text, "");
    let mut delta = 0.;
    if response.has_focus() {
        ui.input_mut(|input| {
            if input.consume_key(Modifiers::NONE, Key::ArrowUp) {
                delta = step;
            } else if input.consume_key(Modifiers::NONE, Key::ArrowDown) {
                delta = -step;
            }
        });
    }
    let center = rect.right_center() - vec2(18., 0.);
    for (direction, name) in [(-1., "chevron-up"), (1., "chevron-down")] {
        let hit = Rect::from_center_size(
            center + vec2(3., direction * rect.height() * 0.25),
            vec2(30., rect.height() * 0.5),
        );
        let button = ui.interact(hit, id.with(name), Sense::click());
        if button.clicked() {
            delta = -f64::from(direction) * step;
        }
        chevron(ui, name, center + vec2(0., direction * 6.), 18.);
        response |= button;
    }
    let parsed = text
        .trim()
        .strip_suffix(suffix)
        .unwrap_or(text.trim())
        .trim();
    let next = if delta != 0. {
        Some(number + delta)
    } else if response.changed() {
        parsed.parse::<f64>().ok()
    } else {
        None
    };
    if let Some(n) = next.filter(|n| n.is_finite()) {
        let bounded = n.clamp(range.start().to_f64(), range.end().to_f64());
        let rounded = if decimals == 0 {
            bounded.round()
        } else {
            bounded
        };
        *value = T::from_f64(rounded);
        if delta != 0. {
            text = format_number(value.to_f64());
            response.mark_changed();
            ui.ctx().request_repaint();
        }
    }
    if response.has_focus() {
        ui.data_mut(|m| m.insert_temp(id, text));
    }
    ui.painter().set(
        bg,
        field(
            rect,
            ui.is_enabled(),
            response.hovered(),
            response.has_focus(),
        ),
    );
    response
}

pub fn check(ui: &mut Ui, value: &mut bool, text: &str) -> Response {
    checkbox(ui, value, text, false)
}

pub fn boolean(ui: &mut Ui, value: &mut bool) -> Response {
    let label = if *value { "True" } else { "False" };
    checkbox(ui, value, label, true)
}

fn checkbox(ui: &mut Ui, value: &mut bool, text: &str, input: bool) -> Response {
    let size: f32 = if input { 24. } else { 22. };
    let offset = size + if input { 14. } else { 6. };
    let galley = ui.painter().layout_no_wrap(
        text.into(),
        TextStyle::Body.resolve(ui.style()),
        if !ui.is_enabled() && !input {
            rgb(0x65758d)
        } else {
            crate::style::TEXT
        },
    );
    let (rect, mut response) = ui.allocate_exact_size(
        vec2(offset + galley.size().x, size.max(galley.size().y)),
        Sense::click(),
    );
    if response.clicked() {
        *value = !*value;
        response.mark_changed();
    }
    response
        .widget_info(|| WidgetInfo::selected(WidgetType::Checkbox, ui.is_enabled(), *value, text));
    let hover = response.hovered() || response.has_focus();
    let down = response.is_pointer_button_down_on();
    let (fill, stroke) = match (input, *value, down, hover) {
        _ if !ui.is_enabled() => (0x111a29, 0x35465e),
        (true, true, true, _) => (0x5930bd, 0xb59aff),
        (true, true, _, true) => (0x9064ff, 0xccbaff),
        (true, true, _, _) => (0x7848ef, 0xad8dff),
        (true, false, true, _) => (0x344969, 0xb5c6df),
        (true, false, _, true) => (0x243650, 0x8a9fbe),
        (true, false, _, _) => (0x172233, 0x425571),
        (false, true, _, _) => (0x7048e8, 0xaa89ff),
        (false, false, true, _) => (0x394b70, 0xaa90ff),
        (false, false, _, true) => (0x22334f, 0xaa90ff),
        (false, false, _, _) => (0x121d2e, 0x526684),
    };
    let square =
        Rect::from_center_size(rect.left_center() + vec2(size / 2., 0.), Vec2::splat(size));
    ui.painter().rect(
        square,
        if input { 6 } else { 4 },
        rgb(fill),
        Stroke::new(1.0_f32, rgb(stroke)),
        StrokeKind::Inside,
    );
    if *value {
        icon(
            ui,
            "check",
            Rect::from_center_size(square.center() + vec2(-1., 1.), Vec2::splat(18.)),
            if ui.is_enabled() {
                Color32::WHITE
            } else {
                rgb(0x75839a)
            },
        );
    }
    ui.painter().galley(
        rect.left_center() + vec2(offset, -galley.size().y / 2.),
        galley,
        Color32::WHITE,
    );
    response.on_hover_cursor(CursorIcon::PointingHand)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn spin_accepts_typed_suffix_values_and_respects_the_range() {
        let ctx = Context::default();
        crate::style::theme(&ctx);
        let mut value = 0.;
        let draw = |value: &mut f64, events: Vec<Event>| {
            ctx.run(
                RawInput {
                    events,
                    ..Default::default()
                },
                |ctx| {
                    CentralPanel::default().show(ctx, |ui| {
                        let response =
                            spin(ui, 175., value, 0.0..=1000., 3, 1., " Mbps", Some("Auto"));
                        if !response.has_focus() {
                            response.request_focus();
                        }
                    });
                },
            )
            .shapes
            .into_iter()
            .find_map(|shape| {
                if let Shape::Text(text) = shape.shape {
                    Some(text.galley.text().to_string())
                } else {
                    None
                }
            })
            .unwrap_or_default()
        };
        let key = |key, modifiers| Event::Key {
            key,
            physical_key: None,
            pressed: true,
            repeat: false,
            modifiers,
        };
        let replace = |s: &str| vec![key(Key::A, Modifiers::COMMAND), Event::Text(s.into())];
        assert_eq!(draw(&mut value, vec![]), "Auto");
        draw(&mut value, replace("12.345 Mbps"));
        assert_eq!(value, 12.345);
        draw(&mut value, vec![key(Key::ArrowUp, Modifiers::NONE)]);
        assert_eq!(draw(&mut value, vec![]), "13.345 Mbps");
        draw(&mut value, replace("NaN"));
        assert!(value.is_finite());
        draw(&mut value, replace("9999"));
        assert_eq!(value, 1000.);
        draw(&mut value, replace("-2"));
        assert_eq!(value, 0.);
    }
}
