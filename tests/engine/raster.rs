//! Independent pixel probes for shape coverage, text placement and motion.
//! These expectations use the authored geometry rather than font-specific
//! image hashes so desktop platforms can select different fallback faces.
use super::*;

fn alpha(frame: &Raster, x: u32, y: u32) -> u8 {
    (frame.pixels()[(y * frame.w + x) as usize] >> 24) as u8
}
fn row_width(frame: &Raster, y: u32) -> u32 {
    let mut xs = (0..frame.w).filter(|&x| alpha(frame, x, y) > 100);
    xs.next()
        .map_or(0, |first| xs.next_back().unwrap_or(first) + 1 - first)
}

fn label_alignment(frame: &Raster, columns: [(u32, u32); 3]) {
    for row in 0..6 {
        for (left, width) in columns {
            let mut top = [u32::MAX; 2];
            let mut bottom = [0; 2];
            for y in row * 320..(row + 1) * 320 {
                for x in left..left + width {
                    let [r, g, b, a] = pixel(frame, x, y).map(i32::from);
                    if a < 128 {
                        continue;
                    }
                    let group = if g > r + 40 && g > b + 40 {
                        0
                    } else if b > r + 20 && b > g + 10 {
                        1
                    } else {
                        continue;
                    };
                    top[group] = top[group].min(y);
                    bottom[group] = bottom[group].max(y)
                }
            }
            assert!(
                top[0] <= bottom[0] && top[1] < bottom[1],
                "row {row}, width {width}"
            );
            let delta = (top[0] + bottom[0]).abs_diff(top[1] + bottom[1]);
            assert!(
                delta <= 2,
                "row {row}, width {width}: text is {}px off centre",
                delta as f32 / 2.
            );
        }
    }
}
pub(super) fn check(name: &str, params: &Json, image: &Raster) {
    match name {
        "youtube_controls_alignment" => label_alignment(image, [(16, 200), (232, 360), (608, 640)]),
        "youtube_action_bar_alignment" => {
            label_alignment(image, [(16, 320), (352, 640), (1008, 960)])
        }
        "path_render_quality" if params["kind"] == "minified" => {
            for (x, y) in [(100, 45), (210, 50)] {
                assert!(alpha(image, x, y).abs_diff(89) <= 2)
            }
        }
        "text_background" if params["kind"] == "joined" => {
            assert!(
                row_width(image, 112) > 300
                    && row_width(image, 176) < 150
                    && row_width(image, 240) > 300
            );
            let (inside, outside) = match params["align"].as_str() {
                Some("left") => (90, 300),
                Some("right") => (510, 300),
                _ => (300, 180),
            };
            assert!(
                (80..260).all(|y| alpha(image, inside, y) > 250),
                "background gap at {inside}: {params}"
            );
            assert_eq!(alpha(image, outside, 176), 0);
        }
        "instrument_props_render" if params["variant"] == "open_masked" => {
            assert!(alpha(image, 180, 232) > 240);
            for y in 220..245 {
                assert!((300..550).all(|x| alpha(image, x, y) == 0))
            }
        }
        _ => {}
    }
}

#[test]
fn text_background_handles_width_steps_and_inward_curves() {
    let image = |kind: &str, radius: i32| {
        let case = json!({"width":600,"height":400,"props":{"kind":kind,"radius":radius,"align":"center","selector_mode":"half"}});
        Composition::new("text_background", &case, Backend::Software)
            .unwrap()
            .frame(0.)
            .unwrap()
    };
    let joined = image("joined", 16);
    let square = image("square", 16);
    let pixels = |image: &Raster| image.pixels().iter().filter(|p| *p >> 24 != 0).count();
    assert!(pixels(&square) > pixels(&joined) + 100);
    assert!(
        (135..170)
            .any(|y| (210..245).any(|x| alpha(&joined, x, y) > 100 && alpha(&square, x, y) == 0))
    );
    let small = image("small_step", 0);
    let softened = |frame: Raster| {
        (110..146)
            .filter(|&y| {
                (120..480).any(|x| alpha(&frame, x, y) > alpha(&small, x, y).saturating_add(32))
            })
            .count()
    };
    let a = softened(image("small_step", 16));
    assert!(a >= 4 && softened(image("small_step", 24)) > a);
    assert!(softened(image("small_default", 16)) >= 3);
}

