//! Most catalog fixtures contain assertions in their setup and frame
//! callbacks. Keep the exact per-feature schedules, including repeated and
//! backward requests, and feed each delta into a live retained scene.
use super::*;
use std::collections::BTreeMap;

fn cases(bytes: &[u8]) -> BTreeMap<String, Vec<Json>> {
    serde_json::from_slice(bytes).unwrap()
}
fn seeks() -> BTreeMap<String, Vec<Json>> {
    cases(include_bytes!("../fixtures/lua-seeks.json"))
}
fn raster() -> BTreeMap<String, Vec<Json>> {
    cases(include_bytes!("../fixtures/raster-cases.json"))
}

fn exercise(name: &str, case: &Json) -> Result {
    let mut test = Composition::new(name, case, Backend::Software)?;
    for at in std::iter::once(0.).chain(frames(case)) {
        if name == "presentation_styles" {
            // This fixture leaves an intentionally invalid x="bad" after
            // checking that a rejected layout transaction is atomic.
            let frame = test.session.frame(at)?;
            if frame.reset {
                let msg = test.session.message(frame, "ready");
                assert!(
                    test.scene
                        .message(&msg)
                        .unwrap_err()
                        .contains("x requires Number")
                );
            }
            continue;
        }
        let layers = test.layers(at).map_err(|e| format!("frame {at}: {e}"))?;
        let mut stack: Vec<_> = layers.iter().collect();
        while let Some(p) = stack.pop() {
            if !p.opacity.is_finite() || !p.matrix.is_finite() || !p.z.is_finite() {
                return Err(format!("non-finite transform for {} at frame {at}", p.kind));
            }
            stack.extend(p.children.iter());
        }
        if test.scene.frame != at {
            return Err(format!("wrong presentation time for {at}"));
        }
    }
    Ok(())
}

#[test]
fn authored_component_schedules() {
    let mut failures = vec![];
    for (name, list) in seeks() {
        for case in list {
            if let Err(e) = exercise(&name, &case) {
                failures.push(format!("{name} {}: {e}", props(&case)))
            }
        }
    }
    assert!(failures.is_empty(), "{}", failures.join("\n"));
}

#[test]
fn additional_compositions_support_non_monotonic_frames() {
    let protocols = seeks();
    let visual = raster();
    let mut failures = vec![];
    let dir = root().join("lua");
    for source in std::fs::read_dir(dir).unwrap() {
        let source = source.unwrap().path();
        if source.extension().is_none_or(|e| e != "lua") {
            continue;
        }
        let name = source.file_stem().unwrap().to_str().unwrap();
        // Modules are loaded from their parent compositions. Dedicated tests
        // supply the generated video, presets and deliberate budget failure.
        if matches!(
            name,
            "component_render"
                | "fixture_types"
                | "helpers"
                | "hand_drawn_cases"
                | "hand_drawn_expected"
                | "motion_presets_cases"
                | "motion_presets_expected"
                | "particle_presets_expected"
                | "ack_failure"
                | "collection_backgrounds"
                | "transitions_video"
        ) || name.ends_with("_render_options")
            || protocols.contains_key(name)
            || visual.contains_key(name)
        {
            continue;
        }
        let case = json!({"width":960,"height":540,"fps":60,"frames":[1,17,1]});
        if let Err(e) = exercise(name, &case) {
            failures.push(format!("{name}: {e}"))
        }
    }
    failures.sort();
    assert!(failures.is_empty(), "{}", failures.join("\n"));
}

#[test]
fn invalid_selector_schedules_are_rejected() {
    for form in [
        "negative",
        "fractional_key",
        "named_key",
        "empty_times",
        "conflict",
        "bad_time",
        "unsorted",
    ] {
        let result = exercise(
            "text_selector_schedule",
            &json!({"props":{"form":form},"frames":[1,12]}),
        );
        assert!(result.is_err(), "{form} was accepted");
    }
}

#[test]
fn failed_acknowledgements_never_discard_pending_setters() {
    for partial in [false, true] {
        let mut comp = Composition::new(
            "ack_failure",
            &json!({"props":{"partial":partial}}),
            Backend::Software,
        )
        .unwrap();
        let first = comp.layers(0.).unwrap();
        assert!(!first.is_empty());
        assert!(comp.layers(1.).unwrap_err().contains("instruction budget"));
        for n in [1., 2., 0., 1., 1.] {
            let current = comp.layers(n).unwrap();
            assert_eq!(current.len(), first.len());
            assert!(current.iter().all(|p| p.matrix.translation.x == n as f32));
            assert_eq!(first[0].matrix.translation.x, 0.);
        }
    }
}

fn check_visual(name: &str, case: &Json) -> Result {
    let mut comp = Composition::new(name, case, Backend::Software)?;
    let mut previous = None;
    let mut visible = false;
    for at in frames(case) {
        let frame = comp.frame(at).map_err(|e| format!("frame {at}: {e}"))?;
        if (frame.w, frame.h) != (comp.w, comp.h) {
            return Err("wrong dimensions".into());
        }
        super::raster::check(name, &props(case), &frame);
        visible |= frame.pixels().iter().any(|p| p >> 24 != 0);
        if previous.is_none() {
            previous = Some((at, frame))
        }
    }
    let (at, first) = previous.ok_or("empty visual case")?;
    if case["transparent"] == true {
        if visible {
            return Err("expected fully transparent output".into());
        }
    } else if !visible {
        return Err("no visible pixels".into());
    }
    if name == "advanced_components_render" {
        let image = comp.frame(60.)?;
        assert!(pixel(&image, 420, 450)[0] > 220 && pixel(&image, 520, 450)[2] > 220);
    }
    if frames(case).count() > 1 {
        let repeat = comp.frame(at)?;
        let changed = different(&first, &repeat);
        if changed != 0 {
            return Err(format!(
                "{changed} pixels changed on returning to frame {at}"
            ));
        }
    }
    Ok(())
}

fn visual_range(lo: char, hi: char) {
    let mut failures = vec![];
    for (name, list) in raster() {
        if !(lo..=hi).contains(&name.chars().next().unwrap()) {
            continue;
        }
        for case in list {
            if let Err(e) = check_visual(&name, &case) {
                failures.push(format!("{name} {}: {e}", props(&case)))
            }
        }
    }
    assert!(failures.is_empty(), "{}", failures.join("\n"));
}
#[test]
fn renders_a_through_g() {
    visual_range('a', 'g')
}
#[test]
fn renders_h_through_o() {
    visual_range('h', 'o')
}
#[test]
fn renders_p_through_z() {
    visual_range('p', 'z')
}
