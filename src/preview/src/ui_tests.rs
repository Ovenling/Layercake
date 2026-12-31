//! Send real keyboard and pointer events through the same update as eframe.
//! Click the painted labels so the test also catches hidden or clipped controls.
use crate::{Preview, backend::Options, style};
use eframe::egui::*;
use std::{
    fs,
    time::{Duration, Instant},
};

#[test]
fn light_desktop_keeps_preview_controls_readable() {
    let ctx = Context::default();
    style::theme(&ctx);
    let _ = ctx.run(
        RawInput {
            system_theme: Some(Theme::Light),
            ..Default::default()
        },
        |ctx| {
            assert_eq!(ctx.theme(), Theme::Dark);
            let style = ctx.style();
            assert!(style.visuals.dark_mode);
            assert_eq!(style.visuals.text_color(), style::rgb(0xe8ebf4));
        },
    );
}

pub(crate) struct Window {
    ctx: Context,
    pub(crate) app: Preview,
    pub(crate) dir: tempfile::TempDir,
    pub(crate) size: Vec2,
    labels: Vec<(String, Rect)>,
}

impl Window {
    pub(crate) fn new() -> Self {
        let dir = tempfile::tempdir().unwrap();
        let file = dir.path().join("Interactive.motion.lua");
        fs::write(&file, r##"local i=Layercake.inputs
            return Layercake.composition {
              width=960,height=540,fps=60,duration_in_frames=150,
              inputs={
                badge=i.object{fields={enabled=i.boolean{default=true}}},
                bars=i.array{items=i.object{fields={active=i.boolean{default=true}}},
                  default={{active=false}}, min_length=1,max_length=2},
                group=i.group{title="Options",description="A description that wraps over several lines in a narrow inspector.",
                  items={show=i.boolean{title="A long field title that must wrap when the inspector is narrow",default=true}}}
              },
              setup=function(scene,p)
                scene:rectangle{x=0,y=0,width=#p.bars*80,height=50,fill=p.badge.enabled and "#ff0088" or "#225544"}
                scene:text{text="Inspector test",x=90,y=60}
              end
            }"##).unwrap();
        let opts = Options::parse(
            [
                file.to_string_lossy().into_owned(),
                "--backend=software".into(),
            ]
            .into_iter(),
        )
        .unwrap()
        .unwrap();
        let ctx = Context::default();
        style::theme(&ctx);
        ctx.style_mut(|s| s.animation_time = 0.);
        let app = Preview::new(opts, &ctx).unwrap();
        let mut screen = Self {
            ctx,
            app,
            dir,
            size: vec2(1220., 780.),
            labels: vec![],
        };
        screen.wait(|p| p.texture.is_some() && !p.session.rendering);
        screen
    }

    pub(crate) fn draw(&mut self, events: Vec<Event>) {
        let output = self.ctx.run(
            RawInput {
                screen_rect: Some(Rect::from_min_size(Pos2::ZERO, self.size)),
                events,
                ..Default::default()
            },
            |ctx| self.app.update_screen(ctx),
        );
        self.labels.clear();
        for clipped in output.shapes {
            if let Shape::Text(text) = clipped.shape {
                let rect = text.visual_bounding_rect().intersect(clipped.clip_rect);
                if rect.is_positive() {
                    self.labels.push((text.galley.text().into(), rect));
                }
            }
        }
        assert!(
            !self.app.failed && self.app.error.is_empty(),
            "{}",
            self.app.error
        );
    }

    pub(crate) fn wait(&mut self, done: impl Fn(&Preview) -> bool) {
        let start = Instant::now();
        loop {
            self.draw(vec![]);
            if done(&self.app) {
                break;
            }
            assert!(
                start.elapsed() < Duration::from_secs(15),
                "timed out with {:?}",
                self.labels
            );
            std::thread::sleep(Duration::from_millis(10));
        }
    }

    pub(crate) fn label(&self, text: &str) -> Option<Rect> {
        self.labels
            .iter()
            .rev()
            .find(|(label, _)| label == text)
            .map(|(_, rect)| *rect)
    }

    pub(crate) fn click(&mut self, text: &str) {
        // Modal centering and clipping settle after the initial sizing pass.
        self.draw(vec![]);
        self.draw(vec![]);
        let pos = self
            .label(text)
            .unwrap_or_else(|| panic!("Missing {text} in {:?}", self.labels))
            .center();
        self.click_at(pos);
    }

    pub(crate) fn click_at(&mut self, pos: Pos2) {
        for pressed in [true, false] {
            self.draw(vec![
                Event::PointerMoved(pos),
                Event::PointerButton {
                    pos,
                    button: PointerButton::Primary,
                    pressed,
                    modifiers: Modifiers::NONE,
                },
            ]);
        }
        self.draw(vec![]);
    }

    pub(crate) fn key(&mut self, key: Key) {
        for pressed in [true, false] {
            self.draw(vec![Event::Key {
                key,
                physical_key: None,
                pressed,
                repeat: false,
                modifiers: Modifiers::NONE,
            }]);
        }
    }
}

#[test]
#[ignore = "requires the native worker and Lua host"]
fn screenshot_waits_for_an_asynchronous_readback() {
    let mut window = Window::new();
    let path = window.dir.path().join("capture.png");
    window.app.opts.screenshot = Some(path.clone());
    // Simulate a GPU that needs more submissions before mapping its buffer.
    // There is no input or animation to wake the event loop.
    for frame in 0..6 {
        let out = window
            .ctx
            .run(RawInput::default(), |ctx| window.app.screenshot(ctx));
        let viewport = &out.viewport_output[&ViewportId::ROOT];
        assert_eq!(
            viewport
                .commands
                .iter()
                .filter(|cmd| matches!(cmd, ViewportCommand::Screenshot(_)))
                .count(),
            usize::from(frame == 0)
        );
        assert!(
            viewport.repaint_delay <= Duration::from_millis(50),
            "{frame}: {:?}",
            viewport.repaint_delay
        );
    }
    let image = ColorImage::filled([3, 2], Color32::GOLD);
    window.draw(vec![Event::Screenshot {
        viewport_id: ViewportId::ROOT,
        user_data: Default::default(),
        image: image.into(),
    }]);
    assert_eq!(&fs::read(path).unwrap()[..8], b"\x89PNG\r\n\x1a\n");
}

#[test]
#[ignore = "requires the native worker and Lua host"]
fn about_shows_licenses_and_blocks_playhead_shortcuts() {
    let mut s = Window::new();
    // About and licenses are available from the application menu.
    s.click("Layercake Preview");
    s.click("About Layercake");
    s.draw(vec![]);
    s.key(Key::End);
    assert_eq!(s.app.opts.frame, 0);
    for label in [
        "ovenl.ing/layercake",
        "Copy system information",
        "Licenses",
        "FFmpeg",
        "Third-party licenses",
        "Layercake uses FFmpeg",
        "LGPLv3",
        "GPLv3",
        "FFmpeg source",
    ] {
        assert!(s.label(label).is_some(), "{label}");
    }
    // Check every paragraph against the file shipped with the installers.
    s.size.y = 1100.;
    s.draw(vec![]);
    s.draw(vec![]);
    let notice = include_str!("../../../packaging/FFmpeg-NOTICE.txt").replace("\r\n", "\n");
    for text in notice.trim().split("\n\n") {
        assert!(s.label(&text.replace('\n', " ")).is_some(), "{text}");
    }
    s.click("Copy system information");
    s.draw(vec![]);
    assert!(s.label("System information copied").is_some());
    s.click("Close");
    assert!(s.label("Third-party licenses").is_none());
    s.size = vec2(780., 520.);
    s.draw(vec![]);
    s.click("Layercake Preview");
    s.click("About Layercake");
    s.draw(vec![]);
    assert!(s.label("Layercake uses FFmpeg").is_some());
    s.key(Key::Escape);
    assert!(s.label("Third-party licenses").is_none());
}

#[test]
#[ignore = "requires the native worker and Lua host"]
fn canvas_shortcuts_inspection_and_export() {
    let mut s = Window::new();
    assert!(s.label("View: Fit up to 100%").is_some());
    s.key(Key::Num1);
    assert!(s.label("View: 100%").is_some());
    assert_eq!(s.app.view.scale, 50);
    s.key(Key::F);
    assert!(s.label("View: Fit").is_some());
    s.key(Key::ArrowRight);
    assert_eq!(s.app.opts.frame, 1);
    s.key(Key::K);
    assert_eq!(s.app.opts.frame, 61);
    s.key(Key::End);
    assert_eq!(s.app.opts.frame, 149);
    s.key(Key::Home);
    assert_eq!(s.app.opts.frame, 0);
    s.key(Key::F11);
    assert!(s.label("Layercake Preview").is_none() && s.label("Edit fields…").is_none());
    assert!(s.label("Interactive.motion.lua").is_some() && s.label("Cues").is_some());
    s.key(Key::Escape);
    assert!(s.label("Edit fields…").is_some());
    s.click("Preview resolution: 50%");
    s.click("Preview resolution: 100%");
    s.wait(|p| p.texture.as_ref().unwrap().size() == [960, 540]);
    assert!(s.label("View: Fit").is_some());
    s.click("Layercake Preview");
    s.click("Inspector");
    s.click("Layers");
    assert!(s.label("Resources").is_some());
    s.click("Rectangle");
    s.wait(|p| !p.session.selected.is_empty() && p.inspector["selected"] == p.session.selected);
    assert!(
        s.app.inspector["properties"]
            .as_array()
            .is_some_and(|a| a.iter().any(|p| p["name"] == "width"))
    );
    s.click("Layercake Preview");
    s.click("Inspector");
    s.click("Stats");
    assert!(s.label("Frame timings").is_some());
    s.click("Layercake Preview");
    s.click("Inspector");
    s.click("Log");
    assert_eq!(s.app.view.tab, "Log");
    let play = s.label("Cues").unwrap().center() - vec2(0., 44.);
    s.click_at(play);
    assert!(s.app.clock.is_some());
    s.click("Export…");
    assert!(s.app.clock.is_none() && s.app.export.open);
    s.click("Close");
    assert!(!s.app.export.open);
    assert_eq!(fs::read_dir(s.dir.path()).unwrap().count(), 1);
}

#[test]
#[ignore = "requires the native worker and Lua host"]
fn compound_input_edits_and_cancellation() {
    let mut s = Window::new();
    let original = s.app.draft.clone();
    s.click("Edit fields…");
    assert!(s.app.editors.open());
    s.click("True");
    s.click("Cancel");
    assert!(!s.app.editors.open());
    assert_eq!(s.app.draft, original);
    s.click("Edit fields…");
    s.click("True");
    s.click("Apply");
    s.wait(|p| p.opts.props["badge"]["enabled"] == false && !p.session.rendering);
    s.click("Edit items (1)…");
    assert!(s.label("Remove").is_none());
    s.click("Add item");
    assert!(s.label("Item 2").is_some() && s.label("Add item").is_none());
    s.click("Apply");
    s.wait(|p| p.opts.props["bars"][1]["active"] == true);
    s.click("Edit items (2)…");
    s.click("Remove");
    s.click("Apply");
    s.wait(|p| {
        p.opts.props["bars"]
            .as_array()
            .is_some_and(|items| items.len() == 1)
    });
    s.click("Layercake Preview");
    s.click("Reset all");
    s.wait(|p| p.opts.props == original && p.draft == original);
    for size in [vec2(1000., 700.), vec2(1550., 940.)] {
        s.size = size;
        s.draw(vec![]);
        s.draw(vec![]);
        let desc = s
            .label("A description that wraps over several lines in a narrow inspector.")
            .unwrap();
        let title = s
            .label("A long field title that must wrap when the inspector is narrow")
            .unwrap();
        assert!(title.top() >= desc.bottom() - 1. && title.right() <= size.x);
    }
    s.click("Options");
    assert!(
        s.label("A long field title that must wrap when the inspector is narrow")
            .is_none()
    );
    assert_eq!(fs::read_dir(s.dir.path()).unwrap().count(), 1);
}

#[test]
#[ignore = "requires the native worker and Lua host"]
fn preview_geometry_with_and_without_the_input_dock() {
    let mut window = Window::new();
    for size in [vec2(1487., 1058.), vec2(1000., 700.)] {
        for side in [true, false] {
            window.app.view.side = side;
            window.size = size;
            window.draw(vec![]);
            let output = window.ctx.run(
                RawInput {
                    screen_rect: Some(Rect::from_min_size(Pos2::ZERO, size)),
                    ..Default::default()
                },
                |ctx| window.app.update_screen(ctx),
            );
            let panels: Vec<_> = output
                .shapes
                .iter()
                .filter_map(|shape| {
                    if let Shape::Rect(r) = &shape.shape {
                        Some((r.fill, r.rect))
                    } else {
                        None
                    }
                })
                .collect();
            let right = size.x - 12. - if side { 396. } else { 0. };
            let assert_panel = |color, rect| {
                assert!(
                    panels.contains(&(style::rgb(color), rect)),
                    "missing {color:x} at {rect:?}, found {panels:?}"
                );
            };
            assert_panel(0x0b1321, Rect::from_min_size(Pos2::ZERO, vec2(size.x, 58.)));
            assert_panel(
                0x090c13,
                Rect::from_min_max(pos2(16., 116.), pos2(right, size.y - 218.)),
            );
            assert_panel(
                0x0b1321,
                Rect::from_min_max(pos2(16., size.y - 204.), pos2(right, size.y - 54.)),
            );
            assert_panel(
                0x0d1622,
                Rect::from_min_max(pos2(0., size.y - 38.), size.to_pos2()),
            );
            assert_eq!(window.label("Edit fields…").is_some(), side);
            for hidden in [
                "Inspector",
                "Layout",
                "Layers",
                "Stats",
                "Project",
                "Guides",
            ] {
                assert!(window.label(hidden).is_none(), "{hidden}");
            }
            let scale = window.label("Preview resolution: 50%").unwrap();
            let fit = window.label("View: Fit up to 100%").unwrap();
            assert!(fit.right() < scale.left() && scale.right() < right - 36.);
        }
    }
}

#[test]
#[ignore = "requires the native worker and Lua host"]
fn timeline_tick_and_quick_shortcuts_survive_batched_input() {
    let mut w = Window::new();
    let pos = w.label("1s").unwrap().center();
    let pointer = |pressed| Event::PointerButton {
        pos,
        button: PointerButton::Primary,
        pressed,
        modifiers: Modifiers::NONE,
    };
    w.draw(vec![
        Event::PointerMoved(pos),
        pointer(true),
        pointer(false),
    ]);
    assert_eq!(w.app.opts.frame, 60);
    let output = w.ctx.run(
        RawInput {
            events: vec![Event::Key {
                key: Key::Q,
                physical_key: None,
                pressed: true,
                repeat: false,
                modifiers: Modifiers::COMMAND,
            }],
            // The platform may release the modifier before this frame is processed.
            modifiers: Modifiers::NONE,
            ..Default::default()
        },
        |ctx| w.app.update_screen(ctx),
    );
    assert!(
        output.viewport_output[&ViewportId::ROOT]
            .commands
            .contains(&ViewportCommand::Close)
    );
}