pub(super) fn outlines(backend: Backend) {
    let render = |variant: &str, frame: f64| {
        let case = json!({"width":704,"height":464,"props":{"component":"dashed_outline","variant":variant}});
        Composition::new("instrument_props_render", &case, backend)
            .unwrap()
            .frame(frame)
            .unwrap()
    };
    let first = render("open_line", 0.);
    let moved = render("open_line", 20.);
    let dark = |x, y| pixel(&first, x, y)[..3].iter().all(|&c| c < 80);
    let centers = (155..510).filter(|&x| dark(x, 232)).count();
    assert!(centers > 100 && centers < 300 && !(155..510).any(|x| dark(x, 226)));
    for x in 155..510 {
        assert_eq!(pixel(&first, x, 232), pixel(&moved, x + 10, 232))
    }
    for y in 220..245 {
        assert!((541..570).all(|x| alpha(&first, x, y) == 0 && alpha(&moved, x, y) == 0))
    }
    let faint = render("open_faint", 0.);
    let later = render("open_faint", 30.);
    for y in 220..245 {
        assert!((145..520).all(|x| alpha(&faint, x, y).abs_diff(alpha(&later, x, y)) <= 1));
    }
    assert!(different(&render("open_curve", 0.), &render("open_curve", 30.)) > 500);
    for variant in ["open_text", "open_scaled", "open_color_alpha"] {
        let expected = if variant == "open_color_alpha" {
            render("open_faint", 20.)
        } else {
            moved.clone()
        };
        let actual = render(variant, 20.);
        for y in 220..245 {
            for x in 120..545 {
                let i = ((y * 704 + x) * 4) as usize;
                for b in i..i + 4 {
                    assert!(
                        expected.bytes()[b].abs_diff(actual.bytes()[b]) <= 2,
                        "{variant}: {x},{y}"
                    )
                }
            }
        }
    }
}

#[test]
fn isolated_strokes_use_a_single_moving_centreline() {
    outlines(Backend::Software)
}

#[test]
fn qr_logo_clearance_preserves_cubic_fillets() {
    use crate::geometry::{CURVE, Path as Geometry, Point, Rect};
    let mut comp = Composition::new(
        "catalog_qr_logo_corners",
        &json!({"props":{"case":"geometry"}}),
        Backend::Software,
    )
    .unwrap();
    let mut layers = comp.layers(0.).unwrap();
    let mut found = false;
    while let Some(layer) = layers.pop() {
        layers.extend(layer.children.iter().cloned());
        if layer.colors.fill.string() != "#070707" {
            continue;
        }
        let path = Geometry::decode(&layer.shape.data).unwrap();
        assert!(path.elements().iter().any(|e| e.kind == CURVE));
        let covered = |distance: f64| {
            let x = 16. * 280. / 37. + distance;
            let mut rect = Geometry::default();
            rect.rectangle(
                Rect {
                    x,
                    y: x,
                    width: 0.02,
                    height: 0.02,
                },
                Point::default(),
            );
            !path.combine(&rect, "intersect").is_empty()
        };
        assert!(covered(0.4) && !covered(2.8));
        found = true;
    }
    assert!(found);
}

#[test]
fn video_source_clocks_hold_boundary_frames_during_overlaps() {
    let dir = tempfile::tempdir().unwrap();
    let file = dir.path().join("transitions_video.lua");
    std::fs::copy(fixture("transitions_video"), &file).unwrap();
    make_video(&dir.path().join("motion.mp4"));
    let mut session = Session::load(&file, json!({}), 96, 54, 20.).unwrap();
    let mut scene = Scene::default();
    scene.update(&mut session, 0.).unwrap();
    for (at, times) in [
        (16., [0.8, 0.]),
        (19., [0.95, 0.]),
        (20., [0.95, 0.]),
        (23., [0.95, 0.15]),
        (19., [0.95, 0.]),
    ] {
        scene.update(&mut session, at).unwrap();
        let mut stack = scene.prepare().unwrap().0;
        let mut video = vec![];
        while let Some(layer) = stack.pop() {
            stack.extend(layer.children.iter().cloned());
            if layer.kind.as_ref() == "Video" {
                video.push(layer.source_time)
            }
        }
        assert_eq!(video.len(), 2);
        video.sort_by(f64::total_cmp);
        for (actual, expected) in video.iter().rev().zip(times) {
            assert!((actual - expected).abs() < 1e-6)
        }
    }
}

