//! Exercise deferred device-to-host transfers separately from Vulkan Video.
use super::*;

fn check(backend: &str, temporal: bool) {
    let dir = Workspace::new();
    dir.write(
        "motion.lua",
        r##"
return Layercake.composition {
    width=212,height=108,fps=30,duration_in_frames=14,
    stillRanges={{from=3,to=5},{from=9,to=10}},
    setup=function(scene)
        scene:rectangle{width=212,height=108,fill="#193048"}
        local m=scene:rectangle{x=0,y=17,width=18,height=60,fill="#fac231"}
        local t=scene:text{x=70,y=30,width=130,height=50,text="Hello",font_size=22}
        return function(c)
            m:set{x=5+c.frame*13, rotation=3*c.frame}
            t:set{text="Frame "..tostring(math.floor(c.frame)),opacity=c.frame%4==0 and 0 or 1}
        end
    end
}
"##,
    );
    let mut distinct = std::collections::HashSet::new();
    for depth in [1, 3] {
        let folder = format!("depth-{depth}");
        let mut cmd = dir.app(RENDER);
        cmd.args([
            "--backend",
            backend,
            "--lua",
            "motion.lua",
            "--width",
            "212",
            "--height",
            "108",
            "--frames",
            "1:12",
            "--fps",
            "30",
            "--duration",
            "14",
            "--workers",
            "2",
            "--frames-dir",
            &folder,
            "--hardware-encoder",
            "none",
            "--profile",
            "--readback-depth",
            &depth.to_string(),
        ]);
        if temporal {
            cmd.args(["--motion-blur-samples", "3", "--motion-blur-scope", "all"]);
        } else {
            cmd.args([
                "--video-output",
                &format!("{folder}.mp4"),
                "--constant-frame-rate",
            ]);
        }
        let result = success(&mut cmd);
        let err = String::from_utf8(result.stderr).unwrap();
        let process: Json = err
            .lines()
            .find_map(|s| s.strip_prefix("layercake-process-profile "))
            .map(|s| serde_json::from_str(s).unwrap())
            .unwrap();
        assert_eq!(process["peakReadbacks"], if depth == 1 { 0 } else { depth });
        let frames = err
            .lines()
            .filter_map(|s| s.strip_prefix("layercake-profile "))
            .map(|s| serde_json::from_str::<Json>(s).unwrap())
            .collect::<Vec<_>>();
        let expected = if temporal { 12 } else { 9 };
        assert_eq!(frames.len(), expected);
        assert_eq!(frames[0]["frame"], 1);
        assert_eq!(frames.last().unwrap()["frame"], 12);
        if depth > 1 {
            for (i, r) in frames.iter().enumerate() {
                assert_eq!(r["pendingReadbacks"], (i + 1).min(depth));
                // One completed transfer per distinct rendered image. Held
                // frames and shutter samples must not inflate this total.
                assert_eq!(r["textureReadbacks"], i + 1);
                assert_eq!(r["gpuAccumulatedSamples"], if temporal { 3 } else { 0 });
                assert!(r["gpuSubmitMs"].is_number() && r["readbackMs"].is_number());
            }
        }
        for n in 1..=12 {
            let name = format!("frame-{n:06}.png");
            let rgba = dir.read(&format!("{folder}/{name}"));
            if depth == 1 {
                distinct.insert(rgba);
            } else {
                assert!(
                    rgba == dir.read(&format!("depth-1/{name}")),
                    "{backend} frame {n} changed"
                );
            }
        }
        assert_eq!(distinct.len(), expected);
        if !temporal {
            let decoded = dir.ffmpeg(&[
                "-xerror",
                "-i",
                &format!("{folder}.mp4"),
                "-f",
                "rawvideo",
                "-pix_fmt",
                "rgb24",
                "-",
            ]);
            assert_eq!(decoded.len(), 12 * 212 * 108 * 3);
        }
    }
}

#[test]
#[ignore = "requires a Vulkan device"]
fn vulkan_preserves_frame_order_and_holds() {
    check("vulkan", false);
    check("vulkan", true);
}
#[test]
#[ignore = "requires a desktop OpenGL device"]
fn opengl_preserves_frame_order_and_holds() {
    check("opengl", false);
    check("opengl", true);
}

#[test]
#[ignore = "requires a Vulkan device"]
fn resolved_shutter_matches_a_readback_per_sample() {
    let root = Workspace::new();
    root.write(
        "shutter.lua",
        r##"
return Layercake.composition {
    stillRanges={{from=0,to=3}},
    setup=function(scene)
        scene:rectangle{width=192,height=96,fill="#303030"}
        local bar=scene:rectangle{width=32,height=64,y=16,fill="#ffffff"}
        return function(ctx) bar:set{x=20+ctx.frame*40} end
    end
}
"##,
    );
    for samples in [2, 8, 64] {
        for (folder, cpu) in [("resolved", false), ("samples", true)] {
            let mut cmd = root.app(RENDER);
            let disable = "LAYERCAKE_DISABLE_GPU_TEMPORAL_READBACK";
            if cpu {
                cmd.env(disable, "1");
            } else {
                cmd.env_remove(disable);
            }
            let out = success(cmd.args([
                "--lua",
                "shutter.lua",
                "--width",
                "192",
                "--height",
                "96",
                "--backend",
                "vulkan",
                "--workers",
                "1",
                "--duration",
                "4",
                "--frames",
                "0:3",
                "--frames-dir",
                &format!("{folder}-{samples}"),
                "--motion-blur-samples",
                &samples.to_string(),
                "--shutter-angle",
                "360",
                "--readback-depth",
                "3",
                "--profile",
            ]));
            let profiles = String::from_utf8(out.stderr).unwrap();
            let mut frames = profiles
                .lines()
                .filter_map(|s| s.strip_prefix("layercake-profile "))
                .map(|s| serde_json::from_str::<Json>(s).unwrap());
            for n in 0..4 {
                // A shutter crosses the boundaries of a declared hold. It
                // needs a fresh image even on the first and last frames.
                let frame = frames.next().unwrap();
                assert_eq!(frame["frame"], n);
                assert_eq!(
                    frame["gpuAccumulatedSamples"],
                    if cpu { 0 } else { samples }
                );
                assert_eq!(
                    frame["textureReadbacks"],
                    (n + 1) * if cpu { samples } else { 1 }
                );
            }
            assert!(frames.next().is_none());
        }
        for n in 0..4 {
            let load = |folder: &str| {
                image::open(root.path(&format!("{folder}-{samples}/frame-{n:06}.png")))
                    .unwrap()
                    .to_rgb8()
            };
            let reference = load("samples");
            let result = load("resolved");
            assert_eq!(result.dimensions(), (192, 96));
            assert_eq!(reference.dimensions(), result.dimensions());
            assert_eq!(result.get_pixel(180, 12).0, [48; 3]);
            // Both two-sample positions cover the center. A denser shutter
            // also samples the brief gaps at the extremes of the motion.
            let center = result.get_pixel(36 + n * 40, 48)[0];
            if samples == 2 {
                assert_eq!(center, 255);
            } else {
                assert!((210..255).contains(&center), "frame {n}, center {center}");
            }
            let error: usize = result
                .as_raw()
                .iter()
                .zip(reference.as_raw())
                .map(|(a, b)| a.abs_diff(*b) as usize)
                .sum();
            assert!(error < result.len(), "frame {n}, {samples} samples");
        }
    }
}
