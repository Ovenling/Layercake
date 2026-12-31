use crate::style::{ACCENT, regular, rgb, text_width};
use eframe::egui::*;
use serde_json::Value;

const GOLD: Color32 = Color32::from_rgb(255, 216, 74);
const SLIDER_HEIGHT: f32 = 48.;
const LANE: f32 = SLIDER_HEIGHT + 53.;
#[derive(Default)]
pub struct Ruler {
    audio: bool,
    focus: Option<Id>,
    selected: Option<u32>,
    offset: f32,
}
pub struct Timeline<'a> {
    pub fps: u32,
    pub frame: u32,
    pub duration: u32,
    pub sections: &'a Value,
    pub markers: &'a Value,
    pub suggestions: &'a Value,
}
fn progress(scenes: &Value, frame: f64, duration: u32) -> Option<f64> {
    if scenes.as_array().is_none_or(Vec::is_empty) {
        return (0.0..duration as f64)
            .contains(&frame)
            .then_some(frame / duration as f64);
    }
    scenes
        .as_array()?
        .iter()
        .filter_map(|span| {
            let start = span["from"].as_f64()?;
            let end = span["to"].as_f64()?;
            (start..end).contains(&frame).then_some((start, end))
        })
        .max_by(|a, b| a.0.total_cmp(&b.0))
        .map(|(a, b)| (frame - a) / (b - a))
}
fn ticks(duration: u32, fps: u32) -> (u64, u64) {
    let seconds = duration as f64 / fps as f64;
    let step = if seconds <= 10. {
        1
    } else if seconds <= 60. {
        5
    } else if seconds <= 300. {
        30
    } else if seconds <= 600. {
        60
    } else {
        300
    };
    let major = step * fps as u64;
    let divisor = [5, 4, 3, 2, 1]
        .into_iter()
        .find(|n| major.is_multiple_of(*n))
        .unwrap();
    (major, major / divisor)
}
pub fn timecode(frame: u32, fps: u32) -> String {
    format!(
        "{:02}:{:02}.{:02}",
        frame / fps / 60,
        frame / fps % 60,
        frame % fps
    )
}
struct Cue<'a> {
    frame: u32,
    name: &'a str,
    time: f64,
}
impl Timeline<'_> {
    fn cues(&self, audio: bool) -> Vec<Cue<'_>> {
        let mut cues = Vec::new();
        for cue in (if audio {
            self.suggestions
        } else {
            self.markers
        })
        .as_array()
        .into_iter()
        .flatten()
        {
            let frame = if audio {
                cue["time"].as_f64().unwrap_or(-1.) * self.fps as f64
            } else {
                cue["frame"]
                    .as_f64()
                    .or_else(|| cue["at"].as_f64())
                    .unwrap_or(-1.)
            };
            if frame < 0. || frame.round() >= self.duration as f64 {
                continue;
            }
            cues.push(Cue {
                frame: frame.round() as u32,
                name: cue[if audio { "kind" } else { "name" }]
                    .as_str()
                    .unwrap_or("Cue"),
                time: frame / self.fps as f64,
            });
        }
        cues.sort_by_key(|c| c.frame);
        cues
    }

    fn paint_sections(
        &self,
        ui: &Ui,
        p: &Painter,
        response: &Response,
        area: Rect,
        x: impl Fn(f64) -> f32,
    ) {
        let head = x(self.frame as f64);
        let y = area.top();
        let track = Rect::from_x_y_ranges(area.x_range(), y + 11.0..=y + 21.);
        let scenes = self.sections["scenes"]
            .as_array()
            .map_or(&[][..], Vec::as_slice);
        if scenes.is_empty() {
            segment(ui, p, track, head, "");
        }
        let mut tip = None;
        for (key, spans) in [
            ("scenes", scenes),
            (
                "transitions",
                self.sections["transitions"]
                    .as_array()
                    .map_or(&[][..], Vec::as_slice),
            ),
        ] {
            for span in spans {
                let (Some(start), Some(stop)) = (span["from"].as_f64(), span["to"].as_f64()) else {
                    continue;
                };
                if start < 0. || stop <= start {
                    continue;
                }
                let r = Rect::from_x_y_ranges(x(start)..=x(stop), track.y_range());
                let name = span["name"].as_str().unwrap_or_default();
                let transition = key == "transitions";
                if response
                    .hover_pos()
                    .is_some_and(|pos| pos.y < y + SLIDER_HEIGHT && r.x_range().contains(pos.x))
                {
                    tip = Some(if transition {
                        format!("{name} · {:.2} s", (stop - start) / self.fps as f64)
                    } else {
                        name.to_owned()
                    });
                }
                if transition {
                    if r.width() < 2. {
                        continue;
                    }
                    let clipped = p.with_clip_rect(r);
                    clipped.rect_filled(r, 0., rgb(0x5744ad));
                    let mut at = r.left() - 10.;
                    while at < r.right() {
                        clipped.line_segment(
                            [pos2(at, r.bottom()), pos2(at + 10., r.top())],
                            Stroke::new(1.0_f32, rgb(0xb8a4ff)),
                        );
                        at += 5.;
                    }
                } else {
                    let gap = |inside| if inside { 2. } else { 0. };
                    segment(
                        ui,
                        p,
                        r.with_min_x(r.left() + gap(r.left() > area.left()))
                            .with_max_x(r.right() - gap(r.right() < area.right())),
                        head,
                        name,
                    );
                }
            }
        }
        if let Some(tip) = tip {
            response.clone().on_hover_text(tip);
        }
    }

    fn paint_ticks(&self, p: &Painter, response: &Response, x: impl Fn(f64) -> f32) -> Option<u32> {
        let end = self.duration - 1;
        let rect = response.rect;
        let (major, minor) = ticks(self.duration, self.fps);
        let stride = minor * ((end as u64 / minor) / 4096 + 1);
        let mut snap = None;
        let tick_y = rect.top() + SLIDER_HEIGHT;
        for f in (0..=end as u64).step_by(stride as usize) {
            let at = x(f as f64);
            let big = f % major == 0;
            p.vline(
                at.floor() + 0.5,
                tick_y + 1.0..=tick_y + if big { 8. } else { 5. },
                Stroke::new(1.0_f32, if big { rgb(0x91a4c0) } else { rgb(0x354d6b) }),
            );
            let label = if big {
                let text = p.layout_no_wrap(
                    format!("{}s", f / self.fps as u64),
                    regular(11.),
                    rgb(0x9bafcb),
                );
                let left = (at - text.size().x * 0.5)
                    .clamp(rect.left(), (rect.right() - text.size().x).max(rect.left()));
                let r = Rect::from_min_size(pos2(left, tick_y + 13.), text.size());
                p.galley(r.min, text, Color32::WHITE);
                Some(r)
            } else {
                None
            };
            if let Some(pos) = response.hover_pos()
                && ((pos.y >= tick_y && pos.y <= tick_y + 8. && (at - pos.x).abs() <= 5.)
                    || label.is_some_and(|r| r.expand(2.).contains(pos)))
            {
                snap = Some(f as u32);
            }
        }
        snap
    }
}

