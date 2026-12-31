//! The protocol is consumed independently by Preview and the render worker.
//! Check actual payloads, retention and resources while the session is alive.
use super::*;
use std::fs;

fn at(lua: &mut Session, n: i32) -> Json {
    let frame = lua.frame(n as f64).unwrap();
    let kind = if frame.reset { "ready" } else { "frame" };
    lua.message(frame, kind)
}
fn values<'a>(message: &'a Json, key: &str) -> Vec<&'a Json> {
    message["commands"]
        .as_array()
        .unwrap()
        .iter()
        .filter(|item| item["key"] == key)
        .map(|item| &item["value"])
        .collect()
}
fn prop<'a>(message: &'a Json, key: &str) -> &'a Json {
    values(message, key).first().copied().unwrap_or(&Json::Null)
}
fn load(name: &str, props: Json, fps: f64) -> Session {
    Session::load(&fixture(name), props, 1920, 1080, fps).unwrap()
}
fn near(value: &Json, n: f64) {
    assert!((value.as_f64().unwrap() - n).abs() < 1e-4, "{value} != {n}")
}

#[test]
fn math_geometry_and_reactive_terms_survive_seeking() {
    for name in [
        "latex",
        "latex_highlights",
        "latex_capacity",
        "latex_highlights_render",
        "latex_render",
        "latex_rules_render",
    ] {
        let mut lua = load(name, json!({}), 60.);
        for frame in [0, 60, 90, 0, 60] {
            at(&mut lua, frame);
        }
        assert!(
            at(&mut lua, 60)["commands"].as_array().unwrap().is_empty(),
            "{name}"
        );
    }
}

#[test]
fn math_rules_and_backgrounds_leave_glyphs_visible() {
    let case = json!({"width":640,"height":240,"fps":60});
    let mut comp = Composition::new("latex_rules_render", &case, Backend::Software).unwrap();
    let frame = comp.frame(0.).unwrap();
    let white = |x, y| pixel(&frame, x, y)[..3].iter().all(|c| *c > 180);
    // Allow for the different ascent and border weights of TeX fonts.
    assert!((45..53).any(|y| (66..151).filter(|&x| white(x, y)).count() >= 80));
    assert!((20..25).any(|x| (165..205).all(|y| white(x, y))));
    let (mut red, mut text) = (0, 0);
    for y in 74..139 {
        for x in 270..420 {
            let [r, g, b, _] = pixel(&frame, x, y);
            red += usize::from(r > 180 && g < 60 && b < 60);
            text += usize::from(white(x, y));
        }
    }
    assert!(red > 2000 && text > 200);
}

#[test]
fn generated_shaders_have_a_live_source_and_keep_their_channels() {
    for name in ["shadertoy", "shadertoy_files", "shadertoy_uniforms"] {
        let mut lua = load(name, json!({}), 30.);
        let ready = at(&mut lua, 0);
        let path = Path::new(prop(&ready, "source").as_str().unwrap());
        assert!(path.ends_with("fragment.frag"));
        let text = fs::read_to_string(path).unwrap();
        assert!(text.contains("mainImage"));
        assert_eq!(fs::read_dir(path.parent().unwrap()).unwrap().count(), 1);
        assert_eq!(prop(&ready, "shadertoy"), true);
        if name == "shadertoy" {
            let channels = prop(&ready, "shadertoy-channels").as_array().unwrap();
            assert_eq!(channels.len(), 4);
            for (i, channel) in channels.iter().enumerate() {
                assert!(Path::new(channel.as_str().unwrap()).ends_with("channel.ppm"));
                assert!(text.contains(&format!("iChannel{i}")));
            }
        }
        let duplicate = at(&mut lua, 0);
        let later = at(&mut lua, 30);
        let rewind = at(&mut lua, 0);
        for frame in [&duplicate, &later, &rewind] {
            assert!(values(frame, "source").is_empty())
        }
        if name == "shadertoy_uniforms" {
            near(&prop(&ready, "uniforms")["gain"], 0.25);
            near(&prop(&later, "uniforms")["gain"], 0.75);
            near(&prop(&rewind, "uniforms")["gain"], 0.25);
            assert_eq!(
                prop(&later, "uniforms")["tint"].as_array().unwrap().len(),
                3
            );
            assert_eq!(prop(&later, "uniforms")["enabled"], true);
        }
        assert_eq!(fs::read_to_string(path).unwrap(), text);
        drop(lua);
        assert!(
            !path.exists(),
            "shader cache should be owned by the session"
        );
    }
}

#[test]
fn invalid_declared_shader_is_rejected_before_the_first_frame() {
    let dir = tempfile::tempdir().unwrap();
    let script = dir.path().join("test.lua");
    fs::write(dir.path().join("bad.frag"), "#version 450\nvoid main( {").unwrap();
    fs::write(
        &script,
        "return {shaders={'bad.frag'},render=function() return {type='Scene'} end}",
    )
    .unwrap();
    let error = Session::load(&script, json!({}), 96, 54, 30.)
        .err()
        .expect("invalid shader was accepted");
    assert!(error.contains("Lua shader compilation failed"), "{error}");
}

