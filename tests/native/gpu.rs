//! Real Vulkan encode and decode. This needs a device supporting H.264 video.
use super::*;

fn device_report(out: Output, count: usize) -> Vec<Json> {
    let stdout = String::from_utf8(out.stdout).unwrap();
    assert!(
        stdout.contains("gpu-resident") && stdout.contains("CPU conversions=0"),
        "{stdout}"
    );
    let stderr = String::from_utf8(out.stderr).unwrap();
    let frames: Vec<Json> = stderr
        .lines()
        .filter_map(|line| line.strip_prefix("layercake-profile "))
        .map(|line| serde_json::from_str(line).unwrap())
        .collect();
    assert_eq!(frames.len(), count);
    for (i, frame) in frames.iter().enumerate() {
        assert_eq!(frame["frame"], i);
        assert_eq!(frame["readbackDepth"], 0);
        assert_eq!(frame["textureReadbacks"].as_u64().unwrap_or_default(), 0);
    }
    frames
}

#[test]
#[ignore = "requires the Vulkan video extensions"]
fn shaders_and_3d_remain_on_device_across_topology_changes() {
    let root = Workspace::new();
    let render = || {
        let mut cmd = root.app(RENDER);
        cmd.arg("--lua")
            .arg(fixtures().join("lua/scene3d_transition.lua"))
            .args([
                "--width",
                "1920",
                "--height",
                "1080",
                "--fps",
                "60",
                "--duration",
                "42",
                "--backend",
                "vulkan",
            ]);
        cmd
    };
    let result = success(render().args([
        "--workers",
        "1",
        "--profile",
        "--hardware-encoder",
        "h264_vulkan",
        "--frames",
        "0:41",
        "--video-output",
        "mixed.mp4",
    ]));
    device_report(result, 42);
    let pixels = root.ffmpeg(&[
        "-xerror",
        "-i",
        "mixed.mp4",
        "-vf",
        "scale=320:180",
        "-f",
        "rawvideo",
        "-pix_fmt",
        "rgb24",
        "-",
    ]);
    let stride = 320 * 180 * 3;
    assert_eq!(pixels.len(), 42 * stride);
    success(render().args([
        "--workers",
        "1",
        "--frames",
        "0:41",
        "--frames-dir",
        "sequence",
        "--readback-depth",
        "1",
    ]));
    for n in [0usize, 6, 9, 15, 24, 27, 33] {
        success(render().args(["--frame", &n.to_string(), "--output", "seek.png"]));
        let seek = image::open(root.path("seek.png")).unwrap().to_rgb8();
        let continuous = image::open(root.path(&format!("sequence/frame-{n:06}.png")))
            .unwrap()
            .to_rgb8();
        assert_eq!(seek.dimensions(), continuous.dimensions());
        let diff = |a: &[u8], b: &[u8]| {
            a.iter()
                .zip(b)
                .map(|(x, y)| x.abs_diff(*y) as f64)
                .sum::<f64>()
                / a.len() as f64
        };
        assert!(diff(&seek, &continuous) < 0.5, "frame {n}");
        let small = image::imageops::resize(&seek, 320, 180, image::imageops::FilterType::Triangle);
        let error = diff(&small, &pixels[n * stride..][..stride]);
        assert!(error < 8., "mean RGB difference at {n}: {error}");
    }
}

#[test]
#[ignore = "requires the Vulkan video extensions"]
fn embedded_animation_changes_the_exported_pose() {
    let root = Workspace::new();
    root.write(
        "strip.gltf",
        fs::read(fixtures().join("models/strip.gltf")).unwrap(),
    );
    root.write("pose.lua","return Layercake.composition{setup=function(s) local w=s:scene3d{width=320,height=240} local m=w:model{src='strip.gltf'} return function(c) m:set{animation={clip='Bend',time=c.time}} end end}");
    let result = success(root.app(RENDER).args([
        "--lua",
        "pose.lua",
        "--width",
        "320",
        "--height",
        "240",
        "--fps",
        "12",
        "--duration",
        "12",
        "--frames",
        "0:11",
        "--workers",
        "1",
        "--backend",
        "vulkan",
        "--hardware-encoder",
        "h264_vulkan",
        "--video-output",
        "pose.mp4",
        "--profile",
    ]));
    device_report(result, 12);
    let frames = root.ffmpeg(&[
        "-xerror", "-i", "pose.mp4", "-f", "rawvideo", "-pix_fmt", "rgb24", "-",
    ]);
    assert_eq!(frames.len(), 12 * 320 * 240 * 3);
    let mut frames = frames.chunks_exact(320 * 240 * 3);
    assert!(frames.next() != frames.next_back());
}

