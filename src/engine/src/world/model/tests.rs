//! An original two-joint strip with independent skinning, translation,
//! step, cubic and morph clips. Exercise all three glTF buffer transports.
use super::*;
use base64::{Engine, engine::general_purpose::STANDARD};
use serde_json::json;

fn strip() -> Json {
    serde_json::from_str(include_str!(
        "../../../../../tests/fixtures/models/strip.gltf"
    ))
    .unwrap()
}
fn split(doc: &mut Json) -> Vec<u8> {
    let uri = doc["buffers"][0]
        .as_object_mut()
        .unwrap()
        .remove("uri")
        .unwrap();
    STANDARD
        .decode(uri.as_str().unwrap().split_once(',').unwrap().1)
        .unwrap()
}
fn glb(mut doc: Json) -> Vec<u8> {
    let mut binary = split(&mut doc);
    let mut text = serde_json::to_vec(&doc).unwrap();
    text.resize(text.len().next_multiple_of(4), b' ');
    binary.resize(binary.len().next_multiple_of(4), 0);
    let mut out = b"glTF".to_vec();
    out.extend(2u32.to_le_bytes());
    out.extend(((28 + text.len() + binary.len()) as u32).to_le_bytes());
    for (name, chunk) in [(b"JSON", text), (b"BIN\0", binary)] {
        out.extend((chunk.len() as u32).to_le_bytes());
        out.extend(name);
        out.extend(chunk);
    }
    out
}
fn pose(model: &Model, name: Json, time: f64, repeat: bool) -> Vec<Pose> {
    let mut state = model.rest.clone();
    animation::sample(
        &model.clips,
        &mut state,
        &json!({"clip":name,"time":time,"loop":repeat}),
    )
    .unwrap();
    state
}

#[test]
fn gltf_skin_morph_and_interpolation_modes() {
    let tmp = tempfile::tempdir().unwrap();
    let mut cache = Cache::default();
    let mut doc = strip();
    std::fs::write(
        tmp.path().join("embedded.gltf"),
        serde_json::to_vec(&doc).unwrap(),
    )
    .unwrap();
    std::fs::write(tmp.path().join("strip.glb"), glb(doc.clone())).unwrap();
    let binary = split(&mut doc);
    doc["buffers"][0]["uri"] = json!("strip.bin");
    std::fs::write(tmp.path().join("strip.bin"), binary).unwrap();
    std::fs::write(
        tmp.path().join("external.gltf"),
        serde_json::to_vec(&doc).unwrap(),
    )
    .unwrap();
    for file in ["embedded.gltf", "strip.glb", "external.gltf"] {
        let model = Model::load(&mut cache, &tmp.path().join(file)).unwrap();
        assert_eq!(model.clips.len(), 6);
        assert_eq!(model.skins[0].joints, [1, 2]);
        let frame = |id: &str, t| pose(&model, json!(id), t, false);
        let middle = frame("Bend", 0.5)[2].rotation;
        assert!(middle.angle_between(Quat::from_rotation_z(std::f32::consts::FRAC_PI_4)) < 0.001);
        assert_ne!(frame("Bend", 1.)[2].rotation, middle);
        for t in [-0.5, 2.5] {
            assert_eq!(pose(&model, json!(1), t, true)[2].rotation, middle)
        }
        for (name, t, x) in [
            ("Slide", 1., 100.),
            ("Bend", 0.5, 0.),
            ("Hold", 0.25, 0.),
            ("Hold", 0.75, 50.),
            ("Step", 0.99, 0.),
            ("Step", 1., 100.),
            ("Cubic", 0.5, 75.),
        ] {
            assert_eq!(
                frame(name, t)[1].translation,
                Vec3::new(x, 0., 0.),
                "{file} {name}"
            );
        }
        assert_eq!(frame("Slide", 1.)[2].rotation, Quat::IDENTITY);
        assert_eq!(frame("Morph", 0.5)[0].weights, [0.5]);
        assert!(frame("Bend", 0.5)[0].weights.iter().all(|v| *v == 0.));
        let mut invalid = model.rest.clone();
        let msg =
            animation::sample(&model.clips, &mut invalid, &json!({"clip":"Missing"})).unwrap_err();
        assert!(msg.contains("Bend") && msg.contains("Slide"));
        assert!(animation::sample(&model.clips, &mut invalid, &json!({"clip":0})).is_err());
    }
}

#[test]
fn sparse_and_normalized_channels_and_bad_buffers() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("strip.gltf");
    let load = |doc: &Json| {
        std::fs::write(&path, serde_json::to_vec(doc).unwrap()).unwrap();
        Model::load(&mut Cache::default(), &path)
    };
    let mut doc = strip();
    let mut buffer = split(&mut doc);
    let index = buffer.len();
    buffer.extend([1u8, 0, 0, 0]);
    let views = doc["bufferViews"].as_array_mut().unwrap();
    let slot = views.len();
    views.push(json!({"buffer":0,"byteOffset":index,"byteLength":1}));
    let offset = views[6]["byteOffset"].as_u64().unwrap() + 12;
    views.push(json!({"buffer":0,"byteOffset":offset,"byteLength":12}));
    doc["accessors"][6] = json!({"componentType":5126,"count":2,"type":"VEC3","sparse":{
        "count":1,"indices":{"bufferView":slot,"componentType":5121},"values":{"bufferView":slot+1}}});
    let float = doc["bufferViews"][11]["byteOffset"].as_u64().unwrap() as usize;
    buffer[float..float + 2].copy_from_slice(&[0, 255]);
    doc["accessors"][11]["componentType"] = json!(5121);
    doc["accessors"][11]["normalized"] = json!(true);
    doc["buffers"][0] = json!({"byteLength":buffer.len(),"uri":format!("data:application/octet-stream;base64,{}",STANDARD.encode(buffer))});
    let model = load(&doc).unwrap();
    assert_eq!(
        pose(&model, json!("Slide"), 0.5, false)[1].translation.x,
        50.
    );
    assert_eq!(pose(&model, json!("Morph"), 0.5, false)[0].weights, [0.5]);
    doc["accessors"][6]["sparse"]["indices"]["byteOffset"] = json!(4096);
    assert!(load(&doc).is_err());
}

#[test]
fn recheck_external_animation_buffers_on_cache_hits() {
    let dir = tempfile::tempdir().unwrap();
    let mut doc = strip();
    let mut binary = split(&mut doc);
    let buf = dir.path().join("rig.bin");
    let model = dir.path().join("rig.gltf");
    doc["buffers"][0]["uri"] = json!("rig.bin");
    std::fs::write(&buf, &binary).unwrap();
    std::fs::write(&model, serde_json::to_vec(&doc).unwrap()).unwrap();
    let mut cache = Cache::default();
    let original = cache.model(&model).unwrap();
    assert!(Rc::ptr_eq(&original, &cache.model(&model).unwrap()));
    assert!(original.byte_cost() > binary.len());
    binary.truncate(3);
    std::fs::write(&buf, &binary).unwrap();
    assert!(cache.model(&model).is_err());
}
