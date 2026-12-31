use crate::{
    controls,
    media::Media,
    style::{TEXT, bold, icon, regular, rgb},
};
use eframe::egui::{self, *};
use serde_json::{Value, json};
use std::path::Path;

mod color;

const DESCRIPTION: Color32 = rgb(0x91a5c1);
const ERROR: Color32 = rgb(0xff668f);

fn initial(d: &Value) -> Value {
    if !d["default"].is_null() {
        return d["default"].clone();
    }
    match d["__layercake_input"].as_str().unwrap_or_default() {
        "object" | "group" => json!({}),
        "boolean" => json!(false),
        "array" => json!([]),
        "enum" => d["choices"][0].clone(),
        "color" => json!("#ffffff"),
        k if k.ends_with("range_slider") => json!([d["min"], d["max"]]),
        k if k.starts_with("integer") || k.starts_with("number") => {
            json!(d["min"].as_f64().unwrap_or(0.))
        }
        _ => json!(""),
    }
}

fn label(key: &str, d: &Value) -> String {
    if let Some(s) = d["title"].as_str().filter(|s| !s.is_empty()) {
        return s.into();
    }
    let mut title = String::new();
    for c in key.chars() {
        if c == '_' || c == '-' {
            title.push(' ');
        } else if title.is_empty() {
            title.extend(c.to_uppercase());
        } else {
            if c.is_uppercase() && title.ends_with(char::is_lowercase) {
                title.push(' ');
            }
            title.push(c);
        }
    }
    title
}

