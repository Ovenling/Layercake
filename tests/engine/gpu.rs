//! Device-backed checks, enabled by the GPU CTest option or --ignored.
use super::*;
use sha2::{Digest, Sha256};
use std::collections::HashSet;

fn transitions(backend: Backend) {
    let options = json!({"width":160,"height":96,"fps":20});
    let mut comp = Composition::new("scene_transitions", &options, backend).unwrap();
    let mut reference = Composition::new("scene_transitions", &options, Backend::Software).unwrap();
    let mut midpoints = HashSet::new();
    for i in 1..=11 {
        let frame = (i * 20) as f64;
        let before = comp.frame(frame - 8.).unwrap();
        let middle = comp.frame(frame).unwrap();
        let after = comp.frame(frame + 8.).unwrap();
        assert!(
            midpoints.insert(Sha256::digest(middle.bytes())),
            "duplicate transition {i}"
        );
        let colors = [[224, 32, 32, 255], [32, 224, 32, 255]];
        assert_eq!(pixel(&before, 10, 40), colors[(i + 1) % 2]);
        assert_eq!(pixel(&after, 10, 40), colors[i % 2]);
        for image in [&before, &middle, &after] {
            assert_eq!(pixel(image, 80, 24), [0, 255, 255, 255]);
        }
        assert_eq!(pixel(&middle, 35, 8), [255, 0, 255, 255]);
        assert!(
            middle.pixels().iter().all(|p| p >> 24 == 255),
            "transparent edge {i}"
        );
        if i == 1 {
            let [r, g, b, _] = pixel(&middle, 10, 40);
            assert_eq!(b, 32);
            assert!(r.abs_diff(128) <= 1 && g.abs_diff(128) <= 1);
            assert!(
                pixel(&middle, 80, 40)[..3]
                    .iter()
                    .all(|c| c.abs_diff(128) <= 1)
            );
        }
        if backend != Backend::Software {
            let expected = reference.frame(frame).unwrap();
            let delta = error(&middle, &expected);
            assert!(
                delta < 2.,
                "transition {i} disagrees with software by {delta}"
            );
        }
    }
    let mut blend = Composition::new(
        "transparent_transition",
        &json!({"width":160,"height":96,"fps":100}),
        backend,
    )
    .unwrap();
    for (n, a, b) in [(60., 128, 0), (61., 126, 2), (100., 64, 64), (140., 0, 128)] {
        let image = blend.frame(n).unwrap();
        for (x, expected) in [(20, a), (80, 128), (140, b)] {
            assert!(
                pixel(&image, x, 40)[3].abs_diff(expected) <= 1,
                "frame {n} at {x}"
            );
        }
    }
}
#[test]
fn software_scene_transitions() {
    transitions(Backend::Software)
}
#[test]
#[ignore = "requires a Vulkan device"]
fn vulkan_scene_transitions() {
    transitions(Backend::Vulkan)
}

#[test]
#[ignore = "requires a Vulkan device"]
fn clips_edges_and_wrapped_strokes() {
    let mut clips = Composition::new(
        "shape_clips",
        &json!({"width":320,"height":96,"fps":30}),
        Backend::Vulkan,
    )
    .unwrap();
    for n in [0, 1, 2, 1, 0] {
        let frame = clips.frame(n as f64).unwrap();
        for (x, y, expected) in [
            (if n == 1 { 88 } else { 48 }, 36, 255),
            (104, 36, 0),
            (198, 42, 255),
            (202, 42, 0),
            (230, 14, 0),
            (248, 32, 255),
        ] {
            assert_eq!(pixel(&frame, x, y)[3], expected, "frame {n} at {x},{y}");
        }
        assert!(
            clips.renderer.counters["cpuEffectCaptures"]
                .as_u64()
                .unwrap_or_default()
                == 0
        );
    }
    for kind in [
        "minified",
        "topology",
        "lines",
        "fills",
        "zero-fills",
        "glyphs",
        "animated-strokes",
    ] {
        let props = json!({"kind":kind,"angle":-3,"offset":0.25});
        let case = json!({"width":640,"height":260,"fps":30,"props":props});
        let mut gpu = Composition::new("path_render_quality", &case, Backend::Vulkan).unwrap();
        let mut cpu = Composition::new("path_render_quality", &case, Backend::Software).unwrap();
        let mut initial = None;
        for &n in if kind == "animated-strokes" {
            &[0, 1, 2, 3, 4, 5, 2, 0][..]
        } else {
            &[0][..]
        } {
            let actual = gpu.frame(n as f64).unwrap();
            let reference = cpu.frame(n as f64).unwrap();
            raster::check("path_render_quality", &props, &actual);
            let delta = error(&actual, &reference);
            assert!(delta < 2., "{kind} {n}: mean premultiplied error {delta}");
            if kind == "animated-strokes" {
                assert!(
                    gpu.renderer.counters["gpuVectorDraws"]
                        .as_u64()
                        .unwrap_or_default()
                        > 0
                );
            }
            if n == 0 {
                if let Some(previous) = initial.as_ref() {
                    assert_eq!(different(&actual, previous), 0)
                }
                initial = Some(actual);
            }
        }
    }
    raster::outlines(Backend::Vulkan);
}

