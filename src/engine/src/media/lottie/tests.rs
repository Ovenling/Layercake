use super::*;
#[test]
fn moving_circle() {
    let anim = crate::media::assets::Animated::open(
        &Path::new(env!("CARGO_MANIFEST_DIR")).join("../../tests/fixtures/animated/moving.json"),
        "lottie",
    )
    .unwrap();
    assert_eq!(
        (anim.width, anim.height, anim.fps, anim.duration),
        (200, 100, 30., 2.)
    );
    for (time, x) in [(0., 30), (1., 100), (1.99, 170)] {
        let frame = anim.render(time, 200, 200).unwrap();
        assert!(frame.get_pixel(x, 100)[3] > 240);
        assert_eq!(frame.get_pixel(x, 50)[3], 0);
    }
}

#[test]
fn solids_blend_and_respect_in_point() {
    let desc = json!({"w":16,"h":16,"ip":20,"op":40,"fr":30,"layers":[
        {"ty":1,"sw":8,"sh":8,"sc":"#00ff00","ip":20,"op":25,"bm":16},
        {"ty":1,"sw":16,"sh":16,"sc":"#ff0000","ip":20,"op":40}
    ]});
    let animation = Lottie::new(desc, Path::new(".")).unwrap();
    assert_eq!(
        animation.render(0, 16, 16).unwrap().get_pixel(4, 4).0,
        [255, 255, 0, 255]
    );
    assert_eq!(
        animation.render(6, 16, 16).unwrap().get_pixel(4, 4).0,
        [255, 0, 0, 255]
    );
}
#[test]
fn image_resources() {
    let dir = tempfile::tempdir().unwrap();
    let file = dir.path().join("pixel.png");
    RgbaImage::from_pixel(8, 8, image::Rgba([255, 0, 0, 128]))
        .save(&file)
        .unwrap();
    let url = format!(
        "data:image/png;base64,{}",
        base64::engine::general_purpose::STANDARD.encode(std::fs::read(file).unwrap())
    );
    for p in ["pixel.png", &url] {
        let desc = json!({"w":8,"h":8,"ip":0,"op":10,"fr":30,
            "assets":[{"id":"image","w":8,"h":8,"p":p,"u":""}],
            "layers":[{"ty":2,"refId":"image","ip":0,"op":10,"ks":{}}]});
        let animation = Lottie::new(desc, dir.path()).unwrap();
        assert_eq!(
            animation.render(0, 8, 8).unwrap().get_pixel(4, 4).0,
            [255, 0, 0, 128]
        );
    }
}

#[test]
fn two_instances_can_sample_different_times() {
    let desc = json!({"w":16,"h":8,"ip":0,"op":60,"fr":30,
    "assets":[{"id":"square","layers":[{"ty":1,"sw":8,"sh":8,"sc":"#0000ff","ip":0,"op":10}]}],
    "layers":[
        {"ty":0,"refId":"square","w":8,"h":8,"ip":0,"op":60,"st":0,"tm":{"a":0,"k":0}},
        {"ty":0,"refId":"square","w":8,"h":8,"ip":0,"op":60,"st":0,"ks":{"p":{"a":0,"k":[8,0]}}}
    ]});
    let anim = Lottie::new(desc, Path::new(".")).unwrap();
    for frame in [30, 0, 30] {
        let out = anim.render(frame, 16, 8).unwrap();
        assert_eq!(out.get_pixel(4, 4)[3], 255);
        assert_eq!(out.get_pixel(12, 4)[3], if frame == 0 { 255 } else { 0 });
    }
}

#[test]
fn layer_masks_compose_before_painting() {
    let mask = |mode: &str, x: i32, opacity: i32| {
        json!({"mode":mode,"inv":false,"o":{"a":0,"k":opacity},
          "pt":{"a":0,"k":{"c":true,"v":[[x,0],[x+8,0],[x+8,8],[x,8]],"i":[[0,0],[0,0],[0,0],[0,0]],"o":[[0,0],[0,0],[0,0],[0,0]]}}})
    };
    let desc = json!({"w":24,"h":8,"ip":0,"op":10,"fr":30,
            "layers":[{"ty":1,"sw":24,"sh":8,"sc":"#00ff00","ip":0,"op":10,
            "masksProperties":[mask("a",0,100),mask("a",16,50),mask("s",4,100)]}]});
    let anim = Lottie::new(desc, Path::new(".")).unwrap();
    let img = anim.render(0, 24, 8).unwrap();
    assert_eq!(
        [2, 6, 14, 20].map(|x| img.get_pixel(x, 4)[3]),
        [255, 0, 0, 128]
    );
}
#[test]
fn luma_matte_uses_brightness_instead_of_alpha() {
    for (tt, expected) in [(1, 255), (2, 0), (3, 0), (4, 255)] {
        let desc = json!({"w":8,"h":8,"ip":0,"op":10,"fr":30,
                "layers":[{"ind":1,"ty":1,"sw":8,"sh":8,"sc":"#000000","ip":0,"op":10,"td":1},
                {"ind":2,"ty":1,"sw":8,"sh":8,"sc":"#ff0000","ip":0,"op":10,"tt":tt}]});
        let anim = Lottie::new(desc, Path::new(".")).unwrap();
        assert_eq!(
            anim.render(0, 8, 8).unwrap().get_pixel(4, 4)[3],
            expected,
            "tt={tt}"
        );
    }
}

#[test]
fn hard_mix_thresholds_channels() {
    let desc = json!({"w":4,"h":4,"ip":0,"op":2,"fr":30,"layers":[
        {"ty":1,"sw":4,"sh":4,"sc":"#809010","ip":0,"op":2,"bm":17},
        {"ty":1,"sw":4,"sh":4,"sc":"#4050ff","ip":0,"op":2}
    ]});
    let animation = Lottie::new(desc, Path::new(".")).unwrap();
    assert_eq!(
        animation.render(0, 4, 4).unwrap().get_pixel(1, 1).0,
        [0, 0, 255, 255]
    );
}