impl Ruler {
    pub fn focused(&self, ctx: &Context) -> bool {
        self.focus.is_some_and(|id| ctx.memory(|m| m.has_focus(id)))
    }
    pub fn modes(&mut self, ui: &Ui, at: Pos2, count: usize) -> f32 {
        let audio = if count == 0 {
            self.audio = false;
            "Audio suggestions".to_owned()
        } else {
            format!("Audio suggestions · {count}")
        };
        let mut x = at.x;
        for (mode, label) in [(false, "Cues"), (true, audio.as_str())] {
            let enabled = !mode || count > 0;
            let width = text_width(ui, label, &regular(11.)).ceil() + if mode { 17. } else { 19. };
            let rect = Rect::from_min_size(pos2(x, at.y), vec2(width, 30.));
            x += width;
            let response = ui.interact(
                rect,
                ui.id().with(("cue-mode", mode)),
                if enabled {
                    Sense::click()
                } else {
                    Sense::hover()
                },
            );
            if response.clicked() && enabled {
                self.audio = mode;
            }
            let selected = mode == self.audio;
            response.widget_info(|| {
                WidgetInfo::selected(WidgetType::SelectableLabel, enabled, selected, label)
            });
            let radius = if mode {
                CornerRadius {
                    se: 4,
                    ne: 4,
                    ..CornerRadius::ZERO
                }
            } else {
                CornerRadius {
                    sw: 4,
                    nw: 4,
                    ..CornerRadius::ZERO
                }
            };
            let (fill, border, color) = if selected {
                (rgb(0x7045ef), rgb(0xaa89ff), Color32::WHITE)
            } else {
                (
                    if enabled && response.hovered() {
                        rgb(0x213653)
                    } else {
                        rgb(0x121f30)
                    },
                    rgb(0x344c70),
                    if enabled {
                        rgb(0xc7d2e8)
                    } else {
                        rgb(0x70839f)
                    },
                )
            };
            ui.painter().rect(
                rect,
                radius,
                fill,
                Stroke::new(1.0_f32, border),
                StrokeKind::Inside,
            );
            ui.painter().text(
                rect.center() - vec2(1., 0.),
                Align2::CENTER_CENTER,
                label,
                regular(11.),
                color,
            );
            if mode {
                response.on_hover_text("Show suggested beats and onsets from the soundtrack. Alt+Left / Right to navigate. Right-click a suggestion to copy its time or progress.");
            }
        }
        x - at.x
    }
    pub fn show(&mut self, ui: &mut Ui, t: Timeline<'_>) -> Option<u32> {
        let end = t.duration - 1;
        let (rect, response) = ui.allocate_exact_size(
            vec2(ui.available_width(), SLIDER_HEIGHT + 86.),
            Sense::click_and_drag(),
        );
        self.focus = Some(response.id);
        let area = rect.shrink2(vec2(7., 0.));
        if !area.is_positive() {
            return None;
        }
        let y = rect.top();
        let x = |f: f64| area.left() + area.width() * (f / end.max(1) as f64).clamp(0., 1.) as f32;
        let p = ui.painter_at(rect);
        let head = x(t.frame as f64);
        let mut seek = None;
        let cues = t.cues(self.audio);
        let alt = ui.input(|i| i.modifiers.alt);
        if (self.audio && alt && (!ui.ctx().wants_keyboard_input() || response.has_focus()))
            || (!self.audio && response.has_focus() && alt)
        {
            if ui.input(|i| i.key_pressed(Key::ArrowRight)) {
                seek = cues.iter().find(|c| c.frame > t.frame).map(|c| c.frame);
            }
            if ui.input(|i| i.key_pressed(Key::ArrowLeft)) {
                seek = cues
                    .iter()
                    .rev()
                    .find(|c| c.frame < t.frame)
                    .map(|c| c.frame);
            }
        }
        t.paint_sections(ui, &p, &response, area, x);
        let snap = t.paint_ticks(&p, &response, x);
        let tick_y = y + SLIDER_HEIGHT;
        p.hline(
            area.x_range(),
            y + LANE,
            Stroke::new(1.5_f32, rgb(0x3b516f)),
        );
        p.vline(head, y + 2.0..=y + LANE, Stroke::new(1.5_f32, ACCENT));
        p.circle_filled(pos2(head, y + 7.), 6., ACCENT);
        p.circle_filled(pos2(head, y + LANE), 4., ACCENT);
        let mut over_cue = false;
        if self.audio {
            for (i, cue) in cues.iter().enumerate() {
                let cx = x(cue.frame as f64);
                let selected = self.selected == Some(cue.frame);
                let color = if cue.name == "beat" {
                    Color32::from_rgb(104, 216, 237)
                } else {
                    Color32::from_rgb(101, 214, 186)
                };
                let top = tick_y + if selected { 40. } else { 46. };
                p.vline(
                    cx,
                    top..=tick_y + 59.,
                    Stroke::new(if selected { 2.5f32 } else { 1.5f32 }, color),
                );
                p.circle_filled(pos2(cx, top), if selected { 6. } else { 2.5 }, color);
                let r = ui
                    .interact(
                        Rect::from_center_size(pos2(cx, tick_y + 50.), vec2(14., 22.)),
                        response.id.with(i),
                        Sense::click(),
                    )
                    .on_hover_text(format!("{} · {:.3} s", cue.name, cue.time));
                over_cue |= r.contains_pointer();
                if r.clicked() || r.secondary_clicked() {
                    self.selected = Some(cue.frame);
                }
                if r.clicked() {
                    seek = Some(cue.frame);
                }
                r.context_menu(|ui| {
                    if ui.button("Copy suggested time in seconds").clicked() {
                        ui.ctx().copy_text(format!("{:.3}", cue.time));
                        ui.close();
                    }
                    let value =
                        progress(&t.sections["scenes"], cue.time * t.fps as f64, t.duration);
                    if ui
                        .add_enabled(value.is_some(), Button::new("Copy scene progress (0–1)"))
                        .clicked()
                        && let Some(n) = value
                    {
                        ui.ctx().copy_text(
                            format!("{n:.12}")
                                .trim_end_matches('0')
                                .trim_end_matches('.')
                                .into(),
                        );
                        ui.close();
                    }
                });
            }
        } else {
            let active = cues.iter().rposition(|c| c.frame <= t.frame);
            let groups = cue_labels(ui, rect, &cues, x);
            for (index, group) in groups.into_iter().enumerate() {
                let anchor = pos2(group.x, y + LANE);
                let active = active.is_some_and(|i| group.indices.contains(&i));
                let color = if active { ACCENT } else { GOLD };
                let edge = if group.rect.bottom() < anchor.y {
                    group.rect.center_bottom()
                } else {
                    group.rect.center_top()
                };
                p.line_segment(
                    [anchor, edge],
                    Stroke::new(if active { 1.5_f32 } else { 1.0_f32 }, color),
                );
                p.circle_filled(anchor, if active { 5.5 } else { 4.5 }, color);
                let id = response.id.with(("cue", index));
                let button = ui
                    .interact(group.rect.expand(3.), id, Sense::click())
                    .union(ui.interact(
                        Rect::from_center_size(anchor, vec2(14., 16.)),
                        id.with("anchor"),
                        Sense::click(),
                    ));
                button.widget_info(|| {
                    WidgetInfo::selected(WidgetType::Button, true, active, &group.label)
                });
                let hover = button.hovered() || button.has_focus();
                if active || hover {
                    p.rect_filled(
                        group.rect,
                        4.,
                        if active { rgb(0x7045ef) } else { rgb(0x203550) },
                    );
                }
                label(
                    ui,
                    &p,
                    group.rect,
                    &group.label,
                    13.,
                    if active || hover {
                        Color32::WHITE
                    } else {
                        rgb(0xe2e9f5)
                    },
                );
                let list = &cues[group.indices];
                over_cue |= button.contains_pointer();
                if list.len() == 1 {
                    if button.clicked() {
                        seek = Some(list[0].frame);
                    }
                } else {
                    Popup::menu(&button).show(|ui| {
                        for c in list {
                            if ui.button(c.name).clicked() {
                                seek = Some(c.frame);
                                ui.close();
                            }
                        }
                    });
                }
                button
                    .on_hover_cursor(CursorIcon::PointingHand)
                    .on_hover_ui(|ui| {
                        for c in list {
                            ui.label(format!("{} · {:.2}s", c.name, c.time));
                        }
                    });
            }
        }
        if ((response.is_pointer_button_down_on() && ui.input(|i| i.pointer.primary_down()))
            || response.clicked()
            || response.drag_stopped_by(PointerButton::Primary))
            && seek.is_none()
            && (!over_cue || response.dragged())
            && let Some(pos) = response.interact_pointer_pos()
        {
            if ui.input(|i| i.pointer.primary_pressed()) {
                self.offset = if pos.y < y + 16. && (pos.x - head).abs() <= 7. {
                    pos.x - head
                } else {
                    0.
                };
                response.request_focus();
            }
            if response.clicked()
                && !ui.input(|i| i.pointer.primary_pressed())
                && (pos.y >= y + 16. || (pos.x - head).abs() > 7.)
            {
                self.offset = 0.;
            }
            let raw = ((pos.x - self.offset - area.left()) / area.width()).clamp(0., 1.);
            seek = Some(
                if response.dragged() { None } else { snap }
                    .unwrap_or_else(|| (raw * end as f32).round() as u32),
            );
        }
        if self.audio && seek.is_some() {
            self.selected = seek;
        }
        seek
    }
}
fn label(ui: &Ui, p: &Painter, rect: Rect, text: &str, size: f32, color: Color32) {
    let galley = WidgetText::from(RichText::new(text).font(regular(size)).color(color))
        .into_galley(
            ui,
            Some(TextWrapMode::Truncate),
            (rect.width() - 6.).max(1.),
            TextStyle::Body,
        );
    p.galley(rect.center() - galley.size() / 2., galley, color);
}

