//! Long-lived Preview process contracts, including inline and mapped slots.
use super::*;
use serde_json::json;
use std::{
    io::{BufRead, BufReader, Read, Write},
    process::Stdio,
};

fn initial() -> Json {
    json!({"protocolVersion":1,"reset":true,"frame":0,
    "composition":{"width":64,"height":48,"fps":30},
    "commands":[
        {"op":"create","id":1,"nodeType":"Rectangle"},
        {"op":"setProperty","id":1,"key":"x","value":4},
        {"op":"setProperty","id":1,"key":"y","value":8},
        {"op":"setProperty","id":1,"key":"width","value":12},
        {"op":"setProperty","id":1,"key":"height","value":8},
        {"op":"setProperty","id":1,"key":"fill","value":"#f04a60"},
        {"op":"insert","parent":0,"child":1}
    ]})
}

#[test]
fn retained_scene_survives_failed_deltas_resizes_and_mapping_changes() {
    for mapping in ["", "mapped", "not-a-directory"] {
        let root = Workspace::new();
        fs::create_dir(root.path("mapped")).unwrap();
        root.write("not-a-directory", b"file");
        let mut cmd = root.app(WORKER);
        cmd.env_remove("LAYERCAKE_FRAME_DIRECTORY");
        if !mapping.is_empty() {
            cmd.env("LAYERCAKE_FRAME_DIRECTORY", root.path(mapping));
        }
        let mut child = cmd
            .arg("--render-stream")
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .spawn()
            .unwrap();
        let mut stdout = BufReader::new(child.stdout.take().unwrap());
        let mut stdin = child.stdin.take().unwrap();
        let mut mappings = [String::new(), String::new()];
        let mut request = |serial, percent, messages: Vec<Json>| {
            let req = json!({"serial":serial,"width":64,"height":48,"fps":30,"frame":serial,
                "previewPercent":percent,"backend":"software","inspect":true,"messages":messages});
            writeln!(stdin, "{req}").unwrap();
            let mut header = String::new();
            stdout.read_line(&mut header).unwrap();
            let result: Json = serde_json::from_str(&header).unwrap();
            assert_eq!(result["serial"], serial);
            let n = result["bytes"].as_u64().unwrap() as usize;
            if n == 0 {
                assert!(result["error"].is_string());
                return (result, vec![]);
            }
            assert!(result["layers"].is_array(), "{result}");
            assert_eq!(n, 64 * 48 * 4 * (percent as usize).pow(2) / 10000);
            if mapping == "mapped" {
                let slot = result["slot"].as_u64().unwrap() as usize;
                let name = result["mapping"].as_str().unwrap();
                assert_eq!(Path::new(name).components().count(), 1);
                if percent == 100 && !mappings[slot].is_empty() {
                    assert_eq!(mappings[slot], name)
                }
                mappings[slot] = name.to_owned();
                let bytes = fs::read(root.path(mapping).join(name)).unwrap();
                assert_eq!(bytes.len(), n);
                (result, bytes)
            } else {
                assert!(result["mapping"].is_null());
                let mut data = vec![0; n];
                stdout.read_exact(&mut data).unwrap();
                (result, data)
            }
        };
        let (a, first) = request(0, 100, vec![initial()]);
        let at = 4 * (9 * 64 + 5);
        assert_eq!(a["width"], 64);
        assert_eq!(&first[at..at + 4], &[240, 74, 96, 255]);
        let change = json!({"op":"setProperty","id":1,"key":"x","value":24});
        let bad = json!({"protocolVersion":1,"commands":[change,{"op":"setProperty","id":999,"key":"x","value":0}]});
        let (failure, bytes) = request(1, 100, vec![bad]);
        assert!(failure["error"].is_string() && bytes.is_empty());
        let (again, stable) = request(2, 100, vec![]);
        assert_eq!(again["metrics"]["preparedRecordsBuilt"], 0);
        assert!(first == stable);
        let ok = json!({"protocolVersion":1,"commands":[change]});
        let (_, moved) = request(3, 100, vec![ok]);
        assert_eq!(&moved[at..at + 4], &[0, 0, 0, 255]);
        assert_eq!(&moved[at + 80..at + 84], &[240, 74, 96, 255]);
        let (small, scaled) = request(4, 50, vec![]);
        assert_eq!(small["width"], 32);
        assert_eq!(scaled.len(), 32 * 24 * 4);
        writeln!(stdin, "{}", json!({"type":"shutdown"})).unwrap();
        drop(stdin);
        assert!(child.wait().unwrap().success());
        assert_eq!(fs::read_dir(root.path("mapped")).unwrap().count(), 0);
    }
}

#[test]
fn decode_streams_publish_exact_sizes_and_timestamps() {
    let root = Workspace::new();
    let data = success(
        root.app(WORKER)
            .arg("--decode-image")
            .arg(fixtures().join("images/filter_source.png")),
    )
    .stdout;
    let (header, pixels) = record(&data);
    assert!(header["originalWidth"].as_u64().unwrap() > 0);
    assert_eq!(pixels.len(), header["bytes"].as_u64().unwrap() as usize);
    root.ffmpeg(&[
        "-f",
        "lavfi",
        "-i",
        "testsrc2=s=128x64:r=8:d=1",
        "-threads",
        "1",
        "-c:v",
        "libopenh264",
        "video.mp4",
    ]);
    let data = success(root.app(WORKER).args(["--decode-video", "video.mp4"])).stdout;
    let mut rest = &data[..];
    for i in 0..8 {
        let (head, data) = record(rest);
        assert_eq!(head["ptsUs"], 125000 * i, "{head}");
        let bytes = head["bytes"].as_u64().unwrap() as usize;
        assert_eq!(
            bytes,
            (head["width"].as_u64().unwrap() * head["height"].as_u64().unwrap() * 4) as usize
        );
        rest = &data[bytes..];
    }
    let (end, unused) = record(rest);
    assert_eq!(end["end"], true);
    assert_eq!(end["ptsUs"], 1_000_000);
    assert!(unused.is_empty())
}
fn record(bytes: &[u8]) -> (Json, &[u8]) {
    let end = bytes.iter().position(|&n| n == b'\n').unwrap();
    (
        serde_json::from_slice(&bytes[..end]).unwrap(),
        &bytes[end + 1..],
    )
}
