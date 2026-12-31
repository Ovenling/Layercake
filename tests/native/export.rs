use super::*;

fn encode(root: &Workspace, codec: &str, path: &str, workers: &str) -> Output {
    let mut cmd = root.command();
    cmd.env("LAYERCAKE_EXPORT_PROGRESS", "1").args([
        "--workers",
        workers,
        "--frames",
        "0:9",
        "--codec",
        codec,
        "--video-output",
        path,
    ]);
    if matches!(codec, "prores" | "vp9") {
        cmd.arg("--transparent");
    }
    success(&mut cmd)
}

#[test]
fn default_hevc_keeps_held_frames_across_prediction_groups() {
    let root = Workspace::new();
    root.write(
        "demo.lua",
        r##"
return Layercake.composition {
    duration_in_frames=37,stillRanges={{from=7,to=11},{from=23,to=27}},
    setup=function(scene)
        local bar=scene:rectangle{width=10,height=64,fill="#ffffff"}
        return function(ctx)
            local f=ctx.frame
            if f>=7 and f<=11 then f=7 elseif f>=23 and f<=27 then f=23 end
            bar:set{x=f}
        end
    end
}"##,
    );
    for file in ["held.mp4", "held.mov", "held.mkv"] {
        success(root.command().args([
            "--duration",
            "37",
            "--frames",
            "0:36",
            "--workers",
            "1",
            "--codec",
            "h265",
            "--video-output",
            file,
        ]));
        let probe = success(Command::new("ffprobe").current_dir(root.0.path()).args([
            "-v",
            "error",
            "-select_streams",
            "v",
            "-show_entries",
            "packet=pts_time,dts_time",
            "-of",
            "json",
            file,
        ]));
        let info: Json = serde_json::from_slice(&probe.stdout).unwrap();
        let packets = info["packets"].as_array().unwrap();
        let frames = (0..37).filter(|f| !(8..12).contains(f) && !(24..28).contains(f));
        assert_eq!(packets.len(), 29, "{file}");
        for (packet, frame) in packets.iter().zip(frames.clone()) {
            assert_eq!(
                packet["pts_time"],
                format!("{:.6}", f64::from(frame) / 10.),
                "{file}"
            );
            assert_eq!(packet["dts_time"], packet["pts_time"], "{file}");
        }
        let decoded = root.ffmpeg(&[
            "-xerror",
            "-i",
            file,
            "-fps_mode",
            "passthrough",
            "-pix_fmt",
            "gray",
            "-f",
            "rawvideo",
            "-",
        ]);
        assert_eq!(decoded.len(), packets.len() * 64 * 64, "{file}");
        for (image, frame) in decoded.chunks_exact(64 * 64).zip(frames) {
            let row = &image[32 * 64..33 * 64];
            assert_eq!(
                row.iter().position(|&y| y > 128),
                Some(frame as usize),
                "{file}"
            );
        }
    }
}

#[test]
fn software_video_keeps_visible_edges_and_authored_timing() {
    let root = Workspace::new();
    root.write(
        "demo.lua",
        r##"
return Layercake.composition {
    duration_in_frames=10,stillRanges={{from=0,to=3},{from=5,to=8}},
    setup=function(scene)
        scene:rectangle{x=96,y=0,width=2,height=54,fill="#ffffff"}
        scene:rectangle{x=0,y=52,width=98,height=2,fill="#ffffff"}
    end
}"##,
    );
    for (codec, encoder) in [("h264", "libopenh264"), ("h265", "libkvazaar")] {
        for container in ["mp4", "mov", "mkv"] {
            let file = format!("{codec}.{container}");
            let result = success(root.command().args([
                "--width",
                "98",
                "--height",
                "54",
                "--workers",
                "1",
                "--codec",
                codec,
                "--video-bitrate",
                "500k",
                "--frames",
                "0:9",
                "--video-output",
                &file,
            ]));
            let log = String::from_utf8_lossy(&result.stdout);
            assert!(log.contains(&format!("{encoder} (software)")), "{log}");
            let probe = root.probe(&file);
            let video = &probe["streams"][0];
            assert_eq!(video["width"], 98);
            assert_eq!(video["height"], 54);
            let pts = success(Command::new("ffprobe").current_dir(root.0.path()).args([
                "-v",
                "error",
                "-select_streams",
                "v",
                "-show_entries",
                "packet=pts_time",
                "-of",
                "csv=p=0",
                &file,
            ]));
            let stamps = String::from_utf8(pts.stdout)
                .unwrap()
                .lines()
                .map(|s| s.parse::<f64>().unwrap())
                .collect::<Vec<_>>();
            assert_eq!(stamps, [0., 0.4, 0.5, 0.9], "{file}");
            let pixels = root.ffmpeg(&[
                "-xerror",
                "-i",
                &file,
                "-frames:v",
                "1",
                "-pix_fmt",
                "gray",
                "-f",
                "rawvideo",
                "-",
            ]);
            assert_eq!(pixels.len(), 98 * 54);
            assert!(
                pixels[20 * 98 + 97] > 180
                    && pixels[53 * 98 + 20] > 180
                    && pixels[20 * 98 + 94] < 45,
                "{file}"
            );
        }
    }
}