fn segment(ui: &Ui, p: &Painter, r: Rect, head: f32, name: &str) {
    if r.width() < 1. {
        return;
    }
    p.rect(
        r,
        2.,
        rgb(0x354d70),
        Stroke::new(1.0_f32, rgb(0x6383ad)),
        StrokeKind::Middle,
    );
    if head > r.left() {
        p.rect_filled(r.with_max_x(head.min(r.right())), 2., rgb(0x8056f1));
    }
    if r.width() >= 45. && !name.is_empty() {
        let label_rect = Rect::from_min_size(r.min + vec2(0., 15.), vec2(r.width(), 19.));
        label(ui, p, label_rect, name, 11., rgb(0xdce7f7));
    }
}

struct CueLabel {
    indices: std::ops::Range<usize>,
    label: String,
    x: f32,
    rect: Rect,
    below: bool,
}

/// Coincident cues share a menu. Nearby, distinct cues alternate above and
/// below the rail. Both passes keep the text in view without moving its anchor.
fn cue_labels(ui: &Ui, area: Rect, cues: &[Cue<'_>], x: impl Fn(f64) -> f32) -> Vec<CueLabel> {
    let mut groups = Vec::new();
    let mut previous = f32::NEG_INFINITY;
    let mut start = 0;
    let mut below = false;
    for group in cues.chunk_by(|a, b| a.frame == b.frame) {
        let anchor = x(group[0].frame as f64);
        let label = if group.len() == 1 {
            group[0].name.to_string()
        } else {
            format!("{} cues", group.len())
        };
        below = anchor - previous <= (area.width() * 0.08).max(120.) && !below;
        let width = (text_width(ui, &label, &regular(13.)).round() + 14.).min(150.);
        let top = area.top() + SLIDER_HEIGHT + if below { 65. } else { 28. };
        let rect = Rect::from_min_size(pos2(anchor - width / 2., top), vec2(width, 19.));
        groups.push(CueLabel {
            indices: start..start + group.len(),
            x: anchor,
            label,
            rect,
            below,
        });
        previous = anchor;
        start += group.len();
    }
    for below in [true, false] {
        let mut left = area.left() + 2.;
        for g in groups.iter_mut().filter(|g| g.below == below) {
            g.rect = g.rect.translate(vec2((left - g.rect.left()).max(0.), 0.));
            left = g.rect.right() + 10.;
        }
        let mut right = area.right() - 2.;
        for g in groups.iter_mut().rev().filter(|g| g.below == below) {
            g.rect = g.rect.translate(vec2((right - g.rect.right()).min(0.), 0.));
            right = g.rect.left() - 10.;
        }
    }
    groups
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;
    #[test]
    fn cuts_and_overlaps() {
        let sections = json!([{"from":0,"to":12},{"from":10,"to":20}]);
        assert_eq!(progress(&sections, 10., 20), Some(0.));
        assert_eq!(progress(&sections, 15., 20), Some(0.5));
        assert_eq!(progress(&sections, 20., 20), None);
        assert_eq!(progress(&Value::Null, 5., 20), Some(0.25));
    }
    #[test]
    fn ruler_ticks() {
        assert_eq!(ticks(365, 60), (60, 12));
        assert_eq!(ticks(2160, 60), (300, 60));
        assert_eq!(timecode(2159, 60), "00:35.59");
    }

    #[test]
    fn close_cues_use_both_lanes_and_only_coincident_cues_share_a_menu() {
        let cues = [0, 12, 40, 40, 399].map(|frame| Cue {
            frame,
            name: "Beat",
            time: frame as f64 / 60.,
        });
        let area = Rect::from_min_size(Pos2::ZERO, vec2(400., 134.));
        let _ = Context::default().run(RawInput::default(), |ctx| {
            CentralPanel::default().show(ctx, |ui| {
                let groups = cue_labels(ui, area, &cues, |frame| frame as f32);
                assert_eq!(groups.len(), 4);
                assert_eq!(groups[2].label, "2 cues");
                assert_eq!(groups[2].indices, 2..4);
                assert!(groups[1].below && !groups[0].below && !groups[2].below);
                assert!(groups[0].rect.right() < groups[2].rect.left());
                assert!(groups.iter().all(|g| area.contains_rect(g.rect)));
            });
        });
    }

    #[test]
    fn secondary_click_does_not_scrub() {
        let ctx = Context::default();
        let mut ruler = Ruler {
            audio: true,
            ..Default::default()
        };
        let mut rect = Rect::NOTHING;
        let mut seek = None;
        let mut draw = |events: Vec<Event>| {
            let _ = ctx.run(
                RawInput {
                    screen_rect: Some(Rect::from_min_size(Pos2::ZERO, vec2(800., 300.))),
                    events,
                    ..Default::default()
                },
                |ctx| {
                    CentralPanel::default().show(ctx, |ui| {
                        rect = ui.available_rect_before_wrap();
                        if let Some(f) = ruler.show(
                            ui,
                            Timeline {
                                fps: 30,
                                frame: 0,
                                duration: 121,
                                sections: &Value::Null,
                                markers: &Value::Null,
                                suggestions: &json!([{"kind":"beat","time":2.}]),
                            },
                        ) {
                            seek = Some(f);
                        }
                    });
                },
            );
            rect
        };
        let area = draw(vec![]);
        let pos = pos2(area.center().x - 2., area.top() + LANE);
        for pressed in [true, false] {
            draw(vec![
                Event::PointerMoved(pos),
                Event::PointerButton {
                    pos,
                    button: PointerButton::Secondary,
                    pressed,
                    modifiers: Modifiers::default(),
                },
            ]);
        }
        assert_eq!(seek, None);
    }
}