fn defaults(d: &Value, value: &Value) -> Value {
    let mut v = if value.is_null() {
        initial(d)
    } else {
        value.clone()
    };
    if d["__layercake_input"] == "object" || d["__layercake_input"] == "group" {
        if !v.is_object() {
            v = json!({})
        }
        let fields = if d["__layercake_input"] == "group" {
            &d["items"]
        } else {
            &d["fields"]
        };
        for (k, item) in fields.as_object().into_iter().flatten() {
            if item["__layercake_input"] == "separator"
                || (item["optional"] == true && v[k].is_null() && item["default"].is_null())
            {
                continue;
            }
            v[k] = defaults(item, &v[k]);
        }
    } else if let Some(array) = v.as_array_mut() {
        for item in array {
            *item = defaults(&d["items"], item);
        }
    }
    v
}
fn validation(d: &Value, v: &Value, dir: &Path) -> Option<String> {
    if v.is_null() && d["optional"] == true {
        return None;
    }
    match d["__layercake_input"].as_str()? {
        "file" | "image" | "video" | "audio" => {
            let path = dir.join(v.as_str()?.trim());
            if !path.is_file() || std::fs::File::open(&path).is_err() {
                return Some("File does not exist or is not readable.".into());
            }
        }
        "string" => {
            let n = v.as_str()?.chars().count() as u64;
            if n < d["min_length"].as_u64().unwrap_or(0)
                || n > d["max_length"].as_u64().unwrap_or(u64::MAX)
            {
                return Some("Text length is outside the declared range.".into());
            }
        }
        "array" => {
            for item in v.as_array()? {
                if let Some(e) = validation(&d["items"], item, dir) {
                    return Some(e);
                }
            }
        }
        kind @ ("object" | "group") => {
            let fields = &d[if kind == "group" { "items" } else { "fields" }];
            if let Some(e) = validate(fields, v, dir) {
                return Some(e);
            }
        }
        _ => {}
    }
    None
}
pub fn validate(schema: &Value, v: &Value, dir: &Path) -> Option<String> {
    for (k, d) in schema.as_object()? {
        if let Some(item) = v.get(k)
            && let Some(error) = validation(d, item, dir)
        {
            return Some(format!("{} · {error}", label(k, d)));
        }
    }
    None
}
struct Editor {
    title: String,
    path: String,
    schema: Value,
    value: Value,
    original: Value,
}
#[derive(Default)]
pub struct Editors {
    stack: Vec<Editor>,
}
impl Editors {
    pub fn open(&self) -> bool {
        !self.stack.is_empty()
    }
    pub fn show(&mut self, ctx: &egui::Context, draft: &mut Value, media: &mut Media) {
        let Some(mut ed) = self.stack.pop() else {
            return;
        };
        let mut nested = Editors::default();
        let mut save = false;
        let mut cancel = false;
        let is_array = ed.schema["__layercake_input"] == "array";
        let id = Id::new(("edit", &ed.path, self.stack.len()));
        let modal = Modal::new(id)
            .frame(Frame::new().fill(crate::style::PANEL))
            .backdrop_color(Color32::TRANSPARENT)
            .show(ctx, |ui| {
                let width = 560f32.min(ctx.content_rect().width() - 24.);
                let preferred: f32 = if is_array { 660. } else { 360. };
                let height = preferred.min(ctx.content_rect().height() - 24.);
                ui.set_width(width);
                ui.spacing_mut().item_spacing.y = 0.;
                let title =
                    ui.painter()
                        .layout(format!("Edit {}", ed.title), bold(16.), TEXT, width - 24.);
                let heading = (title.size().y + 26.).min(height * 0.3);
                let (_, rect) = ui.allocate_space(vec2(width, heading));
                ui.painter_at(rect)
                    .galley(rect.min + vec2(12., 14.), title, TEXT);
                let mut add = false;
                let error = validation(&ed.schema, &ed.value, media.root());
                let message =
                    error.map(|e| ui.painter().layout(e, regular(12.), ERROR, width - 24.));
                let message_height = message.as_ref().map_or(0., |m| m.size().y + 8.);
                let scroll = ScrollArea::vertical()
                    .max_height((height - heading - 55. - message_height).max(32.))
                    .auto_shrink([false, false]);
                crate::style::scroll_list(ui, scroll, |ui| {
                    Frame::new()
                        .inner_margin(Margin {
                            left: 12,
                            right: 12,
                            bottom: 12,
                            top: 0,
                        })
                        .show(ui, |ui| {
                            ui.set_width(ui.available_width());
                            let mut form = Form {
                                media,
                                editors: &mut nested,
                                filter: "",
                                changed: false,
                            };
                            if is_array {
                                form.array(ui, &ed.schema, &mut ed.value, &mut ed.original);
                            } else {
                                form.fields(
                                    ui,
                                    &ed.schema["fields"],
                                    &mut ed.value,
                                    &ed.original,
                                    "",
                                );
                            }
                        });
                });
                if let Some(message) = message {
                    let (_, rect) = ui.allocate_space(vec2(width, message_height));
                    ui.painter()
                        .galley(rect.min + vec2(12., 4.), message, ERROR);
                }
                let (_, actions) = ui.allocate_space(vec2(width, 55.));
                ui.painter().hline(
                    actions.x_range(),
                    actions.top() + 0.5,
                    Stroke::new(1.0_f32, crate::style::LINE),
                );
                let rect = |x, w| Rect::from_min_size(actions.min + vec2(x, 12.), vec2(w, 31.));
                if is_array
                    && ed.value.as_array().is_some_and(|items| {
                        (items.len() as u64) < ed.schema["max_length"].as_u64().unwrap_or(u64::MAX)
                    })
                {
                    add = button(ui, rect(12., 97.), "Add item", false).clicked();
                }
                cancel = button(ui, rect(width - 133., 61.), "Cancel", false).clicked();
                save = button(ui, rect(width - 66., 54.), "Apply", true).clicked()
                    && message_height == 0.;
                if add {
                    let item = defaults(&ed.schema["items"], &Value::Null);
                    if let Some(items) = ed.value.as_array_mut() {
                        items.push(item);
                    }
                }
            });
        if save {
            let target = self.stack.last_mut().map(|p| &mut p.value).unwrap_or(draft);
            set_path(target, &ed.path, ed.value);
        } else if !cancel && !modal.should_close() {
            self.stack.push(ed);
            self.stack.extend(nested.stack);
        }
    }
}
fn set_path(target: &mut Value, path: &str, value: Value) {
    let (prefix, last) = path.rsplit_once('/').unwrap();
    let mut node = target;
    for name in prefix.split('/').skip(1) {
        let key = name.replace("~1", "/").replace("~0", "~");
        node = if node.is_array() {
            &mut node[key.parse::<usize>().unwrap()]
        } else {
            &mut node[key]
        };
    }
    if node.is_array() {
        node[last.parse::<usize>().unwrap()] = value;
    } else {
        node[last.replace("~1", "/").replace("~0", "~")] = value;
    }
}
pub struct Form<'a> {
    pub media: &'a mut Media,
    pub editors: &'a mut Editors,
    pub filter: &'a str,
    pub changed: bool,
}
impl Form<'_> {
    pub fn fields(
        &mut self,
        ui: &mut Ui,
        schema: &Value,
        props: &mut Value,
        base: &Value,
        prefix: &str,
    ) {
        ui.spacing_mut().item_spacing.y = 0.;
        let mut first = true;
        for (key, d) in schema.as_object().into_iter().flatten() {
            let kind = d["__layercake_input"].as_str().unwrap_or_default();
            if kind == "separator" {
                continue;
            }
            let title = label(key, d);
            let fallback = base.get(key).unwrap_or(&d["default"]);
            let present = props.get(key);
            let overridden = present.is_some_and(|v| !same_value(v, fallback));
            if self.changed && !overridden {
                continue;
            }
            if !self.filter.is_empty() {
                let search = if matches!(kind, "object" | "array" | "group") {
                    format!("{title} {key} {d}")
                } else {
                    format!("{title} {key} {kind} {}", d["default"])
                };
                if !search.to_lowercase().contains(self.filter) {
                    continue;
                }
            }
            let path = format!("{prefix}/{}", key.replace('~', "~0").replace('/', "~1"));
            let mut value = present.cloned().unwrap_or_else(|| {
                if fallback.is_null() {
                    initial(d)
                } else {
                    fallback.clone()
                }
            });
            let before = value.clone();
            let row = ui.push_id(key, |ui| {
                start_row(ui, first);
                let reset = if kind == "group" {
                    section(
                        ui,
                        &title,
                        d["description"].as_str().unwrap_or_default(),
                        false,
                        |ui| {
                            self.fields(ui, &d["items"], &mut value, fallback, &path);
                        },
                    );
                    false
                } else {
                    self.row(ui, d, &mut value, fallback, &title, path, overridden)
                };
                ui.add_space(10.);
                reset
            });
            first = false;
            if row.inner {
                if let Some(default) = base.get(key) {
                    props[key] = default.clone();
                } else if let Some(map) = props.as_object_mut() {
                    map.remove(key);
                }
            } else if value != before {
                let omit = (kind == "group" && value.as_object().is_some_and(|m| m.is_empty()))
                    || (d["optional"] == true && fallback.is_null() && value == "");
                if omit {
                    if let Some(map) = props.as_object_mut() {
                        map.remove(key);
                    }
                } else {
                    props[key] = value;
                }
            }
        }
    }

    fn array(&mut self, ui: &mut Ui, d: &Value, value: &mut Value, base: &mut Value) {
        let Some(items) = value.as_array_mut() else {
            return;
        };
        let mut remove = None;
        let can_remove = items.len() > d["min_length"].as_u64().unwrap_or(0) as usize;
        let item_schema = &d["items"];
        for (i, item) in items.iter_mut().enumerate() {
            ui.push_id(i, |ui| {
                start_row(ui, i == 0);
                let title = format!("Item {}", i + 1);
                let path = format!("/{i}");
                if section(ui, &title, "", can_remove, |ui| {
                    let fallback = defaults(item_schema, &base[i]);
                    if item_schema["__layercake_input"] == "object" {
                        self.fields(ui, &item_schema["fields"], item, &fallback, &path);
                    } else {
                        ui.add_space(10.);
                        let reset = !same_value(item, &fallback);
                        if self.row(
                            ui,
                            item_schema,
                            item,
                            &fallback,
                            &label(&title, item_schema),
                            path,
                            reset,
                        ) {
                            *item = fallback;
                        }
                        ui.add_space(10.);
                    }
                }) {
                    remove = Some(i);
                }
                ui.add_space(10.);
            });
        }
        if let Some(i) = remove {
            items.remove(i);
            if let Some(original) = base.as_array_mut()
                && i < original.len()
            {
                original.remove(i);
            }
        }
    }

    #[allow(clippy::too_many_arguments)]
    fn row(
        &mut self,
        ui: &mut Ui,
        d: &Value,
        value: &mut Value,
        fallback: &Value,
        title: &str,
        path: String,
        overridden: bool,
    ) -> bool {
        let kind = d["__layercake_input"].as_str().unwrap_or_default();
        let file = matches!(kind, "image" | "audio" | "video" | "file");
        let type_name = match kind {
            "integer_slider" => "integer",
            "number_slider" => "number",
            "integer_range_slider" => "[integer, integer]",
            "number_range_slider" => "[number, number]",
            _ => kind,
        };
        let width = ui.available_width();
        let type_text = ui
            .painter()
            .layout_no_wrap(type_name.into(), regular(12.), DESCRIPTION);
        let label_width = if file {
            width - 50. - type_text.size().x
        } else {
            type_text
                .size()
                .x
                .ceil()
                .max(98.)
                .min((width - 136.).max(48.))
        };
        let title_text = ui.painter().layout(
            title.into(),
            if file { bold(12.) } else { regular(12.) },
            TEXT,
            label_width.max(1.),
        );
        let label_height = if file {
            title_text.size().y.max(type_text.size().y)
        } else {
            title_text.size().y + 2. + type_text.size().y
        };
        let height = match kind {
            "number" | "integer" => 41.,
            k if k.ends_with("slider") => 56.,
            _ => 34.,
        };
        let (_, rect) = ui.allocate_space(vec2(width, label_height.max(height)));
        let start = rect.left_center() - vec2(0., (label_height * 0.5).floor());
        let type_pos = if file {
            pos2(
                start.x + title_text.size().x + 8.,
                rect.center().y - type_text.size().y / 2.,
            )
        } else {
            start + vec2(0., title_text.size().y + 2.)
        };
        if let Some(description) = d["description"].as_str().filter(|s| !s.is_empty()) {
            ui.interact(
                Rect::from_min_size(start, title_text.size()),
                ui.id().with("label"),
                Sense::hover(),
            )
            .on_hover_text(description);
        }
        ui.painter().galley(start, title_text, TEXT);
        ui.painter().galley(type_pos, type_text, DESCRIPTION);
        let reset = reset_button(ui, rect.right_center(), overridden);
        if file {
            ui.add_space(12.);
            let mut text = value.as_str().unwrap_or_default().to_owned();
            self.media.field(ui, kind, &mut text);
            if Some(text.as_str()) != value.as_str() {
                *value = json!(text);
            }
            return reset;
        }
        let field = rect
            .with_min_x(rect.left() + label_width + 12.)
            .with_max_x(rect.right() - 46.);
        let mut editor = ui.new_child(
            UiBuilder::new()
                .max_rect(field)
                .layout(Layout::left_to_right(Align::Center)),
        );
        let width = field.width().max(1.);
        {
            let ui = &mut editor;
            match kind {
                "object" | "array" => {
                    let action = if kind == "array" {
                        format!("Edit items ({})…", value.as_array().map_or(0, Vec::len))
                    } else {
                        "Edit fields…".into()
                    };
                    let bounds = Rect::from_min_size(
                        pos2(field.left(), (field.center().y - 15.5).floor()),
                        vec2(width, 31.),
                    );
                    if button(ui, bounds, &action, false).clicked() {
                        self.editors.stack.push(Editor {
                            path,
                            title: title.to_owned(),
                            schema: d.clone(),
                            value: defaults(d, value),
                            original: defaults(d, fallback),
                        });
                    }
                }
                "boolean" => {
                    let mut checked = value.as_bool().unwrap_or(false);
                    if controls::boolean(ui, &mut checked).changed() {
                        *value = json!(checked);
                    }
                }
                "enum" => {
                    let name = |v: &Value| {
                        v.as_str()
                            .map_or_else(|| v.to_string(), |s| label(s, &Value::Null))
                    };
                    let choices = d["choices"].as_array().map_or(&[][..], Vec::as_slice);
                    let selected = choices
                        .iter()
                        .position(|choice| choice == value)
                        .unwrap_or(0);
                    controls::combo(ui, vec2(width, 32.), name(value), selected, |ui| {
                        for choice in choices {
                            ui.selectable_value(value, choice.clone(), name(choice));
                        }
                    });
                }
                "number" | "integer" => {
                    let mut n = value.as_f64().unwrap_or_default();
                    let integer = kind == "integer";
                    let range = d["min"].as_f64().unwrap_or(-f64::MAX)
                        ..=d["max"].as_f64().unwrap_or(f64::MAX);
                    if controls::spin(
                        ui,
                        width,
                        &mut n,
                        range,
                        if integer { 0 } else { 4 },
                        if integer { 1. } else { 0.1 },
                        "",
                        None,
                    )
                    .changed()
                        && Some(n) != value.as_f64()
                    {
                        *value = if integer { json!(n as i64) } else { json!(n) };
                    }
                }
                k if k.ends_with("slider") => {
                    let mut slider = ui.new_child(
                        UiBuilder::new()
                            .max_rect(field)
                            .layout(Layout::top_down(Align::Min)),
                    );
                    range_slider(
                        &mut slider,
                        d,
                        value,
                        k.starts_with("integer"),
                        !k.contains("range"),
                    );
                }
                _ => {
                    let mut text = value.as_str().unwrap_or_default().to_owned();
                    if kind == "color" {
                        ui.spacing_mut().item_spacing.x = 5.;
                        color::swatch(ui, &mut text);
                    }
                    controls::line(ui, vec2(ui.available_width(), 32.), &mut text, "");
                    if Some(text.as_str()) != value.as_str() {
                        *value = json!(text);
                    }
                }
            }
        }
        if let Some(error) = validation(d, value, self.media.root()) {
            ui.add_space(6.);
            let message = ui
                .painter()
                .layout(error, regular(12.), ERROR, ui.available_width());
            let (_, bounds) = ui.allocate_space(message.size());
            ui.painter().galley(bounds.min, message, ERROR);
        }
        reset
    }
}