#[test]
fn uniform_updates_merge_and_reset_defaults() {
    let mut lua = load("builtin_shaders", json!({}), 30.);
    let first = at(&mut lua, 0);
    let middle = at(&mut lua, 30);
    let end = at(&mut lua, 60);
    let sources = values(&first, "source");
    assert_eq!(sources.len(), 2);
    assert_eq!(sources[0], "layercake://shaders/ink_weather.frag");
    assert_eq!(sources[1], "layercake://shaders/aurora.frag");
    for (msg, a, b, c) in [
        (&first, "spread", 1.4, 1.4),
        (&middle, "detail", 1.7, 1.4),
        (&end, "detail", 1., 0.4),
    ] {
        let uniforms = values(msg, "uniforms");
        assert_eq!(uniforms.len(), 2);
        near(&uniforms[0][a], b);
        near(&uniforms[0]["glow"], c);
    }
    near(&values(&middle, "uniforms")[1]["speed"], 0.6);
    near(&values(&end, "uniforms")[1]["speed"], 0.9);
    near(&values(&end, "uniforms")[1]["wave_amplitude"], 0.12);
    let mut clock = load("clock_tower", json!({}), 60.);
    for (i, t) in [86399, 1, 33330, 1, 56700, -1].into_iter().enumerate() {
        let msg = at(&mut clock, i as i32);
        assert_eq!(prop(&msg, "uniforms")["time"], t);
        assert_eq!(prop(&msg, "uniforms")["seed"], 31);
        assert_eq!(values(&msg, "source").is_empty(), i != 0);
    }
}

#[test]
fn interrupted_and_subframe_selectors_sample_local_time() {
    for (options, at_frame, weights) in [
        (json!({}), 36, vec![0.5, 0.5]),
        (json!({"scoped":true}), 54, vec![0.5, 0.5]),
        (json!({"rapid":true}), 36, vec![0.5, 0.472, 0.028]),
    ] {
        let mut lua = load("text_selector_timeline", options, 60.);
        at(&mut lua, 0);
        let frame = at(&mut lua, at_frame);
        let samples = prop(&frame, "selector-background-samples");
        assert_eq!(samples.as_array().unwrap().len(), weights.len());
        for (i, w) in weights.into_iter().enumerate() {
            near(&samples[i]["weight"], w)
        }
        at(&mut lua, 70);
        assert_eq!(
            prop(&at(&mut lua, at_frame), "selector-background-samples"),
            samples
        );
    }
    for back in [false, true] {
        let mut lua = load(
            "text_selector_timeline",
            json!({"subframe":true,"return_to_start":back}),
            60.,
        );
        at(&mut lua, 0);
        let frame = at(&mut lua, 36);
        let samples = prop(&frame, "selector-background-samples")
            .as_array()
            .unwrap();
        let selected = samples.iter().find(|s| s["selector"] == 2).unwrap();
        near(&selected["weight"], 0.059818);
    }
}

#[test]
fn marker_times_and_reverse_seeks_use_the_composition_clock() {
    let mut lua = load("tracks", json!({}), 20.);
    let initial = at(&mut lua, 0);
    let markers = initial["markers"].as_array().unwrap();
    assert_eq!(markers.len(), 2);
    assert_eq!(markers[0]["frame"], 10);
    assert_eq!(markers[1]["frame"], 45);
    assert_eq!(prop(&initial, "x"), 0);
    at(&mut lua, 10);
    for (n, x) in [(15, 50), (20, 100), (15, 50)] {
        assert_eq!(prop(&at(&mut lua, n), "x"), x);
    }
    assert_eq!(at(&mut lua, 15)["commands"], json!([]));
}

#[test]
fn hidden_subtrees_are_pruned_then_restored_without_stale_paint() {
    let mut lua = load("hidden", json!({}), 60.);
    at(&mut lua, 0);
    let hidden = at(&mut lua, 15);
    assert_eq!(hidden["reset"], true);
    assert_eq!(
        hidden["commands"]
            .as_array()
            .unwrap()
            .iter()
            .filter(|op| op["op"] == "create")
            .count(),
        1
    );
    assert_eq!(at(&mut lua, 16)["commands"], json!([]));
    let visible = at(&mut lua, 3);
    assert_eq!(visible["reset"], true);
    assert_eq!(prop(&visible, "text"), "retained");
    assert_eq!(prop(&visible, "x"), 3);
    let delta = at(&mut lua, 4);
    assert_eq!(delta["reset"], false);
    assert_eq!(delta["commands"].as_array().unwrap().len(), 1);
    assert_eq!(prop(&delta, "x"), 4);
}
