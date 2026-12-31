//! Exercise the public Lua filter API on pixels, including transparency,
//! sibling isolation, native sources and individual parameter changes.
use super::*;
use std::collections::BTreeMap;

fn pattern(path: &Path, marker: bool) {
    let margin = if marker { 32 } else { 0 };
    let image = image::RgbaImage::from_fn(160, 144, |x, y| {
        let hole = (x as i32 - 80).pow(2) + (y as i32 - 72).pow(2) < 180;
        let outside = !(12..148).contains(&x)
            || !(10..132).contains(&y)
            || !(margin..160 - margin).contains(&x)
            || !(margin..144 - margin).contains(&y);
        let alpha = if outside || hole {
            0
        } else if x < 65 {
            128
        } else {
            255
        };
        image::Rgba([
            (45 + (x * 17 + y * 3) % 200) as u8,
            (35 + (x * 5 + y * 11) % 200) as u8,
            (30 + (x * 3 + y * 7) % 210) as u8,
            alpha,
        ])
    });
    image.save(path).unwrap();
}

fn close(a: &Raster, b: &Raster) -> bool {
    (a.w, a.h) == (b.w, b.h)
        && a.bytes()
            .iter()
            .zip(b.bytes())
            .all(|(&a, &b)| a.abs_diff(b) <= 2)
}

fn verify(renderer: &mut Renderer, name: &str, controls: &Json, source: &Path) -> Result {
    let path = fixture("animated_source_filter_render");
    let mut render = |frame: f64, mut props: Json| -> Result<Raster> {
        props["source"] = json!(source);
        props["shader"] = json!(name);
        let mut session = Session::load(&path, props, 256, 224, 60.)?;
        let mut scene = Scene::default();
        scene.update(&mut session, frame)?;
        let layers = scene.prepare()?.0;
        renderer.render(&scene, &layers, 256, 224, 100., 60.)
    };
    let mut failed = Vec::new();
    let mut check = |ok: bool, message: &str| {
        if !ok {
            failed.push(message.to_owned())
        }
    };
    let original = render(0., json!({"bypass":true}))?;
    let first = render(0., json!({}))?;
    let later = render(60., json!({}))?;
    check(!close(&first, &original), "no effect");
    check(!close(&first, &later), "no animation");
    check(
        close(&original, &render(0., json!({"amount":0}))?),
        "zero amount",
    );
    check(close(&first, &render(0., json!({}))?), "repeat");
    check(
        close(&first, &render(0., json!({"direct":true}))?),
        "direct vs grouped draw",
    );
    check(
        close(&later, &render(0., json!({"time_offset":1}))?),
        "time offset",
    );
    check(
        close(
            &render(0., json!({"speed":0}))?,
            &render(60., json!({"speed":0}))?,
        ),
        "freeze",
    );
    check(
        close(
            &render(60., json!({"speed":-0.2}))?,
            &render(0., json!({"time_offset":-1}))?,
        ),
        "reverse clock",
    );
    check(
        close(
            &render(0., json!({"stack":true}))?,
            &render(0., json!({"stack":true,"reference":true}))?,
        ),
        "effect order",
    );
    let half = render(0., json!({"opacity":0.5}))?;
    let empty = render(0., json!({"empty":true}))?;
    let end = 190 * 256;
    check(
        empty.pixels()[..end].iter().all(|x| x >> 24 == 0),
        "empty input",
    );
    check(
        first.pixels()[..end]
            .iter()
            .zip(&half.pixels()[..end])
            .all(|(&a, &b)| (a >> 24).abs_diff(2 * (b >> 24)) <= 2),
        "opacity",
    );
    check(
        first.pixels()[end..] == original.pixels()[end..],
        "changed sibling",
    );
    for kind in ["shape", "text"] {
        let mut props = json!({"kind":kind});
        if name == "marker_outline" {
            props["source_inset"] = 28.into()
        }
        if name == "respawn_dither" {
            props["control"] = "progress".into();
            props["value"] = 0.22.into()
        }
        let drawn = render(0., props.clone())?;
        props["bypass"] = true.into();
        check(!close(&drawn, &render(0., props)?), kind);
    }
    for (width, height) in [(96, 176), (1, 1)] {
        let a = render(0., json!({"width":width,"height":height,"amount":0}))?;
        let b = render(0., json!({"width":width,"height":height,"bypass":true}))?;
        check(close(&a, &b), "non-landscape bypass");
    }
    for (field, value) in controls.as_object().unwrap() {
        // Choose a time at which the control is visible. The first numeric
        // display holds the unmodified source digit until the first update.
        let updated = name == "seven_segment" && matches!(field.as_str(), "change" | "seed");
        let frame = if updated { 60. } else { 0. };
        let phase = match name {
            "neon_tube" => Some(1.5),
            "growing_vines" if value.is_number() => Some(3.),
            _ => None,
        };
        let base = if let Some(p) = phase {
            render(0., json!({"phase":p}))?
        } else if updated {
            later.clone()
        } else {
            first.clone()
        };
        let mut change = if value.is_number() {
            json!({"control":field,"value":value})
        } else {
            json!({"color_param":field,"color_value":value})
        };
        if let Some(p) = phase {
            change["phase"] = p.into()
        }
        let changed = render(frame, change.clone())?;
        check(!close(&base, &changed), field);
        if value.is_string() {
            change["vector_color"] = true.into();
            check(
                close(&changed, &render(frame, change)?),
                &format!("{field} vector color"),
            );
        }
    }
    if failed.is_empty() {
        Ok(())
    } else {
        Err(failed.join(", "))
    }
}

fn catalog(backend: Backend) {
    let cases: BTreeMap<String, Json> =
        serde_json::from_str(include_str!("../fixtures/filter-controls.json")).unwrap();
    assert_eq!(cases.len(), 138);
    let dir = tempfile::tempdir().unwrap();
    let normal = dir.path().join("source.png");
    let wide = dir.path().join("padded.png");
    pattern(&normal, false);
    pattern(&wide, true);
    let mut renderer = Renderer::new(backend);
    renderer.transparent = true;
    let mut errors = Vec::new();
    for (name, controls) in cases {
        let path = if name == "marker_outline" {
            &wide
        } else {
            &normal
        };
        if let Err(e) = verify(&mut renderer, &name, &controls, path) {
            errors.push(format!("{name}: {e}"));
        }
    }
    assert!(errors.is_empty(), "{backend:?}\n{}", errors.join("\n"));
}

#[test]
#[ignore = "requires Vulkan"]
fn vulkan_source_filters() {
    catalog(Backend::Vulkan)
}
#[test]
#[ignore = "requires desktop OpenGL"]
fn opengl_source_filters() {
    catalog(Backend::OpenGL)
}