fn same_value(value: &Value, base: &Value) -> bool {
    value == base || (value.is_number() && value.as_f64() == base.as_f64())
}

fn start_row(ui: &mut Ui, first: bool) {
    if !first {
        let rect = ui.available_rect_before_wrap();
        ui.painter().hline(
            rect.x_range(),
            rect.top() - 0.5,
            Stroke::new(1.0_f32, rgb(0x1e2c3f)),
        );
    }
    ui.add_space(10.);
}

fn reset_button(ui: &Ui, right: Pos2, enabled: bool) -> bool {
    let rect = Rect::from_center_size(pos2(right.x - 17., right.y.floor()), Vec2::splat(34.));
    let enabled = enabled && ui.is_enabled();
    let response = ui
        .interact(
            rect,
            ui.id().with("reset"),
            if enabled {
                Sense::click()
            } else {
                Sense::hover()
            },
        )
        .on_hover_text("Reset to default");
    response.widget_info(|| WidgetInfo::labeled(WidgetType::Button, enabled, "Reset to default"));
    let (fill, stroke) = if !enabled {
        (0x101a29, 0x1e2c3f)
    } else if response.is_pointer_button_down_on() {
        (0x1c2432, 0x8ea2c4)
    } else if response.hovered() || response.has_focus() {
        (0x303b50, 0x62799e)
    } else {
        (0x242c3b, 0x3b4659)
    };
    ui.painter().rect(
        rect,
        4,
        rgb(fill),
        Stroke::new(1.0_f32, rgb(stroke)),
        StrokeKind::Inside,
    );
    icon(
        ui,
        "rotate-ccw",
        rect.shrink(7.),
        if enabled { TEXT } else { rgb(0x48566d) },
    );
    enabled && response.clicked()
}

