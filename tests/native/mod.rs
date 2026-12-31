//! Exercise the installed process boundaries with real files and pipes.
//! Only the independent reference decoders and fixture builders use PATH.
use serde_json::Value as Json;
use std::{
    fs,
    path::{Path, PathBuf},
    process::{Command, Output},
};

const RENDER: &str = env!("CARGO_BIN_EXE_layercake-render");
const ANALYZE: &str = env!("CARGO_BIN_EXE_layercake-analyze-audio");
const HOST: &str = env!("CARGO_BIN_EXE_layercake-lua-host");
const WORKER: &str = env!("CARGO_BIN_EXE_layercake-render-worker");

mod audio;
mod export;

struct Workspace(tempfile::TempDir);
impl Workspace {
    fn new() -> Self {
        Self(tempfile::tempdir().unwrap())
    }
    fn path(&self, file: &str) -> PathBuf {
        self.0.path().join(file)
    }
    fn write(&self, file: &str, contents: impl AsRef<[u8]>) {
        fs::write(self.path(file), contents).unwrap()
    }
    fn read(&self, file: &str) -> Vec<u8> {
        fs::read(self.path(file)).unwrap()
    }
    fn app(&self, exe: &str) -> Command {
        // CMake stages the executables next to their runtime DLLs. Direct
        // Cargo runs still refer to the artifacts from this test build.
        let program = Path::new(exe);
        let program = std::env::var_os("LAYERCAKE_TEST_BIN")
            .map(|dir| PathBuf::from(dir).join(program.file_name().unwrap()))
            .unwrap_or_else(|| program.to_owned());
        let mut cmd = Command::new(program);
        // Installed executables must run without ffmpeg or other helper
        // programs. Retain the Windows runtime DLL search path.
        if !cfg!(windows) {
            cmd.env("PATH", self.0.path());
        }
        cmd.current_dir(self.0.path());
        cmd
    }
    fn ffmpeg(&self, args: &[&str]) -> Vec<u8> {
        success(
            Command::new("ffmpeg")
                .current_dir(self.0.path())
                .args(["-v", "error", "-nostdin", "-y", "-threads", "1"])
                .args(args),
        )
        .stdout
    }
    fn probe(&self, file: &str) -> Json {
        let bytes = success(Command::new("ffprobe").current_dir(self.0.path()).args([
            "-v",
            "error",
            "-show_streams",
            "-show_format",
            "-of",
            "json",
            file,
        ]))
        .stdout;
        serde_json::from_slice(&bytes).unwrap()
    }
    fn command(&self) -> Command {
        let mut cmd = self.app(RENDER);
        cmd.args([
            "--lua",
            "demo.lua",
            "--width",
            "64",
            "--height",
            "64",
            "--fps",
            "10",
            "--duration",
            "10",
            "--backend",
            "software",
            "--hardware-encoder",
            "none",
        ]);
        cmd
    }
    fn tone(&self, duration: &str) {
        self.ffmpeg(&[
            "-f",
            "lavfi",
            "-i",
            &format!("sine=frequency=440:sample_rate=48000:duration={duration}"),
            "tone.wav",
        ]);
    }
    fn demo() -> Self {
        let root = Self::new();
        root.tone("1");
        root.write(
            "demo.lua",
            r##"
return Layercake.composition {
    audio={{src="tone.wav",duration=10,fade_in=5,fade_out=3}},
    setup=function(scene)
        local r=scene:rectangle{x=16,y=16,width=32,height=32,fill="#ff4000",opacity=0.5}
        return function(ctx) r:set{x=16+ctx.frame} end
    end
}
"##,
        );
        root
    }
}
fn success(cmd: &mut Command) -> Output {
    let result = cmd.output().unwrap_or_else(|e| panic!("{cmd:?}: {e}"));
    assert!(
        result.status.success(),
        "{cmd:?}\n{}\n{}",
        String::from_utf8_lossy(&result.stdout),
        String::from_utf8_lossy(&result.stderr)
    );
    result
}
fn failure(cmd: &mut Command) -> String {
    let result = cmd.output().unwrap();
    assert!(!result.status.success(), "{cmd:?} unexpectedly succeeded");
    format!(
        "{}{}",
        String::from_utf8_lossy(&result.stdout),
        String::from_utf8_lossy(&result.stderr)
    )
}
fn fixtures() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../tests/fixtures")
        .canonicalize()
        .unwrap()
}
#[test]
fn help_exposes_the_public_options() {
    let root = Workspace::new();
    for (binary, options) in [
        (
            RENDER,
            &[
                "--lua",
                "--frame",
                "--frames-dir",
                "--audio-output",
                "--video-output",
                "--hardware-encoder",
            ][..],
        ),
        (
            ANALYZE,
            &["--sample-rate", "--cache-dir", "--fft-size", "--output"][..],
        ),
    ] {
        let result = success(root.app(binary).arg("--help-all"));
        let text = String::from_utf8_lossy(&result.stdout);
        for arg in options {
            assert!(text.contains(arg), "missing {arg} in {text}")
        }
    }
}

mod data;
mod gpu;
mod preview;
mod readback;