#[test]
#[ignore = "requires a Vulkan device"]
fn rotated_cards_retain_partial_coverage() {
    for angle in [-17., 7., 23.] {
        let case = json!({"width":704,"height":464,"fps":60,"props":{"angle":angle,"zoom":1.3}});
        let render = |backend| {
            Composition::new("card_edges", &case, backend)
                .unwrap()
                .frame(0.)
                .unwrap()
        };
        let cpu = render(Backend::Software);
        let gpu = render(Backend::Vulkan);
        let diff: Vec<_> = cpu
            .pixels()
            .iter()
            .zip(gpu.pixels())
            .filter_map(|(&a, &b)| {
                let a = a >> 24;
                (a != 0 && a != 255).then(|| a.abs_diff(b >> 24))
            })
            .collect();
        let max = diff.iter().max().copied().unwrap_or_default();
        let average = diff.iter().sum::<u32>() as f64 / diff.len() as f64;
        assert!(
            diff.len() > 500 && average < 16. && max <= 50,
            "angle {angle}: mean {average}, maximum {max}"
        );
    }
}

fn backgrounds(backend: Backend) {
    let tiles = [
        ("maple_grove", "foliage"),
        ("snow_cabin", "windows"),
        ("boreal_night", "aurora"),
        ("coral_reef", "coral_height"),
        ("wildflower_hills", "flowers"),
        ("ringed_planet", "rings"),
        ("rose_window", "lead"),
        ("pendulum_wave", "swing"),
        ("dotted_wave", "height"),
        ("truchet_paths", "gap"),
        ("wheat_field", "ears"),
        ("volcanic_island", "lava"),
        ("night_train", "windows"),
        ("clock_tower", "face_light"),
        ("jellyfish_bloom", "tendrils"),
        ("spiral_galaxy", "arms"),
        ("solar_flares", "prominences"),
    ];
    let mut renderer = Renderer::new(backend);
    renderer.transparent = true;
    let mut render = |n, mut props: Json| {
        props["tiles"] = tiles
            .iter()
            .map(|(name, control)| json!({"name":name,"control":control}))
            .collect();
        let mut session =
            Session::load(&fixture("collection_backgrounds"), props, 1000, 464, 60.).unwrap();
        let mut scene = Scene::default();
        scene.update(&mut session, n).unwrap();
        let list = scene.prepare().unwrap().0;
        renderer
            .render(&scene, &list, 1000, 464, 100., 60.)
            .unwrap()
    };
    let first = render(0., json!({}));
    let later = render(90., json!({}));
    assert_eq!(different(&first, &render(0., json!({}))), 0);
    assert_eq!(different(&first, &render(90., json!({"speed":0}))), 0);
    let reverse = render(90., json!({"speed":-0.25}));
    assert_eq!(
        different(
            &reverse,
            &render(0., json!({"speed":0,"time_offset":-0.375}))
        ),
        0
    );
    let changed = render(0., json!({"zero_controls":true}));
    let reseeded = render(0., json!({"seed":42}));
    let half = render(0., json!({"opacity":0.5}));
    let hidden = render(0., json!({"opacity":0}));
    assert!(hidden.pixels().iter().all(|&p| p == 0));
    for (i, (name, _)) in tiles.into_iter().enumerate() {
        let left = (i % 5) * 200;
        let top = (i / 5) * 116;
        let mut changes = [false; 4];
        for y in 0..116 {
            for x in 0..200 {
                let p = (top + y) * 1000 + left + x;
                let inside = (4..196).contains(&x) && (4..112).contains(&y);
                assert_eq!(
                    first.pixels()[p] >> 24,
                    if inside { 255 } else { 0 },
                    "{name} at {x},{y}"
                );
                assert!((half.pixels()[p] >> 24).abs_diff(if inside { 128 } else { 0 }) <= 1);
                for (j, frame) in [&later, &changed, &reseeded, &reverse].iter().enumerate() {
                    changes[j] |= first.pixels()[p] != frame.pixels()[p];
                }
            }
        }
        assert!(changes.iter().all(|&b| b), "{name}: {changes:?}")
    }
}
#[test]
#[ignore = "requires a Vulkan device"]
fn vulkan_tiled_backgrounds() {
    backgrounds(Backend::Vulkan)
}
#[test]
#[ignore = "requires an OpenGL device"]
fn opengl_tiled_backgrounds() {
    backgrounds(Backend::OpenGL)
}

#[test]
#[ignore = "requires an OpenGL device"]
fn opengl_composites_vector_layers_and_filters() {
    transitions(Backend::OpenGL);
    let options = json!({"width":640,"height":260,"fps":30,"props":{"kind":"animated-strokes"}});
    let mut gl = Composition::new("path_render_quality", &options, Backend::OpenGL).unwrap();
    let mut cpu = Composition::new("path_render_quality", &options, Backend::Software).unwrap();
    for n in [0., 1., 2., 3., 4., 5., 0.] {
        assert!(error(&gl.frame(n).unwrap(), &cpu.frame(n).unwrap()) < 2.);
        assert!(
            gl.renderer.counters["gpuVectorDraws"]
                .as_u64()
                .unwrap_or_default()
                > 0
        )
    }
}