#[test]
fn web_font_tables_reach_the_shaper() -> Result {
    use crate::paint::text::{self, Font};
    let font = Font {
        family: "Layercake Test".into(),
        size: 100.,
        ..Default::default()
    };
    for format in ["woff", "woff2"] {
        // The fixture defines one glyph with an 800-unit advance on a
        // 1000-unit em. A fallback face must not pass this test.
        let file = root().join(format!("fonts/single-glyph.{format}"));
        text::set_fonts(&[file])?;
        let width = text::width("XX", &font)?;
        assert!((width - 160.).abs() < 0.01, "{format}: {width}");
        let dir = tempfile::tempdir().unwrap();
        let bad = dir.path().join("broken");
        std::fs::write(&bad, if format == "woff" { b"wOFF" } else { b"wOF2" }).unwrap();
        assert!(text::set_fonts(&[bad]).is_err());
        assert_eq!(text::width("XX", &font)?, width);
        let editable = dir.path().join("editable.font");
        std::fs::copy(
            root().join(format!("fonts/single-glyph.{format}")),
            &editable,
        )
        .unwrap();
        text::set_fonts(std::slice::from_ref(&editable))?;
        std::fs::write(&editable, b"wOF2").unwrap();
        assert!(text::set_fonts(std::slice::from_ref(&editable)).is_err());
        assert_eq!(text::width("XX", &font)?, width);
        std::fs::copy(root().join("fonts/layercake-color-test.ttf"), &editable).unwrap();
        text::set_fonts(&[editable])?;
        let family = Font {
            family: "Layercake Color Test".into(),
            ..font.clone()
        };
        assert!((text::width("XX", &family)? - 200.).abs() < 0.01);
        text::set_fonts(&[])?;
    }
    Ok(())
}

#[test]
fn jpeg_xl_loads_and_seeks_by_frame_duration() -> Result {
    use crate::media::assets;
    let red = root().join("images/red.jxl");
    assert_eq!(assets::image_info(&red)?, json!({"width":32,"height":16}));
    assert_eq!(
        assets::load_image(&red, None)?.get_pixel(16, 8).0,
        [224, 32, 32, 255]
    );
    let file = root().join("animated/timing.jxl");
    let image = assets::Animated::open(&file, "image")?;
    assert_eq!((image.width, image.height), (8, 5));
    assert!((image.duration - 0.5).abs() < 1.0e-6, "{}", image.duration);
    assert!((image.fps - 6.).abs() < 1.0e-6, "{}", image.fps);
    let colors = [[224, 32, 32, 255], [16, 208, 144, 255], [48, 16, 255, 255]];
    for (time, which) in [
        (0., 0),
        (0.35, 2),
        (0.1, 1),
        (0.099, 0),
        (0.349, 1),
        (0.51, 2),
        (-0.1, 0),
    ] {
        let frame = image.render(time, 8, 5)?;
        assert!(
            frame.pixels().all(|pixel| pixel.0 == colors[which]),
            "at {time}: {:?}",
            frame.get_pixel(1, 1)
        );
    }
    let dir = tempfile::tempdir().unwrap();
    let broken = dir.path().join("incomplete.jxl");
    let data = std::fs::read(&file).unwrap();
    std::fs::write(&broken, &data[..data.len() - 6]).unwrap();
    assert!(assets::Animated::open(&broken, "image").is_err());
    Ok(())
}

#[test]
fn avif_still_preserves_auxiliary_alpha() -> Result {
    use crate::media::assets;
    let file = root().join("images/green-alpha.avif");
    assert_eq!(assets::image_info(&file)?, json!({"width":64,"height":32}));
    let decoded = assets::load_image(&file, None)?;
    assert_eq!(decoded.dimensions(), (64, 32));
    for p in decoded.pixels() {
        for (a, b) in p.0.into_iter().zip([17u8, 153, 68, 102]) {
            assert!(a.abs_diff(b) <= 3, "{p:?}");
        }
    }
    Ok(())
}

#[test]
fn probed_image_dimensions_follow_the_display_orientation() -> Result {
    use crate::media::assets;
    use image::{ImageEncoder, codecs::jpeg::JpegEncoder};
    let dir = tempfile::tempdir().unwrap();
    let file = dir.path().join("orientation.jpg");
    for orientation in 1..=8 {
        let mut jpg = Vec::new();
        let mut encoder = JpegEncoder::new(&mut jpg);
        // Little-endian TIFF IFD with a single SHORT tag 0x0112.
        let mut exif = b"II\x2a\0\x08\0\0\0\x01\0\x12\x01\x03\0\x01\0\0\0".to_vec();
        exif.extend([orientation, 0, 0, 0, 0, 0, 0, 0]);
        encoder.set_exif_metadata(exif).unwrap();
        encoder
            .write_image(&[120; 12 * 6 * 3], 12, 6, image::ExtendedColorType::Rgb8)
            .unwrap();
        std::fs::write(&file, jpg).unwrap();
        let (w, h) = if orientation >= 5 { (6, 12) } else { (12, 6) };
        assert_eq!(assets::image_info(&file)?, json!({"width":w,"height":h}));
        assert_eq!(assets::load_image(&file, None)?.dimensions(), (w, h));
    }
    let data = dir.path().join("cached");
    std::fs::copy(root().join("images/green-alpha.avif"), &data).unwrap();
    assert_eq!(assets::load_image(&data, None)?.dimensions(), (64, 32));
    Ok(())
}