fn button(ui: &Ui, rect: Rect, name: &str, primary: bool) -> Response {
    let response = ui.interact(rect, ui.id().with(("button", name)), Sense::click());
    response.widget_info(|| WidgetInfo::labeled(WidgetType::Button, ui.is_enabled(), name));
    let hot = response.hovered() || response.has_focus();
    let (fill, stroke) = if primary {
        (if hot { 0x7951f1 } else { 0x6440da }, 0x8d6cec)
    } else {
        (
            if response.is_pointer_button_down_on() {
                0x1c2432
            } else if hot {
                0x303b50
            } else {
                0x242c3b
            },
            0x3b4659,
        )
    };
    ui.painter().rect(
        rect,
        4,
        rgb(fill),
        Stroke::new(1.0_f32, rgb(stroke)),
        StrokeKind::Inside,
    );
    let mut at = rect.center();
    if name == "Add item" {
        icon(
            ui,
            "plus",
            Rect::from_center_size(rect.left_center() + vec2(19., 0.), Vec2::splat(18.)),
            TEXT,
        );
        at.x += 10.;
    }
    ui.painter_at(rect)
        .text(at, Align2::CENTER_CENTER, name, regular(12.), TEXT);
    response
}

fn section(
    ui: &mut Ui,
    title: &str,
    description: &str,
    removable: bool,
    body: impl FnOnce(&mut Ui),
) -> bool {
    let id = ui.id().with("section");
    let mut open = ui.data(|m| m.get_temp::<bool>(id)).unwrap_or(true);
    let mut remove = false;
    let mut frame = Frame::new()
        .corner_radius(6)
        .stroke(Stroke::new(1.0_f32, rgb(0x26364b)))
        .fill(rgb(0x0e1826))
        .begin(ui);
    let panel = &mut frame.content_ui;
    let width = panel.available_width();
    let max_text = (width - 56. - if removable { 79. } else { 0. }).max(1.);
    let label = panel
        .painter()
        .layout(title.into(), bold(12.), TEXT, max_text);
    let detail = (!description.is_empty()).then(|| {
        panel
            .painter()
            .layout(description.into(), regular(12.), DESCRIPTION, max_text)
    });
    let text_height = label.size().y + detail.as_ref().map_or(0., |g| g.size().y + 5.);
    let height = text_height.max(if removable { 31. } else { 18. }) + 24.;
    let (_, header) = panel.allocate_space(vec2(width, height));
    let hit = if removable {
        header.with_max_x(header.right() - 88.)
    } else {
        header
    };
    let response = panel.interact(hit, id, Sense::click());
    response.widget_info(|| {
        WidgetInfo::selected(
            WidgetType::CollapsingHeader,
            panel.is_enabled(),
            open,
            title,
        )
    });
    if response.clicked() {
        open = !open;
        panel.data_mut(|m| m.insert_temp(id, open));
    }
    if response.has_focus() {
        frame.frame.stroke.color = rgb(0x62799e);
    }
    let bg = if response.is_pointer_button_down_on() {
        0x22334b
    } else if response.hovered() {
        0x1a2a40
    } else {
        0x121e2e
    };
    let bottom = if open { 0 } else { 5 };
    panel.painter().rect_filled(
        header,
        CornerRadius {
            nw: 5,
            ne: 5,
            sw: bottom,
            se: bottom,
        },
        rgb(bg),
    );
    let y = header.center().y - text_height / 2.;
    let start = pos2(header.left() + 42., y);
    let arrow = pos2(
        header.left() + 23.,
        if detail.is_some() {
            header.top() + 21.
        } else {
            header.center().y
        },
    );
    icon(
        panel,
        if open {
            "chevron-down"
        } else {
            "chevron-right"
        },
        Rect::from_center_size(arrow, Vec2::splat(18.)),
        TEXT,
    );
    let next = start + vec2(0., label.size().y + 5.);
    panel.painter().galley(start, label, TEXT);
    if let Some(detail) = detail {
        panel.painter().galley(next, detail, DESCRIPTION);
    }
    if removable {
        let rect = Rect::from_center_size(header.right_center() - vec2(48.5, 0.), vec2(69., 31.));
        remove = button(panel, rect, "Remove", false)
            .on_hover_text(format!("Remove {title}"))
            .clicked();
    }
    if open {
        panel.painter().hline(
            header.x_range(),
            header.bottom() - 0.5,
            Stroke::new(1.0_f32, rgb(0x26364b)),
        );
        Frame::new()
            .inner_margin(Margin::symmetric(9, 0))
            .show(panel, body);
    }
    frame.end(ui);
    remove
}

