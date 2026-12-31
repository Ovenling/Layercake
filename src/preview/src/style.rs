//! Shared Preview typography, colors and device-scale artwork.
use eframe::egui::*;
use fontdb::{Database, Family, Query, Weight};
use resvg::{tiny_skia, usvg};
use std::sync::OnceLock;

pub const fn rgb(value: u32) -> Color32 {
    Color32::from_rgb((value >> 16) as u8, (value >> 8) as u8, value as u8)
}

pub const TEXT: Color32 = rgb(0xe8edf7);
pub const PANEL: Color32 = rgb(0x0b1321);
pub const LINE: Color32 = rgb(0x243754);
pub const MUTED: Color32 = rgb(0x9aabc5);
pub const ACCENT: Color32 = rgb(0x9a86ff);

pub fn regular(size: f32) -> FontId {
    FontId::proportional(size)
}

pub fn bold(size: f32) -> FontId {
    FontId::new(size, FontFamily::Name("Preview bold".into()))
}

fn fonts() -> FontDefinitions {
    let mut fonts = FontDefinitions::default();
    let mut db = Database::new();
    db.load_system_fonts();
    let families = [
        Family::Name(if cfg!(windows) {
            "Segoe UI"
        } else {
            "DejaVu Sans"
        }),
        Family::SansSerif,
        Family::Name("Noto Sans"),
        Family::Name("Liberation Sans"),
    ];
    let fallback = fonts.families[&FontFamily::Proportional].clone();
    for (font, weight, name) in [
        (regular(12.), Weight::NORMAL, "Preview regular"),
        (bold(12.), Weight::BOLD, "Preview bold"),
    ] {
        let faces = fonts
            .families
            .entry(font.family)
            .or_insert_with(|| fallback.clone());
        let Some(id) = db.query(&Query {
            families: &families,
            weight,
            ..Default::default()
        }) else {
            continue;
        };
        if let Some(data) = db.with_face_data(id, |bytes, index| {
            let mut data = FontData::from_owned(bytes.to_vec());
            data.index = index;
            data
        }) {
            fonts.font_data.insert(name.into(), data.into());
            faces.insert(0, name.into());
        }
    }
    fonts
}

pub fn theme(ctx: &Context) {
    static FONTS: OnceLock<FontDefinitions> = OnceLock::new();
    ctx.set_fonts(FONTS.get_or_init(fonts).clone());
    ctx.set_theme(Theme::Dark);
    let mut v = Visuals::dark();
    // Match the coverage of the desktop font instead of thickening light glyphs.
    v.text_alpha_from_coverage = epaint::AlphaFromCoverage::Linear;
    v.panel_fill = PANEL;
    v.window_fill = rgb(0x101928);
    v.window_stroke = Stroke::new(1.0_f32, rgb(0x30435e));
    v.extreme_bg_color = rgb(0x0e1119);
    v.faint_bg_color = rgb(0x121722);
    v.widgets.noninteractive.fg_stroke.color = rgb(0xe8ebf4);
    v.widgets.noninteractive.bg_stroke.color = LINE;
    v.widgets.inactive.bg_stroke = Stroke::new(1.0_f32, rgb(0x3b4659));
    v.widgets.hovered.bg_stroke = Stroke::new(1.0_f32, rgb(0x62799e));
    v.widgets.active.bg_stroke = Stroke::new(1.0_f32, rgb(0xa68cff));
    for (widget, fill) in [
        (&mut v.widgets.inactive, 0x242c3b),
        (&mut v.widgets.hovered, 0x303b50),
        (&mut v.widgets.active, 0x1c2432),
        (&mut v.widgets.open, 0x1a2a40),
    ] {
        widget.weak_bg_fill = rgb(fill);
        widget.bg_fill = rgb(fill);
        widget.fg_stroke.color = TEXT;
        widget.corner_radius = CornerRadius::same(4);
        widget.expansion = 0.;
    }
    v.selection.bg_fill = rgb(0x6448e8);
    v.selection.stroke.color = Color32::WHITE;
    v.hyperlink_color = rgb(0xb7a8ff);
    ctx.set_visuals(v);
    ctx.style_mut(|s| {
        s.spacing.button_padding = vec2(10., 6.);
        s.spacing.item_spacing = vec2(8., 7.);
        s.spacing.interact_size.y = 25.;
        s.spacing.combo_width = 140.;
        s.text_styles.insert(TextStyle::Body, regular(12.));
        s.text_styles.insert(TextStyle::Button, regular(12.));
        s.text_styles.insert(TextStyle::Heading, bold(16.));
    });
}