pub(super) fn color_font(backend: Backend) -> Result {
    use crate::paint::text::{self, Font};
    let mut scene = Scene::default();
    let family = "Layercake Color Test";
    let emoji = "👩‍💻";
    // This local test font contains only geometric rectangles. X has two
    // solid palette layers. Y has an 8x8 PNG strike. The three codepoints
    // of the joined sequence form one two-color glyph via the ccmp table.
    scene.message(&json!({
        "protocolVersion":1,"reset":true,
        "fontAssets":[root().join("fonts/layercake-color-test.ttf")],
        "composition":{"width":180,"height":64},
        "commands":[
            {"op":"create","id":1,"nodeType":"Text"},
            {"op":"setProperty","id":1,"key":"fontFamily","value":family},
            {"op":"setProperty","id":1,"key":"fontSize","value":50},
            {"op":"setProperty","id":1,"key":"lineHeight","value":50},
            {"op":"setProperty","id":1,"key":"width","value":180},
            {"op":"setProperty","id":1,"key":"height","value":64},
            {"op":"setProperty","id":1,"key":"text","value":format!("XY{emoji}")},
            {"op":"insert","parent":0,"child":1}
        ]
    }))?;
    let font = Font {
        family: family.into(),
        size: 50.,
        ..Default::default()
    };
    let shaped = text::shape(emoji, &font, true)?;
    assert_eq!(shaped.glyphs.len(), 1);
    assert_eq!(shaped.width, 50.);
    let mut renderer = Renderer::new(backend);
    renderer.transparent = true;
    let layers = scene.prepare()?.0;
    let frame = renderer.render(&scene, &layers, 180, 64, 100., 60.)?;
    text::set_fonts(&[])?;
    for (x, y, color) in [
        (12, 12, [255, 0, 0, 255]),
        (38, 12, [0, 0, 255, 255]),
        (72, 10, [0, 255, 0, 255]),
        (72, 31, [255, 0, 0, 128]),
        (112, 12, [255, 0, 0, 255]),
        (138, 12, [0, 0, 255, 255]),
        (160, 12, [0; 4]),
    ] {
        assert_eq!(pixel(&frame, x, y), color, "{backend:?} ({x},{y})");
    }
    Ok(())
}

#[test]
fn layered_and_bitmap_glyphs_follow_shaped_clusters() -> Result {
    color_font(Backend::Software)
}

pub(super) fn scaled_effects(backend: Backend) -> Result {
    let mut c = Composition::new(
        "extended_effects",
        &json!({"width":64,"height":64,"fps":30}),
        backend,
    )?;
    c.renderer.transparent = false;
    let layers = c.layers(17.)?;
    let full = c.renderer.render(&c.scene, &layers, 64, 64, 100., 30.)?;
    let half = c.renderer.render(&c.scene, &layers, 32, 32, 50., 30.)?;
    // The authored distances, overlay locations and random cell coordinates
    // are independent of the reduced Preview resolution.
    let mut total = 0;
    for y in 0..32 {
        for x in 0..32 {
            let value = pixel(&half, x, y);
            for (channel, c) in value.iter().enumerate() {
                let sum: u32 = [(0, 0), (0, 1), (1, 0), (1, 1)]
                    .iter()
                    .map(|&(i, j)| u32::from(pixel(&full, x * 2 + i, y * 2 + j)[channel]))
                    .sum();
                total += sum.abs_diff(u32::from(*c) * 4);
            }
        }
    }
    let mean = total as f64 / (32. * 32. * 4. * 4.);
    assert!(mean < 1., "{backend:?} mean channel difference {mean}");
    Ok(())
}

#[test]
fn software_effects_keep_design_coordinates_at_half_resolution() -> Result {
    scaled_effects(Backend::Software)
}

#[test]
fn cached_highlight_fades_follow_inherited_opacity() -> Result {
    let case = json!({"width":600,"height":400,"fps":60,
                      "props":{"kind":"highlight_timeline","highlight_mode":"fade_overlap"}});
    let mut comp = Composition::new("text_background", &case, Backend::Software)?;
    let mut layers = comp.layers(34.)?;
    assert!(!layers.is_empty());
    let draw = |renderer: &mut Renderer, layers: &Layers| {
        renderer.render(&comp.scene, layers, 600, 400, 100., 60.)
    };
    let mut cached = Renderer::new(Backend::Software);
    cached.transparent = true;
    let original = draw(&mut cached, &layers)?;
    for layer in &mut layers {
        std::sync::Arc::make_mut(layer).opacity *= 0.4;
    }
    let faded = draw(&mut cached, &layers)?;
    let mut fresh = Renderer::new(Backend::Software);
    fresh.transparent = true;
    let reference = draw(&mut fresh, &layers)?;
    assert!(different(&original, &reference) > 100);
    assert_eq!(different(&faded, &reference), 0);
    Ok(())
}