#[test]
fn muxes_full_duration_with_alpha_and_progress() {
    let root = Workspace::demo();
    for (codec, name) in [
        ("h264", "video.mp4"),
        ("h265", "video-h265.mp4"),
        ("prores", "video.mov"),
        ("vp9", "video.webm"),
        ("gif", "video.gif"),
    ] {
        let out = encode(&root, codec, name, "2");
        let stdout = String::from_utf8(out.stdout).unwrap();
        assert!(stdout.contains("LAYERCAKE_PROGRESS 10 10"), "{stdout}");
        for stage in [
            "Saving output file",
            "Completing file save",
            if codec == "gif" {
                "Encoding GIF"
            } else {
                "Combining audio and video"
            },
        ] {
            assert!(stdout.contains(stage), "missing {stage} in {stdout}")
        }
        let probe = root.probe(name);
        let duration: f64 = probe["format"]["duration"]
            .as_str()
            .unwrap()
            .parse()
            .unwrap();
        assert!((duration - 1.).abs() < 0.12, "{name} duration {duration}");
        let streams = probe["streams"].as_array().unwrap();
        assert_eq!(streams.len(), if codec == "gif" { 1 } else { 2 });
        assert_eq!(
            streams[0]["codec_name"],
            if codec == "h265" { "hevc" } else { codec }
        );
        assert_eq!(streams[0]["width"], 64);
        assert_eq!(streams[0]["height"], 64);
        if streams.len() == 2 {
            assert_eq!(streams[1]["codec_type"], "audio")
        }
        let mut decode = vec!["-xerror"];
        if codec == "vp9" {
            decode.extend(["-c:v", "libvpx-vp9"])
        }
        decode.extend([
            "-i",
            name,
            "-map",
            "0:v",
            "-fps_mode",
            "passthrough",
            "-pix_fmt",
            "rgba",
            "-f",
            "rawvideo",
            "-",
        ]);
        let frames = root.ffmpeg(&decode);
        assert_eq!(frames.len(), 10 * 64 * 64 * 4, "{name}");
        if matches!(codec, "prores" | "vp9") {
            assert!(frames[3] < 8, "{name} is opaque outside its content");
            assert!(
                frames[4 * (32 * 64 + 32) + 3].abs_diff(128) < 7,
                "wrong {name} coverage"
            );
        }
    }
}
#[test]
fn deterministic_frame_order_scale_and_atomic_failures() {
    let root = Workspace::demo();
    for workers in ["1", "4"] {
        success(root.command().args([
            "--frames",
            "2:8",
            "--workers",
            workers,
            "--frames-dir",
            workers,
            "--transparent",
        ]));
    }
    for n in 2..=8 {
        let path = format!("frame-{n:06}.png");
        let first = root.read(&format!("1/{path}"));
        assert_eq!(first, root.read(&format!("4/{path}")));
        let image = image::load_from_memory(&first).unwrap().to_rgba8();
        assert_eq!(image.dimensions(), (64, 64));
        assert_eq!(image.get_pixel(15 + n, 32)[3], 0);
        assert_eq!(image.get_pixel(16 + n, 32)[3], 128);
    }
    success(root.command().args([
        "--render-scale",
        "200",
        "--frame",
        "2",
        "--output",
        "一.png",
    ]));
    assert_eq!(
        image::image_dimensions(root.path("一.png")).unwrap(),
        (128, 128)
    );
    let previous = b"keep this export";
    root.write("existing.mp4", previous);
    for extra in [
        &["--codec", "prores"][..],
        &["--video-bitrate", "1.2foo"],
        &["--video-bitrate", "123"],
        &["--video-bitrate", "1000000001"],
        &["--render-scale", "75"],
        &["--frames", "3:1"],
        &["--workers", "-2"],
        &["--audio", "absent.wav"],
    ] {
        failure(
            root.command()
                .args(["--frames", "0:9", "--video-output", "existing.mp4"])
                .args(extra),
        );
        assert_eq!(root.read("existing.mp4"), previous);
    }
    root.write(
        "demo.lua",
        r#"
return Layercake.composition{setup=function(scene)
    scene:rectangle{width=32,height=32}
    return function(ctx) if ctx.frame==5 then error("interrupted worker") end end
end}
"#,
    );
    let error = failure(root.command().args([
        "--frames",
        "0:9",
        "--workers",
        "3",
        "--video-output",
        "existing.mp4",
    ]));
    assert!(error.contains("interrupted worker"), "{error}");
    assert_eq!(root.read("existing.mp4"), previous);
    assert!(!fs::read_dir(&root.0).unwrap().any(|e| {
        e.unwrap()
            .file_name()
            .to_string_lossy()
            .starts_with(".layercake-")
    }));
}