pub fn text_width(ui: &Ui, text: &str, font: &FontId) -> f32 {
    ui.painter()
        .layout_no_wrap(text.into(), font.clone(), TEXT)
        .size()
        .x
}

pub fn elide_middle(ui: &Ui, text: &str, font: &FontId, width: f32) -> String {
    if text_width(ui, text, font) <= width {
        return text.into();
    }
    let mut offsets: Vec<_> = text.char_indices().map(|(i, _)| i).collect();
    offsets.push(text.len());
    let shortened = |n: usize| {
        let head = offsets[n.div_ceil(2)];
        let tail = offsets[offsets.len() - 1 - n / 2];
        format!("{}…{}", &text[..head], &text[tail..])
    };
    let (mut lo, mut hi) = (0, offsets.len() - 1);
    while lo + 1 < hi {
        let mid = (lo + hi) / 2;
        if text_width(ui, &shortened(mid), font) <= width {
            lo = mid;
        } else {
            hi = mid;
        }
    }
    shortened(lo)
}

pub fn logo_texture(ctx: &Context) -> TextureHandle {
    let id = Id::new("layercake app icon");
    if let Some(texture) = ctx.data(|d| d.get_temp(id)) {
        return texture;
    }
    let icon = crate::app_icon();
    let pixels =
        ColorImage::from_rgba_unmultiplied([icon.width as usize, icon.height as usize], &icon.rgba);
    let texture = ctx.load_texture("layercake-icon", pixels, TextureOptions::LINEAR);
    ctx.data_mut(|d| d.insert_temp(id, texture.clone()));
    texture
}

const UV: Rect = Rect::from_min_max(Pos2::ZERO, pos2(1., 1.));

pub fn logo(ui: &Ui, rect: Rect) {
    ui.painter()
        .image(logo_texture(ui.ctx()).id(), rect, UV, Color32::WHITE);
}

fn artwork(name: &str) -> &'static [u8] {
    macro_rules! bundled {
        ($($file:literal),*) => {
            match name {
                $($file => include_bytes!(concat!("../../../assets/icons/lucide/", $file, ".svg")),)*
                _ => panic!("missing Preview icon: {name}"),
            }
        };
    }
    bundled!(
        "folder-open",
        "refresh-cw",
        "power",
        "file-output",
        "maximize",
        "minimize",
        "chevron-down",
        "chevron-right",
        "chevron-up",
        "play",
        "pause",
        "rotate-ccw",
        "check",
        "plus"
    )
}

/// Store the coverage mask once per device size so changes of state need only a tint.
pub fn icon(ui: &Ui, name: &str, rect: Rect, color: Color32) {
    if !ui.is_rect_visible(rect) {
        return;
    }
    let px = (rect.width() * ui.ctx().pixels_per_point()).round().max(1.) as u32;
    let id = Id::new(("preview-icon", name, px));
    let texture = ui
        .data(|d| d.get_temp::<TextureHandle>(id))
        .unwrap_or_else(|| {
            let tree = usvg::Tree::from_data(artwork(name), &usvg::Options::default())
                .expect("bundled SVG");
            let mut pixmap = tiny_skia::Pixmap::new(px, px).unwrap();
            let scale = px as f32 / tree.size().width();
            resvg::render(
                &tree,
                tiny_skia::Transform::from_scale(scale, scale),
                &mut pixmap.as_mut(),
            );
            let image = ColorImage::new(
                [px as usize; 2],
                pixmap
                    .pixels()
                    .iter()
                    .map(|p| Color32::from_white_alpha(p.alpha()))
                    .collect(),
            );
            let texture = ui.ctx().load_texture(name, image, TextureOptions::LINEAR);
            ui.data_mut(|d| d.insert_temp(id, texture.clone()));
            texture
        });
    ui.painter().image(texture.id(), rect, UV, color);
}

