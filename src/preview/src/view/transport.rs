use super::*;
use crate::timeline::{Timeline, timecode};

impl Preview {
    pub(super) fn transport(&mut self, ui: &mut Ui, rect: Rect) {
        ui.painter().rect(
            rect,
            6.,
            PANEL,
            Stroke::new(1.0_f32, rgb(0x213149)),
            StrokeKind::Inside,
        );
        let fps = self.opts.fps;
        let duration = self.opts.duration;
        let frame = self.opts.frame;
        let digits = duration.to_string().len();
        let width = (text_width(ui, &format!("Frame {duration} / {duration}"), &regular(12.))
            .max(text_width(ui, &timecode(duration - 1, fps), &bold(16.))))
        .round()
            + 2.;
        let count = self
            .audio
            .as_ref()
            .and_then(|a| a.cues.as_array())
            .map_or(0, Vec::len);
        let start = rect.left() + 10.;
        let y = rect.center().y;
        let mode_width = self.view.ruler.modes(ui, pos2(start, y + 9.), count);
        let left_width = mode_width.max(width + 44.);
        let split = start + left_width + 7.;
        ui.painter().vline(
            split + 0.5,
            y - 43.0..=y + 43.,
            Stroke::new(1.0_f32, rgb(0x30435e)),
        );
        let controls =
            Rect::from_x_y_ranges(start..=start + left_width - width - 8., y - 39.0..=y - 1.);
        let play = ui.interact(controls, ui.id().with("play"), Sense::click());
        let (glyph, label) = if self.clock.is_none() {
            ("play", "Play")
        } else {
            ("pause", "Pause")
        };
        play.widget_info(|| WidgetInfo::labeled(WidgetType::Button, true, label));
        let color = if play.hovered() || play.has_focus() {
            rgb(0x8458ff)
        } else {
            rgb(0x7045ef)
        };
        ui.painter().rect(
            controls,
            5.,
            color,
            Stroke::new(1.0_f32, rgb(0xaa89ff)),
            StrokeKind::Inside,
        );
        icon(
            ui,
            glyph,
            Rect::from_center_size(controls.center(), Vec2::splat(22.)),
            Color32::WHITE,
        );
        if play
            .on_hover_cursor(CursorIcon::PointingHand)
            .on_hover_text(label)
            .clicked()
        {
            self.toggle();
        }
        let x = controls.right() + 8.;
        ui.painter().text(
            pos2(x, y - 29.),
            Align2::LEFT_CENTER,
            timecode(frame, fps),
            bold(16.),
            rgb(0xe8ebf4),
        );
        let mut counter = ui.new_child(
            UiBuilder::new().max_rect(Rect::from_min_size(pos2(x, y - 17.), vec2(width, 16.))),
        );
        let style = counter.style_mut();
        style.drag_value_text_style = TextStyle::Body;
        style.spacing.button_padding = Vec2::ZERO;
        style.spacing.interact_size = vec2(0., 16.);
        style.visuals.override_text_color = Some(MUTED);
        style.visuals.button_frame = false;
        let mut display = frame + 1;
        if counter
            .add(
                DragValue::new(&mut display)
                    .range(1..=duration)
                    .prefix("Frame ")
                    .suffix(format!(" / {duration}"))
                    .custom_formatter(move |n, _| format!("{:0digits$}", n as u32)),
            )
            .changed()
        {
            self.seek(display as i64 - 1);
        }

        let mut ruler = ui.new_child(UiBuilder::new().max_rect(Rect::from_min_max(
            pos2(split + 8., rect.top() + 8.),
            rect.max - vec2(10., 8.),
        )));
        ruler.shrink_clip_rect(ruler.max_rect());
        if let Some(n) = self.view.ruler.show(
            &mut ruler,
            Timeline {
                fps,
                frame,
                duration,
                sections: &self.info["sections"],
                markers: &self.info["markers"],
                suggestions: self.audio.as_ref().map(|a| &a.cues).unwrap_or(&Value::Null),
            },
        ) {
            self.seek(n as i64);
        }
    }
}