#[test]
fn two_pass_gif_matches_an_independent_palette() {
    let root = Workspace::demo();
    let common = ["--frames", "2:8", "--workers", "3", "--constant-frame-rate"];
    success(root.command().args(common).args(["--frames-dir", "frames"]));
    success(
        root.command()
            .args(common)
            .args(["--codec", "gif", "--video-output", "actual.gif"]),
    );
    root.ffmpeg(&[
        "-framerate",
        "10",
        "-start_number",
        "2",
        "-i",
        "frames/frame-%06d.png",
        "-filter_complex",
        "[0:v]split[a][b];[a]palettegen[p];[b][p]paletteuse",
        "expected.gif",
    ]);
    let decode = |name: &str| {
        root.ffmpeg(&[
            "-xerror",
            "-i",
            name,
            "-fps_mode",
            "passthrough",
            "-f",
            "rawvideo",
            "-pix_fmt",
            "rgba",
            "-",
        ])
    };
    let actual = decode("actual.gif");
    assert_eq!(actual.len(), 7 * 64 * 64 * 4);
    assert!(actual == decode("expected.gif"));
}

#[test]
fn still_ranges_are_reused_across_parallel_partitions() {
    let root = Workspace::new();
    root.write(
        "demo.lua",
        r##"
return Layercake.composition {
    duration_in_frames=10,
    stillRanges={{from=0,to=3},{from=5,to=8}},
    setup=function(scene)
        local shape=scene:rectangle{x=0,y=0,width=8,height=8,fill="#fff"}
        return function(ctx)
            local n=ctx.frame
            shape:set{x=n<=3 and 0 or (n>=5 and n<=8) and 5 or n}
        end
    end
}
"##,
    );
    let out = success(root.command().args([
        "--frames",
        "0:9",
        "--workers",
        "3",
        "--constant-frame-rate",
        "--frames-dir",
        "stills",
    ]));
    let stdout = String::from_utf8(out.stdout).unwrap();
    assert!(stdout.contains("reused 6 frames"), "{stdout}");
    for (a, b) in [(0, 3), (5, 8)] {
        let frame = |i: i32| root.read(&format!("stills/frame-{i:06}.png"));
        assert_eq!(frame(a), frame(b));
        assert_ne!(frame(a), frame(b + 1));
    }
}

#[test]
fn queued_and_synchronous_outputs_have_the_same_pixels_and_measured_stages() {
    let root = Workspace::demo();
    for capacity in [0, 2] {
        let dir = format!("frames-{capacity}");
        let mut command = root.command();
        if capacity == 0 {
            command
                .env("LAYERCAKE_DISABLE_FRAME_PIPELINE", "1")
                .env("LAYERCAKE_PROFILE_PROCESS", "1");
        } else {
            command
                .env_remove("LAYERCAKE_DISABLE_FRAME_PIPELINE")
                .arg("--profile");
        }
        let out = success(command.args([
            "--frames",
            "1:6",
            "--readback-depth",
            "2",
            "--workers",
            "2",
            "--frames-dir",
            &dir,
        ]));
        let err = String::from_utf8(out.stderr).unwrap();
        let profiles: Vec<Json> = err
            .lines()
            .filter_map(|s| s.strip_prefix("layercake-process-profile "))
            .map(|s| serde_json::from_str(s).unwrap())
            .collect();
        assert_eq!(profiles.len(), 1, "{err}");
        let process = &profiles[0];
        assert_eq!(process["renderedFrames"], 6);
        let queue = &process["preparationPipeline"];
        assert_eq!(queue["capacity"], capacity);
        assert_eq!(queue["consumedFrames"], 6);
        let peak = queue["peakQueued"].as_u64().unwrap();
        assert_eq!(peak == 0, capacity == 0);
        assert!(peak <= capacity);
        let stages = process["stages"].as_object().unwrap();
        let total = stages.values().map(|v| v.as_f64().unwrap()).sum::<f64>();
        assert!(total > 0. && (process["mainLifetimeMs"].as_f64().unwrap() - total).abs() < 0.001);
        assert!(stages["frameLoopMs"].as_f64().unwrap() > 0.);
        assert_eq!(
            err.lines()
                .filter(|s| s.starts_with("layercake-profile "))
                .count(),
            if capacity > 0 { 6 } else { 0 }
        );
    }
    for n in 1..=6 {
        let name = format!("frame-{n:06}.png");
        assert_eq!(
            root.read(&format!("frames-0/{name}")),
            root.read(&format!("frames-2/{name}"))
        );
    }
}