pub const BAR: f32 = 14.;

/// Use the same rail and step buttons for form lists and the unscaled canvas.
/// The scroll area retains the offset and handles touch and wheel input.
pub fn scroll_list(ui: &mut Ui, area: ScrollArea, contents: impl FnOnce(&mut Ui)) {
    let scroll = &mut ui.spacing_mut().scroll;
    *scroll = eframe::egui::style::ScrollStyle::solid();
    scroll.bar_width = BAR;
    scroll.bar_inner_margin = 0.;
    let output = area
        .scroll_source(eframe::egui::scroll_area::ScrollSource {
            scroll_bar: false,
            drag: ui.input(|i| i.any_touches()),
            mouse_wheel: true,
        })
        .show(ui, contents);
    let rect = output.inner_rect;
    if output.content_size.y > rect.height() {
        let rail = Rect::from_min_size(rect.right_top(), vec2(BAR, rect.height()));
        let mut state = output.state;
        let offset = state.offset.y;
        scrollbar(ui, rail, 1, output.content_size.y, &mut state.offset.y);
        if state.offset.y != offset {
            state.store(ui.ctx(), output.id);
            ui.ctx().request_repaint();
        }
    }
}

pub fn scrollbar(ui: &Ui, rail: Rect, axis: usize, total: f32, offset: &mut f32) {
    let length = rail.size()[axis];
    let travel = length - 2. * BAR;
    if travel <= 0. || length >= total {
        return;
    }
    let range = total - length;
    let thumb_len = (travel * length / total).max(12.).min(travel);
    let start = rail.min[axis] + BAR;
    let mut thumb = rail;
    thumb.min[axis] = start + *offset / range * (travel - thumb_len);
    thumb.max[axis] = thumb.min[axis] + thumb_len;
    let response = ui.interact(
        rail,
        ui.id().with(("scroll", axis)),
        Sense::click_and_drag(),
    );
    if response.dragged() && travel > thumb_len {
        *offset += response.drag_delta()[axis] * range / (travel - thumb_len);
    } else if response.clicked()
        && let Some(pos) = response.interact_pointer_pos()
    {
        let x = pos[axis];
        *offset += if x < start {
            -32.
        } else if x > start + travel {
            32.
        } else if x < thumb.min[axis] {
            -length
        } else if x > thumb.max[axis] {
            length
        } else {
            0.
        };
    }
    *offset = offset.clamp(0., range);
    let p = ui.painter();
    p.rect_filled(rail, 0., rgb(0x141822));
    let mut arrow = rail;
    for (pos, direction) in [(rail.min[axis], -1.), (rail.max[axis] - BAR, 1.)] {
        arrow.min[axis] = pos;
        arrow.max[axis] = pos + BAR;
        p.rect_filled(arrow.shrink(0.5), 0., rgb(0x353c4c));
        let dir = if axis == 0 { Vec2::X } else { Vec2::Y } * direction;
        let c = arrow.center();
        p.add(Shape::convex_polygon(
            vec![
                c + dir * 2.,
                c - dir * 2. + dir.rot90() * 4.,
                c - dir * 2. - dir.rot90() * 4.,
            ],
            rgb(0xa3aabb),
            Stroke::NONE,
        ));
    }
    p.rect(
        thumb.shrink(0.5),
        0.,
        if response.hovered() {
            rgb(0x465266)
        } else {
            rgb(0x353c4c)
        },
        Stroke::new(1.0_f32, rgb(0x485060)),
        StrokeKind::Inside,
    );
}
