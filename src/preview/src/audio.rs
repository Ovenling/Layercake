use crate::{
    backend::{Options, Process, binary, command},
    playback::Player,
};
use serde_json::Value;
use std::{io, process::Stdio};
use tempfile::TempDir;

pub struct Audio {
    mixer: Option<Process>,
    player: Option<Player>,
    ready: bool,
    analysis: Option<Process>,
    directory: TempDir,
    pub cues: Value,
}

impl Audio {
    pub fn prepare(opts: &Options) -> io::Result<Self> {
        let directory = tempfile::tempdir()?;
        let mixer = Process(
            opts.host()
                .args([
                    "--no-watch",
                    "--audio-start",
                    "0",
                    "--audio-end",
                    &(opts.duration - 1).to_string(),
                    "--audio-output",
                ])
                .arg(directory.path().join("preview.wav"))
                .stdout(Stdio::piped())
                .spawn()?,
        );
        Ok(Self {
            mixer: Some(mixer),
            player: None,
            ready: false,
            analysis: None,
            directory,
            cues: Value::Null,
        })
    }
    pub fn pending(&self) -> bool {
        self.mixer.is_some() || self.analysis.is_some()
    }
    pub fn poll(&mut self, opts: &Options, playing: bool) -> io::Result<()> {
        if let Some(mix) = &mut self.mixer
            && let Some(status) = mix.0.try_wait()?
        {
            let mut mix = self.mixer.take().unwrap();
            if !status.success() {
                let message: Value =
                    serde_json::from_reader(mix.0.stdout.take().unwrap()).unwrap_or_default();
                return Err(io::Error::other(
                    message["message"].as_str().unwrap_or("Audio mix failed"),
                ));
            }
            let wav = self.directory.path().join("preview.wav");
            if wav.is_file() {
                self.ready = true;
                self.analysis = Some(Process(
                    command(binary("analyze-audio"))
                        .arg(wav)
                        .arg("--output")
                        .arg(self.directory.path().join("analysis.json"))
                        .args(["--fps", &opts.fps.max(60).to_string(), "--cache-dir"])
                        .arg(self.directory.path())
                        .stdout(Stdio::null())
                        .spawn()?,
                ));
                self.sync(opts, playing)?;
            }
        }
        if let Some(job) = &mut self.analysis
            && let Some(status) = job.0.try_wait()?
        {
            self.analysis = None;
            if status.success() {
                let data: Value = serde_json::from_slice(&std::fs::read(
                    self.directory.path().join("analysis.json"),
                )?)?;
                self.cues = data["cueSuggestions"].clone();
            }
        }
        Ok(())
    }
    pub fn sync(&mut self, opts: &Options, playing: bool) -> io::Result<()> {
        if self.ready && playing && self.player.is_none() {
            self.player = Some(Player::mix(&self.directory.path().join("preview.wav"))?);
        }
        if let Some(player) = &self.player {
            player.control(playing, Some((opts.frame, opts.fps)))?;
        }
        Ok(())
    }

    pub fn playback_error(&mut self) -> Option<String> {
        let error = self.player.as_ref()?.take_error()?;
        self.player = None;
        Some(error)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::{
        fs,
        path::Path,
        time::{Duration, Instant},
    };

    #[test]
    #[ignore = "requires Layercake backend executables and ffmpeg"]
    fn sound_effects_match_export_at_24_bits() {
        let dir = tempfile::tempdir().unwrap();
        let composition = dir.path().join("Sounds.motion.lua");
        fs::write(
            &composition,
            r#"return Layercake.composition {
            fps=60, setup=function(scene)
                scene.sfx:notification{.02}:modem{.06,volume=.25}:whoosh{.1}
                    :key_press{.35,variant='linear'}:key_press{.5,variant='light'}
                    :click{.6}:key_press{.75}
                scene:text{text='Native sound'}
            end
        }"#,
        )
        .unwrap();
        let opts = Options::parse(
            [
                composition.to_string_lossy().into_owned(),
                "--backend=software".into(),
                "--width=384".into(),
                "--height=216".into(),
                "--duration=60".into(),
                "--fps=60".into(),
            ]
            .into_iter(),
        )
        .unwrap()
        .unwrap();
        let mut audio = Audio::prepare(&opts).unwrap();
        let start = Instant::now();
        while audio.pending() {
            audio.poll(&opts, false).unwrap();
            assert!(start.elapsed() < Duration::from_secs(30));
            std::thread::sleep(Duration::from_millis(5));
        }
        assert!(audio.ready && audio.cues.is_array() && audio.player.is_none());
        let preview = audio.directory.path().join("preview.wav");
        let export = dir.path().join("export.wav");
        let job = command(&opts.renderer)
            .arg("--lua")
            .arg(composition)
            .args([
                "--backend",
                "software",
                "--width",
                "384",
                "--height",
                "216",
                "--duration",
                "60",
                "--fps",
                "60",
                "--frames",
                "0:59",
                "--audio-output",
            ])
            .arg(&export)
            .output()
            .unwrap();
        assert!(
            job.status.success(),
            "{}",
            String::from_utf8_lossy(&job.stderr)
        );
        let pcm = |path: &Path| {
            let output = command("ffmpeg")
                .args(["-v", "error", "-i"])
                .arg(path)
                .args(["-f", "s24le", "-"])
                .output()
                .unwrap();
            assert!(
                output.status.success(),
                "{}",
                String::from_utf8_lossy(&output.stderr)
            );
            output.stdout
        };
        let samples = pcm(&preview);
        assert_eq!(samples.len(), 48_000 * 2 * 3);
        assert!(samples.iter().any(|s| *s != 0));
        assert!(
            samples == pcm(&export),
            "Preview and export sound effect samples differ"
        );
    }
}