// Press and release can arrive together between two paints. In that case
// the button is already up but egui still reports the click position.
fn slider_pointer(response: &Response) -> Option<Pos2> {
    response.interact_pointer_pos().filter(|_| {
        response.clicked()
            || response.drag_stopped_by(PointerButton::Primary)
            || response.ctx.input(|input| input.pointer.primary_down())
    })
}

fn range_slider(ui: &mut Ui, d: &Value, value: &mut Value, integer: bool, single: bool) {
    let (Some(lo), Some(hi)) = (d["min"].as_f64(), d["max"].as_f64()) else {
        return;
    };
    if hi <= lo {
        return;
    }
    let mut values = if single {
        [value.as_f64().unwrap_or(lo), hi]
    } else {
        [
            value[0].as_f64().unwrap_or(lo),
            value[1].as_f64().unwrap_or(hi),
        ]
    };
    values.sort_by(f64::total_cmp);
    let (rect, response) = ui.allocate_exact_size(
        vec2(ui.available_width().max(20.), 56.),
        Sense::click_and_drag(),
    );
    let track = rect.shrink2(vec2(8., 0.));
    let px = |n: f64| track.left() + track.width() * ((n - lo) / (hi - lo)).clamp(0., 1.) as f32;
    let mut active = ui.data(|m| m.get_temp::<usize>(response.id)).unwrap_or(0);
    let mut next = None;
    if let Some(pos) = slider_pointer(&response) {
        if ui.input(|i| i.pointer.primary_pressed()) {
            active = usize::from(
                !single && (pos.x - px(values[0])).abs() > (pos.x - px(values[1])).abs(),
            );
        }
        next = Some(lo + (hi - lo) * ((pos.x - track.left()) / track.width()).clamp(0., 1.) as f64);
    }
    if response.has_focus() {
        let step = if integer { 1. } else { (hi - lo) / 100. };
        if ui.input(|input| input.key_pressed(Key::ArrowLeft)) {
            next = Some((values[active] - step).max(lo));
        } else if ui.input(|input| input.key_pressed(Key::ArrowRight)) {
            next = Some((values[active] + step).min(hi));
        }
    }
    if let Some(n) = next {
        values[active] = if integer { n.round() } else { n };
        if !single && values[0] > values[1] {
            values.swap(0, 1);
            active = 1 - active;
        }
        ui.data_mut(|m| m.insert_temp(response.id, active));
        *value = match (integer, single) {
            (true, true) => json!(values[0] as i64),
            (true, false) => json!(values.map(|v| v as i64)),
            (false, true) => json!(values[0]),
            (false, false) => json!(values),
        };
    }
    response.widget_info(|| {
        WidgetInfo::slider(
            ui.is_enabled(),
            values[active],
            d["title"].as_str().unwrap_or_default(),
        )
    });
    let p = ui.painter_at(rect);
    let y = track.top() + 31.;
    p.hline(track.x_range(), y, Stroke::new(4.0_f32, rgb(0x2b3e5e)));
    let left = if single { track.left() } else { px(values[0]) };
    let right = px(values[usize::from(!single)]);
    p.hline(left..=right, y, Stroke::new(5.0_f32, rgb(0x8d6cff)));
    for i in 0..=10 {
        p.vline(
            track.left() + track.width() * i as f32 / 10.,
            y + 9.0..=y + 13.,
            Stroke::new(1.0_f32, rgb(0x657b9d)),
        );
    }
    for (n, x, align) in [
        (lo, rect.left() + 2., Align2::LEFT_BOTTOM),
        (hi, rect.right() - 2., Align2::RIGHT_BOTTOM),
    ] {
        p.text(
            pos2(x, rect.bottom()),
            align,
            n.to_string(),
            regular(11.),
            rgb(0x91a4c0),
        );
    }
    for n in &values[..if single { 1 } else { 2 }] {
        let x = px(*n);
        p.circle_filled(pos2(x, y), 7., crate::style::ACCENT);
        let label = if integer || *n == 0. {
            n.to_string()
        } else {
            let precision = (2. - n.abs().log10().floor()).clamp(0., 8.) as usize;
            let s = format!("{n:.precision$}");
            if precision == 0 {
                s
            } else {
                s.trim_end_matches('0').trim_end_matches('.').into()
            }
        };
        let text = p.layout_no_wrap(label, regular(11.), rgb(0xdbe4f4));
        let width = text.size().x + 14.;
        let left = (x - width / 2.).clamp(
            rect.left() + 2.,
            (rect.right() - width - 2.).max(rect.left() + 2.),
        );
        let tag = Rect::from_min_size(pos2(left, rect.top() + 1.), vec2(width, 18.));
        p.rect_filled(tag, 5, rgb(0x111c2e));
        p.galley(tag.center() - text.size() / 2., text, TEXT);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn form_controls_share_reset_column_and_edit_declared_values() {
        let schema = json!({
            "a": {"__layercake_input":"boolean", "default":false},
            "b": {"__layercake_input":"integer", "min":0, "max":3, "default":2},
            "c": {"__layercake_input":"integer_range_slider", "min":0, "max":10, "default":[2,8]},
            "d": {"__layercake_input":"number_slider", "min":0, "max":1, "default":0.5}
        });
        let ctx = Context::default();
        crate::style::theme(&ctx);
        let mut props = json!({});
        let mut media = Media::new(Path::new("test.lua"));
        let mut editors = Editors::default();
        let mut draw = |props: &mut Value, events: Vec<Event>| {
            let _ = ctx.run(
                RawInput {
                    screen_rect: Some(Rect::from_min_size(Pos2::ZERO, vec2(351., 500.))),
                    events,
                    ..Default::default()
                },
                |ctx| {
                    CentralPanel::default().frame(Frame::NONE).show(ctx, |ui| {
                        Form {
                            media: &mut media,
                            editors: &mut editors,
                            filter: "",
                            changed: false,
                        }
                        .fields(ui, &schema, props, &Value::Null, "");
                    });
                },
            );
        };
        draw(&mut props, vec![]);
        assert_eq!(props, json!({}));
        let mut drag = |props: &mut Value, from: Pos2, to: Pos2| {
            for (pos, pressed) in [(from, true), (to, false)] {
                draw(
                    props,
                    vec![
                        Event::PointerMoved(pos),
                        Event::PointerButton {
                            pos,
                            button: PointerButton::Primary,
                            pressed,
                            modifiers: Modifiers::NONE,
                        },
                    ],
                );
                if pressed && from != to {
                    draw(props, vec![Event::PointerMoved(to)]);
                }
            }
            draw(props, vec![]);
        };
        // In the minimum-width dock, the label next to the checkbox is clickable.
        let toggle = pos2(158., 27.);
        drag(&mut props, toggle, toggle);
        assert_eq!(props["a"], true);
        let up = pos2(287., 74.);
        drag(&mut props, up, up);
        drag(&mut props, up, up);
        assert_eq!(props["b"], 3);
        // A thumb can pass the other thumb without losing its drag.
        drag(&mut props, pos2(155., 156.), pos2(303., 156.));
        assert_eq!(props["c"], json!([8, 10]));
        let max = pos2(303., 232.);
        drag(&mut props, max, max);
        assert_eq!(props["d"].as_f64(), Some(1.));
        for y in [27., 84., 153., 229.] {
            let reset = pos2(334., y);
            drag(&mut props, reset, reset);
        }
        assert_eq!(props, json!({}));
        let at = pos2(303., 232.);
        let button = |pressed| Event::PointerButton {
            pos: at,
            button: PointerButton::Primary,
            pressed,
            modifiers: Modifiers::NONE,
        };
        draw(
            &mut props,
            vec![Event::PointerMoved(at), button(true), button(false)],
        );
        assert_eq!(props["d"].as_f64(), Some(1.));
    }

    #[test]
    fn nested_defaults_and_cancel() {
        let d = json!({"__layercake_input":"object","fields":{"title":{"__layercake_input":"string","default":"Ready"},"accent":{"__layercake_input":"color","default":"#ffff00"},"file":{"__layercake_input":"file","optional":true}}});
        let original = json!({"title":"Custom"});
        let mut v = defaults(&d, &original);
        assert_eq!(v, json!({"title":"Custom","accent":"#ffff00"}));
        set_path(&mut v, "/title", json!("Edited"));
        assert_eq!(original["title"], "Custom");
        let mut target = json!({"group":{"items":[{}]}});
        set_path(&mut target, "/group/items/0/badge~1a", v);
        assert_eq!(target["group"]["items"][0]["badge/a"]["title"], "Edited");
    }
}
