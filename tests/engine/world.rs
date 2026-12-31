//! Procedural and imported meshes, projection, shading and postprocessing.
use super::*;

fn scene(props: &str, body: &str) -> Result<Raster> {
    let dir = tempfile::tempdir().unwrap();
    let source = dir.path().join("test.lua");
    std::fs::copy(
        root().join("models/strip.gltf"),
        dir.path().join("strip.gltf"),
    )
    .unwrap();
    let program = format!(
        "return Layercake.composition{{setup=function(s)
        s:rectangle{{width=320,height=240,fill='#ff00ff'}}
        local w=s:scene3d{{width=320,height=240,{props}}}
        {body}
    end}}"
    );
    std::fs::write(&source, program).unwrap();
    let mut session = Session::load(&source, json!({}), 320, 240, 60.)?;
    let mut scene = Scene::default();
    scene.update(&mut session, 0.)?;
    let layers = scene.prepare()?.0;
    Renderer::new(Backend::Vulkan).render(&scene, &layers, 320, 240, 100., 60.)
}

fn meshes(backend: Backend) {
    let mut demo =
        Composition::new("scene3d", &json!({"width":960,"height":540}), backend).unwrap();
    let start = demo.frame(0.).unwrap();
    let changed = demo.frame(60.).unwrap();
    assert!(different(&start, &changed) > 1000);
    let replay = demo.frame(0.).unwrap();
    assert!(
        start
            .bytes()
            .iter()
            .zip(replay.bytes())
            .all(|(a, b)| a.abs_diff(*b) <= 1)
    );
    let [r, g, ..] = pixel(&start, 380, 270);
    assert!(f64::from(r) > f64::from(g) * 1.2);
    let [r, g, ..] = pixel(&start, 550, 290);
    assert!(f64::from(g) > f64::from(r) * 1.2);
    let mut imported = Composition::new(
        "scene3d_import",
        &json!({"width":640,"height":480}),
        backend,
    )
    .unwrap();
    let first = imported.frame(0.).unwrap();
    assert_ne!(pixel(&first, 320, 220), pixel(&first, 10, 10));
    assert!(different(&first, &imported.frame(60.).unwrap()) > 0);
    let mut tile = Composition::new(
        "scene3d_shader",
        &json!({"width":320,"height":240}),
        backend,
    )
    .unwrap();
    for (n, x) in [(0., 100), (1., 220), (0., 100)] {
        let frame = tile.frame(n).unwrap();
        let [red, green, blue, _] = pixel(&frame, x, 70);
        assert!(blue > 230 && red < 20 && green < 20);
        assert!(pixel(&frame, 320 - x, 70)[2] < 20 && pixel(&frame, x, 170)[2] < 20)
    }
}
#[test]
#[ignore = "requires a Vulkan device"]
fn vulkan_mesh_animation_and_shader_input() {
    meshes(Backend::Vulkan)
}
#[test]
#[ignore = "requires an OpenGL device"]
fn opengl_mesh_animation_and_shader_input() {
    meshes(Backend::OpenGL)
}

#[test]
#[ignore = "requires a Vulkan device"]
fn moving_shadow_has_subpixel_camera_stability() {
    let render = |shadows: bool, x: f32, offset: f32| {
        let body = format!(
            "w:camera{{projection='orthographic',position={{{offset},0,600}}}}
            w:light{{kind='directional',rotation={{0,-35,0}},shadows={shadows},ambient='#202020'}}
            w:mesh{{geometry='plane',scale=5,material={{color='white'}}}}
            w:mesh{{geometry='box',scale=.45,position={{{x},0,100}},material={{color='white'}}}}"
        );
        scene("", &body).unwrap()
    };
    let plain = render(false, 0., 0.);
    let shadow = render(true, 0., 0.);
    let nudged = render(true, 0., 0.025);
    let moved = render(true, 150., 0.);
    let (mut dark, mut cleared, mut unstable) = (0, 0, 0);
    for y in 90..150 {
        for x in 30u32..290 {
            if x.abs_diff(160) < 30 {
                continue;
            }
            let value = |frame: &Raster| {
                let [r, g, b, _] = pixel(frame, x, y).map(i32::from);
                (11 * r + 16 * g + 5 * b) / 32
            };
            let current = value(&shadow);
            unstable += i32::from((current - value(&nudged)).abs() > 12);
            if value(&plain) - current > 30 {
                dark += 1;
                cleared += i32::from(value(&moved) - current > 25);
            }
        }
    }
    assert!(
        dark > 400 && cleared > dark / 2 && unstable < 50,
        "{dark} {cleared} {unstable}"
    )
}