#[test]
#[ignore = "requires the Vulkan video extensions"]
fn nv12_color_and_padding_survive_the_filter_delay() {
    let root = Workspace::new();
    // Neither dimension is a multiple of a workgroup or a video macroblock.
    root.write(
        "matrix.lua",
        r##"
return Layercake.composition {
    setup=function(scene)
        local back=scene:rectangle{width=402,height=234,fill="red"}
        scene:rectangle{width=32,height=32,fill="white"}
        scene:rectangle{x=354,y=186,width=40,height=40,fill="black"}
        local colors={"#ff0000","#00ff00","#0000ff","#ffffff","#000000","#808080"}
        return function(ctx) back:set{fill=colors[ctx.frame%6+1]} end
    end
}
"##,
    );
    let colors = [
        [255u8, 0, 0],
        [0, 255, 0],
        [0, 0, 255],
        [255; 3],
        [0; 3],
        [128; 3],
    ];
    let filters = root.ffmpeg(&["-filters"]);
    let available = String::from_utf8_lossy(&filters).contains("libplacebo");
    for force in [false, true] {
        if force && !available {
            continue;
        }
        let mut cmd = root.app(RENDER);
        if force {
            cmd.env("LAYERCAKE_DISABLE_GPU_NV12", "1");
        } else {
            cmd.env_remove("LAYERCAKE_DISABLE_GPU_NV12");
        }
        let file = if force { "filter.mp4" } else { "direct.mp4" };
        let out = success(cmd.args([
            "--lua",
            "matrix.lua",
            "--width",
            "386",
            "--height",
            "218",
            "--fps",
            "24",
            "--duration",
            "12",
            "--frames",
            "0:11",
            "--workers",
            "1",
            "--backend",
            "vulkan",
            "--hardware-encoder",
            "h264_vulkan",
            "--video-output",
            file,
            "--profile",
        ]));
        let diag = String::from_utf8_lossy(&out.stderr);
        if force {
            assert!(
                diag.contains("layercake-gpu-conversion libplacebo"),
                "{diag}"
            )
        }
        assert!(String::from_utf8_lossy(&out.stdout).contains("GPU conversions=12"));
        device_report(out, 12);
        let decoded = root.ffmpeg(&[
            "-xerror",
            "-i",
            file,
            "-fps_mode",
            "passthrough",
            "-f",
            "rawvideo",
            "-pix_fmt",
            "rgb24",
            "-",
        ]);
        assert_eq!(decoded.len(), 12 * 386 * 218 * 3);
        for (n, frame) in decoded.chunks_exact(386 * 218 * 3).enumerate() {
            for (x, y, rgb) in [
                (385, 80, colors[n % 6]),
                (15, 15, [255; 3]),
                (385, 217, [0; 3]),
            ] {
                let offset = (386 * y + x) * 3;
                let sample = &frame[offset..offset + 3];
                assert!(
                    sample.iter().zip(rgb).all(|(&a, b)| a.abs_diff(b) < 20),
                    "{file}, frame {n}, ({x},{y}) was {sample:?}, expected {rgb:?}"
                );
            }
        }
    }
}