#[test]
#[ignore = "requires a Vulkan device"]
fn oversized_paths_render_in_the_viewport() -> Result {
    let case = json!({"width":800,"height":600,"fps":60});
    let mut c = Composition::new("hand_drawn_native", &case, Backend::Vulkan)?;
    let image = c.frame(17.)?;
    let count = c.renderer.counters["clippedGeometryDraws"]
        .as_u64()
        .unwrap_or_default();
    assert!(count > 0);
    let expected = Composition::new("hand_drawn_native", &case, Backend::Software)?.frame(17.)?;
    let error = image
        .bytes()
        .iter()
        .zip(expected.bytes())
        .map(|(a, b)| a.abs_diff(*b) as u64)
        .sum::<u64>();
    assert!(error < 4 * expected.bytes().len() as u64, "error = {error}");
    Ok(())
}

#[test]
#[ignore = "requires a Vulkan device"]
fn color_glyphs_survive_texture_bounds_and_upload() -> Result {
    super::raster::color_font(Backend::Vulkan)
}

#[test]
#[ignore = "requires a Vulkan device"]
fn mixed_effects_keep_design_coordinates_at_half_resolution() -> Result {
    super::raster::scaled_effects(Backend::Vulkan)
}

#[test]
#[ignore = "requires Vulkan and desktop OpenGL"]
fn live_shader_edits_retire_replaced_device_programs() -> Result {
    let dir = tempfile::tempdir().unwrap();
    let shader = dir.path().join("editable.frag");
    let request = json!({
        "protocolVersion":1,"reset":true,"frame":0,
        "composition":{"width":40,"height":20,"fps":30},
        "commands":[
            {"op":"create","id":1,"nodeType":"Shader"},
            {"op":"setProperty","id":1,"key":"source","value":shader},
            {"op":"setProperty","id":1,"key":"width","value":40},
            {"op":"setProperty","id":1,"key":"height","value":20},
            {"op":"insert","parent":0,"child":1}
        ]
    });
    for backend in [Backend::Vulkan, Backend::OpenGL] {
        let mut scene = Scene::default();
        let mut renderer = Renderer::new(backend);
        let mut initial = None;
        for red in [32u8, 64, 127, 192, 210, 96, 16, 32] {
            std::fs::write(
                &shader,
                format!(
                    "#version 440
                layout(location=0) in vec2 v_uv;
                layout(location=0) out vec4 fragColor;
                void main() {{ fragColor=vec4({red}.0/255.0,v_uv,1.0); }}"
                ),
            )
            .unwrap();
            scene.message(&request)?;
            renderer.reset();
            let layers = scene.prepare()?.0;
            let frame = renderer.render(&scene, &layers, 40, 20, 100., 30.)?;
            assert!(pixel(&frame, 20, 10)[0].abs_diff(red) <= 1);
            let count = renderer.counters["gpuPrograms"].as_u64().unwrap();
            assert!(count > 0);
            assert_eq!(count, *initial.get_or_insert(count), "{backend:?}");
        }
    }
    Ok(())
}

#[test]
#[ignore = "requires Vulkan and desktop OpenGL"]
fn magnified_gradient_paths_keep_their_edges() -> Result {
    // The dashboard wheel uses a 117x transform on sub-unit paths with
    // five-stop gradients. A four-pixel source texture erases the spokes.
    let options = json!({"width":960,"height":520,"fps":60});
    let mut reference = Composition::new("dashboard", &options, Backend::Software)?;
    let expected = reference.frame(17.)?;
    for backend in [Backend::Vulkan, Backend::OpenGL] {
        let mut comp = Composition::new("dashboard", &options, backend)?;
        let actual = comp.frame(17.)?;
        let mut difference = 0u64;
        for y in 66..194 {
            for x in 416..544 {
                for (a, b) in pixel(&actual, x, y).into_iter().zip(pixel(&expected, x, y)) {
                    difference += u64::from(a.abs_diff(b));
                }
            }
        }
        let mean = difference as f64 / (128. * 128. * 4.);
        assert!(mean < 3., "{backend:?} wheel channel error {mean:.3}");

        let case = json!({"width":640,"height":260,"fps":30,"props":{"kind":"gradient-stops"}});
        let mut paths = Composition::new("path_render_quality", &case, backend)?;
        let ramps = paths.frame(0.)?;
        let mut cpu = Composition::new("path_render_quality", &case, Backend::Software)?;
        let expected = cpu.frame(0.)?;
        for left in [32, 352] {
            for x in left..left + 256 {
                let [actual, _, _, alpha] = pixel(&ramps, x, 128);
                let [reference, ..] = pixel(&expected, x, 128);
                assert_eq!(alpha, 255);
                assert!(
                    actual.abs_diff(reference) <= 2,
                    "{backend:?} x={x} {actual} vs {reference}"
                );
            }
        }
    }
    Ok(())
}