#[test]
#[ignore = "requires a Vulkan device"]
fn projection_pose_and_transparency() {
    let render = |body: &str| {
        scene(
            "transparent=true",
            &format!("w:mesh{{material={{color='red',unlit=true}}}} {body}"),
        )
        .unwrap()
    };
    let front =
        render("w:camera{position={0,0,600}} w:camera{position={0,0,600},rotation={0,180,0}}");
    assert_eq!(pixel(&front, 10, 10), [255, 0, 255, 255]);
    assert!(pixel(&front, 160, 120)[0] > 240 && pixel(&front, 160, 120)[2] < 10);
    for other in [
        render(
            "w:camera{position={0,0,600}} w:camera{position={0,0,600},rotation={0,180,0},active=true}",
        ),
        render("w:camera{position={0,0,600},near=1,far=100}"),
    ] {
        assert_eq!(pixel(&other, 160, 120), pixel(&other, 5, 5))
    }
    let mut poses = vec![];
    for options in [
        "false",
        "{clip='Bend',time=.5}",
        "{clip='Morph',time=1}",
        "{clip='Slide',time=.5}",
    ] {
        let next = scene(
            "antialiasing='ssaa',specular_aa=true",
            &format!("w:model{{src='strip.gltf',animation={options}}}"),
        )
        .unwrap();
        for previous in &poses {
            assert!(different(previous, &next) > 100)
        }
        poses.push(next);
    }
    for body in [
        "w:camera{near=0}",
        "w:camera{near=10,far=2}",
        "w:camera{zoom=-1}",
        "w:mesh{material={roughness=2}}",
        "w:mesh{material={color='invalid'}}",
        "w:mesh{geometry='invalid'}",
        "w:camera{active=true} w:camera{active=true}",
        "w:model{src='strip.gltf',cast_shadow=1}",
        "w:model{src='strip.gltf',receive_shadow='false'}",
    ] {
        assert!(scene("", body).is_err(), "{body}");
    }
    for props in [
        "antialiasing='unknown'",
        "antialiasing=3",
        "specular_aa=2",
        "light_probe='missing.hdr'",
    ] {
        assert!(scene(props, "w:mesh{}").is_err(), "{props}");
    }
}

#[test]
#[ignore = "requires a Vulkan device"]
fn point_and_spot_lights_use_scene_units_and_metal_rejects_ambient_diffuse() -> Result {
    for kind in ["point", "spot"] {
        // White light has half the on-axis brightness at 100 scene units
        // and one tenth at 300. Measure the sRGB result on a matte surface.
        for (distance, expected) in [(100, 162u8), (300, 76)] {
            let frame = scene(
                "",
                &format!(
                    "w:camera{{position={{0,0,600}}}}
                w:light{{kind='{kind}',position={{0,0,{distance}}},intensity=1}}
                w:mesh{{geometry='plane',scale=6,material={{color='#dddddd',roughness=1}}}}"
                ),
            )?;
            let color = pixel(&frame, 160, 120);
            assert!(
                color[..3].iter().all(|c| c.abs_diff(expected) < 4),
                "{kind} {distance} {color:?}"
            );
        }
    }
    let metal = scene(
        "",
        "w:light{rotation={135,0,0},ambient='white'}
        w:mesh{geometry='plane',scale=5,material={color='#69b293',metalness=1}}",
    )?;
    assert_eq!(pixel(&metal, 160, 120), [0, 0, 0, 255]);
    Ok(())
}

#[test]
#[ignore = "requires a Vulkan device"]
fn viewport_participates_in_blend_and_filter_passes() -> Result {
    let body = "w:mesh{geometry='plane',scale=6,material={color='red',unlit=true}}";
    let blend = scene("blend_mode='difference'", body)?;
    // Subtract the red component of the 2D magenta background.
    assert_eq!(pixel(&blend, 160, 120), [0, 0, 255, 255]);
    let filtered = scene("effects={{type='invert'}}", body)?;
    assert_eq!(pixel(&filtered, 160, 120), [0, 255, 255, 255]);
    Ok(())
}