#[test]
#[ignore = "requires Vulkan H.264 decode, encode and the libplacebo filter"]
fn overlapping_hardware_video_has_no_cpu_round_trip() {
    let root = Workspace::new();
    root.ffmpeg(&[
        "-f",
        "lavfi",
        "-i",
        "color=c=red:s=128x64:r=10:d=0.5",
        "-f",
        "lavfi",
        "-i",
        "color=c=blue:s=128x64:r=10:d=0.5",
        "-filter_complex",
        "[0:v][1:v]concat=n=2:v=1:a=0[v]",
        "-map",
        "[v]",
        "-c:v",
        "libopenh264",
        "-pix_fmt",
        "yuv420p",
        "clip.mp4",
    ]);
    root.write("video.lua",r##"
return Layercake.composition {setup=function(scene)
    scene:rectangle {width=256,height=64,fill="#000000"}
    scene:video {src="clip.mp4",from=2,duration=12,trim_after=10,playback_rate=2,loop=true,muted=true}
    scene:video {src="clip.mp4",x=128,from=2,duration=12,trim_before=5,trim_after=10,loop=true,muted=true}
end}"##);
    let command = || {
        let mut cmd = root.app(RENDER);
        cmd.args([
            "--lua",
            "video.lua",
            "--width",
            "256",
            "--height",
            "64",
            "--fps",
            "10",
            "--duration",
            "20",
            "--backend",
            "vulkan",
            "--hardware-decoder",
            "vulkan",
            "--profile",
        ]);
        cmd
    };
    for retain in [true, false] {
        let name = if retain { "cached.mp4" } else { "uncached.mp4" };
        let mut cmd = command();
        if retain {
            cmd.env_remove("LAYERCAKE_DISABLE_VIDEO_RETENTION");
        } else {
            cmd.env("LAYERCAKE_DISABLE_VIDEO_RETENTION", "1");
        }
        let out = success(cmd.args([
            "--workers",
            "1",
            "--frames",
            "0:19",
            "--hardware-encoder",
            "h264_vulkan",
            "--video-output",
            name,
        ]));
        let frames = device_report(out, 20);
        let sum = |key: &str| {
            frames
                .iter()
                .map(|r| r[key].as_u64().unwrap_or(0))
                .sum::<u64>()
        };
        assert_eq!(sum("cpuDecodedVideoFrames"), 0);
        assert_eq!(sum("videoReadbacks"), 0);
        assert_eq!(sum("gpuVideoTextures"), 24);
        assert_eq!(sum("gpuDecodedVideoFrames"), if retain { 8 } else { 24 });
        assert_eq!(sum("gpuVideoFrameCacheHits"), if retain { 16 } else { 0 });
        let rgb = root.ffmpeg(&[
            "-xerror",
            "-i",
            name,
            "-fps_mode",
            "passthrough",
            "-pix_fmt",
            "rgb24",
            "-f",
            "rawvideo",
            "-",
        ]);
        assert_eq!(rgb.len(), 20 * 256 * 64 * 3);
        for (n, pixels) in rgb.chunks_exact(256 * 64 * 3).enumerate() {
            let sample = |x: usize| {
                let i = (32 * 256 + x) * 3;
                &pixels[i..i + 3]
            };
            let (left, right) = (sample(64), sample(192));
            if (2..14).contains(&n) {
                let expected = if (n - 2) * 2 % 10 < 5 { 0 } else { 2 };
                assert!(
                    left[expected] > 220 && right[2] > 220,
                    "frame {n}, left {left:?}, right {right:?}"
                );
            } else {
                assert!(left.iter().chain(right).all(|&byte| byte < 20), "frame {n}");
            }
        }
    }
    // Also exercise the standalone device and read back only the final still.
    success(command().args(["--frame", "2", "--output", "two.png"]));
    let still = image::open(root.path("two.png")).unwrap().to_rgb8();
    assert!(still.get_pixel(64, 32)[0] > 230 && still.get_pixel(192, 32)[2] > 230);
}

#[test]
#[ignore = "requires Vulkan H.264 decode and the libplacebo filter"]
fn display_matrix_is_applied_once_to_hardware_video() {
    let root = Workspace::new();
    root.ffmpeg(&[
        "-f","lavfi","-i",
        "color=red:size=160x96:rate=10:duration=0.2,drawbox=x=80:y=0:w=80:h=48:color=blue:t=fill,drawbox=x=0:y=48:w=80:h=48:color=lime:t=fill,drawbox=x=80:y=48:w=80:h=48:color=white:t=fill",
        "-c:v","libopenh264","-pix_fmt","yuv420p","source.mp4",
    ]);
    root.write(
        "rotated.lua",
        r#"
return Layercake.composition {setup=function(scene)
    scene:video {src="matrix.mp4",muted=true}
end}
"#,
    );
    for degrees in [0, 90, 180, 270] {
        for mirror in [false, true] {
            let angle = degrees.to_string();
            let mut options = vec!["-display_rotation", angle.as_str()];
            if mirror {
                options.push("-display_hflip");
            }
            options.extend(["-i", "source.mp4", "-c", "copy", "matrix.mp4"]);
            root.ffmpeg(&options);
            let reference = root.ffmpeg(&[
                "-i",
                "matrix.mp4",
                "-frames:v",
                "1",
                "-f",
                "rawvideo",
                "-pix_fmt",
                "rgb24",
                "-",
            ]);
            let (w, h) = if degrees % 180 == 0 {
                (160, 96)
            } else {
                (96, 160)
            };
            let out = success(root.app(RENDER).args([
                "--lua",
                "rotated.lua",
                "--width",
                &w.to_string(),
                "--height",
                &h.to_string(),
                "--fps",
                "10",
                "--duration",
                "2",
                "--backend",
                "vulkan",
                "--hardware-decoder",
                "vulkan",
                "--profile",
                "--frame",
                "0",
                "--output",
                "oriented.png",
            ]));
            let metrics: Json = String::from_utf8(out.stderr)
                .unwrap()
                .lines()
                .find_map(|s| s.strip_prefix("layercake-profile "))
                .map(|line| serde_json::from_str(line).unwrap())
                .unwrap();
            assert_eq!(metrics["gpuVideoTextures"], 1);
            assert_eq!(metrics["videoReadbacks"].as_u64().unwrap_or_default(), 0);
            let still = image::open(root.path("oriented.png")).unwrap().into_rgb8();
            assert_eq!(still.dimensions(), (w, h));
            for y in [h / 4, 3 * h / 4] {
                for x in [w / 4, 3 * w / 4] {
                    let i = ((y * w + x) * 3) as usize;
                    let expected = &reference[i..i + 3];
                    let actual = still.get_pixel(x, y).0;
                    assert!(
                        actual
                            .iter()
                            .zip(expected)
                            .all(|(&a, &b)| a.abs_diff(b) < 24),
                        "rotation={degrees}, mirror={mirror}, ({x},{y}): {actual:?} != {expected:?}"
                    );
                }
            }
        }
    }
}
