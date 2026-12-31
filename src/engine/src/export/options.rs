use std::fmt::{self, Display};
use std::path::Path;
use std::str::FromStr;

pub const SCALES: [u32; 5] = [25, 50, 100, 200, 400];

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Fps {
    pub num: i32,
    pub den: i32,
}
impl FromStr for Fps {
    type Err = String;
    fn from_str(value: &str) -> Result<Self, String> {
        const ERROR: &str = "--fps must be a positive integer or rational numerator/denominator.";
        let (a, b) = value.split_once('/').unwrap_or((value, "1"));
        let part = |v: &str| v.trim().parse::<i32>().ok().filter(|&n| n > 0).ok_or(ERROR);
        let (num, den) = (part(a)?, part(b)?);
        let (mut a, mut b) = (num, den);
        while b != 0 {
            (a, b) = (b, a % b);
        }
        Ok(Self {
            num: num / a,
            den: den / a,
        })
    }
}
impl Display for Fps {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}", self.num)?;
        if self.den != 1 {
            write!(f, "/{}", self.den)?;
        }
        Ok(())
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Codec {
    H264,
    Vp9,
    H265,
    ProRes,
    Gif,
}
impl FromStr for Codec {
    type Err = String;
    fn from_str(s: &str) -> Result<Self, String> {
        match s.trim().to_ascii_lowercase().as_str() {
            "h264" => Ok(Self::H264),
            "h265" => Ok(Self::H265),
            "vp9" => Ok(Self::Vp9),
            "prores" => Ok(Self::ProRes),
            "gif" => Ok(Self::Gif),
            _ => Err("--codec must be h264, h265, vp9, prores, or gif.".into()),
        }
    }
}
impl Codec {
    pub fn name(self) -> &'static str {
        match self {
            Self::H264 => "h264",
            Self::H265 => "h265",
            Self::Vp9 => "vp9",
            Self::ProRes => "prores",
            Self::Gif => "gif",
        }
    }
    pub fn supports_bitrate(self) -> bool {
        matches!(self, Self::H264 | Self::H265 | Self::Vp9)
    }
    pub fn supports_alpha(self) -> bool {
        matches!(self, Self::Vp9 | Self::ProRes | Self::Gif)
    }
    pub fn containers(self) -> &'static [&'static str] {
        match self {
            Self::H264 | Self::H265 => &["mp4", "mov", "mkv"],
            Self::Vp9 => &["webm", "mkv"],
            Self::ProRes => &["mov"],
            Self::Gif => &["gif"],
        }
    }
    pub fn validate(self, path: &Path, alpha: bool) -> Result<(), String> {
        let extension = path.extension().unwrap_or_default().to_string_lossy();
        if !self
            .containers()
            .iter()
            .any(|s| extension.eq_ignore_ascii_case(s))
        {
            return Err(format!(
                "Selected codec requires one of these extensions: {}",
                self.containers().join(", ")
            ));
        }
        if alpha && !self.supports_alpha() {
            return Err(
                "Transparent export requires VP9, ProRes 4444, or GIF (binary transparency)."
                    .into(),
            );
        }
        Ok(())
    }
}

/// Parse decimal SI suffixes without going through floating point.
pub fn parse_bitrate(value: &str) -> Result<i32, String> {
    const BAD: &str = "--video-bitrate must be 1000 to 1000000000 bits/s (e.g. 2500k or 2.5M).";
    let v = value.trim();
    let (number, places) = match v.as_bytes().last() {
        Some(b'k' | b'K') => (&v[..v.len() - 1], 3),
        Some(b'm' | b'M') => (&v[..v.len() - 1], 6),
        _ => (v, 0),
    };
    let (integer, fraction) = match number.split_once('.') {
        Some((_, "")) => return Err(BAD.into()),
        Some(pair) => pair,
        None => (number, ""),
    };
    if integer.is_empty()
        || fraction.len() > places
        || !integer
            .bytes()
            .chain(fraction.bytes())
            .all(|c| c.is_ascii_digit())
    {
        return Err(BAD.into());
    }
    format!("{integer}{fraction:0<places$}")
        .parse::<i32>()
        .ok()
        .filter(|b| (1_000..=1_000_000_000).contains(b))
        .ok_or_else(|| BAD.into())
}

pub fn pixel_size(width: u32, height: u32, scale: u32) -> Result<(u32, u32), String> {
    if !SCALES.contains(&scale) {
        return Err("--render-scale must be 25, 50, 100, 200, or 400.".into());
    }
    let scaled = |n: u32| ((n as u64 * scale as u64 + 50) / 100).max(1);
    let (w, h) = (scaled(width), scaled(height));
    if width == 0 || height == 0 || w > i32::MAX as u64 / 4 / h {
        return Err("Scaled output exceeds the supported frame buffer size.".into());
    }
    Ok((w as u32, h as u32))
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Output {
    Still(String),
    Frames,
    Video(String),
    Audio(String),
}
#[derive(Debug, Clone)]
pub struct Request {
    pub width: u32,
    pub height: u32,
    pub fps: Fps,
    pub duration: Option<u32>,
    pub scale: u32,
    pub backend: String,
    pub lua: Option<String>,
    pub props: Option<String>,
    pub first: i64,
    pub last: Option<i64>,
    pub output: Output,
    pub directory: Option<String>,
    pub workers: Option<u32>,
    pub readback: u32,
    pub profile: bool,
    pub codec: Codec,
    pub bitrate: Option<i32>,
    pub transparent: bool,
    pub cfr: bool,
    pub encoder: String,
    pub decoder: String,
    pub samples: Option<u32>,
    pub shutter: f64,
    pub selected: bool,
    pub audio: Option<String>,
    pub font: Option<String>,
    pub manifest: Option<String>,
    pub images: Vec<String>,
    pub videos: Vec<String>,
    pub shaders: Vec<String>,
}
impl Default for Request {
    fn default() -> Self {
        Self {
            width: 1920,
            height: 1080,
            fps: Fps { num: 60, den: 1 },
            duration: None,
            scale: 100,
            backend: "vulkan".into(),
            lua: None,
            props: None,
            first: 0,
            last: None,
            output: Output::Still("frame.png".into()),
            directory: None,
            workers: None,
            readback: 0,
            profile: false,
            codec: Codec::H264,
            bitrate: None,
            transparent: false,
            cfr: false,
            encoder: "auto".into(),
            decoder: "none".into(),
            samples: None,
            shutter: 180.,
            selected: false,
            audio: None,
            font: None,
            manifest: None,
            images: Vec::new(),
            videos: Vec::new(),
            shaders: Vec::new(),
        }
    }
}

/// Keep command-line syntax failures (status 1) distinct from invalid
/// render settings (status 2). Help only has meaning in option position.
#[derive(Debug, PartialEq, Eq)]
pub enum ParseError {
    Help { all: bool },
    Rejected(String),
    Usage(String),
}
impl From<String> for ParseError {
    fn from(message: String) -> Self {
        Self::Usage(message)
    }
}
impl From<&str> for ParseError {
    fn from(message: &str) -> Self {
        Self::Usage(message.into())
    }
}

impl Request {
    pub fn parse(args: &[String], default_backend: &str) -> Result<Self, ParseError> {
        Self::parse_with_backend(args, || default_backend)
    }

    pub(super) fn parse_with_backend<'a>(
        args: &[String],
        default_backend: impl FnOnce() -> &'a str,
    ) -> Result<Self, ParseError> {
        let mut r = Self::default();
        // On Windows the default requires creating a Vulkan device. Resolve
        // it after parsing so even a broken driver cannot block --help or
        // an explicitly selected backend.
        let mut backend = None;
        let mut iter = args.iter();
        let (mut frame, mut range, mut video, mut audio, mut rate) = (0i64, None, None, None, None);
        let mut explicit_workers = false;
        while let Some(arg) = iter.next() {
            let (key, inline) = if arg.len() > 2 && (arg.starts_with("-o") || arg.starts_with("-f"))
            {
                (
                    &arg[..2],
                    Some(arg[2..].strip_prefix('=').unwrap_or(&arg[2..])),
                )
            } else {
                arg.split_once('=')
                    .map_or((arg.as_str(), None), |(k, v)| (k, Some(v)))
            };
            let mut val = || {
                inline
                    .or_else(|| iter.next().map(String::as_str))
                    .ok_or_else(|| ParseError::Rejected(format!("Missing value after '{key}'.")))
            };
            let positive = |v: &str| {
                v.trim()
                    .parse::<i32>()
                    .ok()
                    .filter(|&n| n > 0)
                    .map(|n| n as u32)
                    .ok_or_else(|| {
                        format!(
                            "{} must be a positive integer.",
                            key.trim_start_matches('-')
                        )
                    })
            };
            let flag = || {
                if inline.is_none() {
                    Ok(true)
                } else {
                    Err(ParseError::Rejected(format!(
                        "Unexpected value for '{key}'."
                    )))
                }
            };
            match key {
                "-h" | "--help" | "--help-all" if inline.is_none() => {
                    return Err(ParseError::Help {
                        all: key == "--help-all",
                    });
                }
                "-f" | "--frame" => {
                    frame = val()?
                        .trim()
                        .parse()
                        .ok()
                        .filter(|n| *n >= 0)
                        .ok_or("--frame must be a non-negative integer.")?
                }
                "--frames" => range = Some(val()?),
                "-o" | "--output" => r.output = Output::Still(val()?.into()),
                "--width" => r.width = positive(val()?)?,
                "--height" => r.height = positive(val()?)?,
                "--duration" => r.duration = Some(positive(val()?)?),
                "--fps" => r.fps = val()?.parse()?,
                "--render-scale" => r.scale = val()?.trim().parse().unwrap_or(0),
                "--frames-dir" => r.directory = Some(val()?.into()),
                "--lua" => r.lua = Some(val()?.into()),
                "--props" => r.props = Some(val()?.into()),
                "--profile" => r.profile = flag()?,
                "--video-output" => video = Some(val()?.into()),
                "--audio-output" => audio = Some(val()?.into()),
                "--audio" => r.audio = Some(val()?.into()),
                "--codec" => r.codec = val()?.parse()?,
                "--video-bitrate" => rate = Some(val()?),
                "--encoder" => {
                    if !val()?.trim().eq_ignore_ascii_case("native") {
                        return Err("--encoder must be native.".into());
                    }
                }
                "--hardware-encoder" => r.encoder = val()?.trim().to_ascii_lowercase(),
                "--hardware-decoder" => r.decoder = val()?.trim().to_ascii_lowercase(),
                "--backend" => backend = Some(val()?.trim().to_ascii_lowercase()),
                "--transparent" => r.transparent = flag()?,
                "--constant-frame-rate" => r.cfr = flag()?,
                "--readback-depth" => {
                    r.readback = val()?
                        .trim()
                        .parse()
                        .ok()
                        .filter(|&v| v <= 64)
                        .ok_or("--readback-depth must be an integer from 0 through 64.")?
                }
                "--workers" => {
                    let value = val()?.trim();
                    explicit_workers = true;
                    r.workers =
                        if value.eq_ignore_ascii_case("auto") {
                            None
                        } else {
                            Some(
                                value.parse().ok().filter(|n| (1..=64).contains(n)).ok_or(
                                    "--workers must be auto or an integer from 1 through 64.",
                                )?,
                            )
                        };
                }
                "--font" => r.font = Some(val()?.into()),
                "--image" => r.images.push(val()?.into()),
                "--video-resource" => r.videos.push(val()?.into()),
                "--shader" => r.shaders.push(val()?.into()),
                "--resource-manifest" => r.manifest = Some(val()?.into()),
                "--motion-blur-samples" => r.samples = Some(val()?.trim().parse().unwrap_or(0)),
                "--shutter-angle" => r.shutter = val()?.trim().parse().unwrap_or(f64::NAN),
                "--motion-blur-scope" => {
                    r.selected = match val()? {
                        "selected" => true,
                        "all" => false,
                        _ => return Err("--motion-blur-scope must be all or selected.".into()),
                    }
                }
                _ => {
                    return Err(ParseError::Rejected(format!(
                        "Unknown option '{}'.",
                        key.trim_start_matches('-')
                    )));
                }
            }
        }
        if let Some(frames) = range {
            if frames != "all" {
                let (a, b) = frames
                    .split_once(':')
                    .filter(|(_, b)| !b.contains(':'))
                    .ok_or("Frame range must use start:end.")?;
                let bad = "Frame range must be non-negative and ordered.";
                r.first = a.trim().parse().ok().filter(|n| *n >= 0).ok_or(bad)?;
                r.last = Some(
                    b.trim()
                        .parse()
                        .ok()
                        .filter(|&n| n >= r.first && n < i64::MAX)
                        .ok_or(bad)?,
                );
            }
            r.output = Output::Frames;
        } else {
            r.first = frame;
            r.last = Some(frame);
        }
        if let Some(path) = audio {
            if range.is_none() || video.is_some() || r.directory.is_some() || r.transparent {
                return Err("--audio-output requires --frames and cannot be combined with --video-output, --frames-dir, or --transparent.".into());
            }
            super::audio_format(Path::new(&path)).map_err(|e| ParseError::Rejected(e.into()))?;
            r.output = Output::Audio(path);
        }
        if let Some(path) = video {
            if range.is_none() {
                return Err(if r.encoder == "h264_vulkan" {
                    "h264_vulkan requires --frames and --video-output."
                } else {
                    "--video-output requires --frames."
                }
                .into());
            }
            r.output = Output::Video(path);
        }
        if explicit_workers && range.is_none() {
            return Err("--workers requires --frames.".into());
        }
        if let Some(value) = rate {
            if !r.codec.supports_bitrate() || !matches!(r.output, Output::Video(_)) {
                return Err(
                    "--video-bitrate requires --video-output with H.264, H.265 or VP9.".into(),
                );
            }
            r.bitrate = Some(parse_bitrate(value)?);
        }
        r.backend = backend.unwrap_or_else(|| default_backend().to_owned());
        r.validate()?;
        Ok(r)
    }

    pub fn validate(&self) -> Result<(), String> {
        if self.duration == Some(0) || self.duration.is_some_and(|n| n > i32::MAX as u32) {
            return Err("duration must be a positive integer.".into());
        }
        if self.fps.num <= 0 || self.fps.den <= 0 {
            return Err("Invalid frame rate.".into());
        }
        pixel_size(self.width, self.height, self.scale)?;
        if !matches!(
            self.backend.as_str(),
            "egl" | "vulkan" | "opengl" | "software"
        ) {
            return Err("--backend must be egl, vulkan, opengl, or software.".into());
        }
        if !(1..=64).contains(&self.samples.unwrap_or(1)) || !(0.0..=360.).contains(&self.shutter) {
            return Err(
                "Motion blur requires 1-64 samples and a shutter angle from 0 to 360 degrees."
                    .into(),
            );
        }
        if self.decoder != "none" && !(self.decoder == "vulkan" && self.backend == "vulkan") {
            return Err(
                "--hardware-decoder must be none or vulkan; vulkan requires --backend vulkan."
                    .into(),
            );
        }
        if self.encoder == "h264_vulkan" {
            if self.codec != Codec::H264 {
                return Err("h264_vulkan requires --codec h264.".into());
            }
            if !matches!(self.output, Output::Video(_)) {
                return Err("h264_vulkan requires --frames and --video-output.".into());
            }
        }
        if let Output::Video(path) = &self.output {
            self.codec.validate(Path::new(path), self.transparent)?;
            if self.codec == Codec::Gif && self.encoder != "auto" && self.encoder != "none" {
                return Err("GIF uses software palette encoding.".into());
            }
        }
        if self.profile && self.lua.is_none() {
            return Err("--profile currently requires --lua.".into());
        }
        if let Some(path) = &self.lua {
            if !path.ends_with(".lua") || !Path::new(path).is_file() {
                return Err("--lua must name an existing .lua file.".into());
            }
            if self.last.unwrap_or(self.first) > i32::MAX as i64 {
                return Err("Lua frame numbers must fit in a 32-bit signed integer.".into());
            }
        }
        if self.first < 0
            || self
                .last
                .is_some_and(|end| end < self.first || end == i64::MAX)
        {
            return Err("Frame range must be non-negative and ordered.".into());
        }
        if self
            .bitrate
            .is_some_and(|n| !self.codec.supports_bitrate() || !(1000..=1_000_000_000).contains(&n))
        {
            return Err("Invalid video bitrate.".into());
        }
        if self.workers.is_some_and(|w| !(1..=64).contains(&w)) {
            return Err("Invalid worker count.".into());
        }
        Ok(())
    }

    /// Canonical argument vector for Preview and command-line exports.
    /// Values are separate OS arguments, including paths with spaces.
    pub fn arguments(&self) -> Vec<String> {
        let mut args = Vec::new();
        let mut put = |name: &str, value: String| {
            args.push(name.into());
            args.push(value);
        };
        put("--width", self.width.to_string());
        put("--height", self.height.to_string());
        put("--fps", self.fps.to_string());
        put("--backend", self.backend.clone());
        if let Some(n) = self.duration {
            put("--duration", n.to_string());
        }
        if let Output::Still(path) = &self.output {
            put("--frame", self.first.to_string());
            put("--output", path.clone());
        } else {
            put(
                "--frames",
                self.last
                    .map_or_else(|| "all".into(), |end| format!("{}:{end}", self.first)),
            );
            put(
                "--workers",
                self.workers
                    .map_or_else(|| "auto".into(), |n| n.to_string()),
            );
            if let Output::Audio(p) = &self.output {
                put("--audio-output", p.clone());
            }
            if let Output::Video(p) = &self.output {
                put("--video-output", p.clone());
            }
            if let Some(n) = self.bitrate {
                put("--video-bitrate", n.to_string());
            }
        }
        put("--render-scale", self.scale.to_string());
        put("--codec", self.codec.name().into());
        put("--hardware-encoder", self.encoder.clone());
        put("--hardware-decoder", self.decoder.clone());
        put("--readback-depth", self.readback.to_string());
        if let Some(n) = self.samples {
            put("--motion-blur-samples", n.to_string());
        }
        put("--shutter-angle", self.shutter.to_string());
        if self.selected {
            put("--motion-blur-scope", "selected".into());
        }
        for (key, path) in [
            ("--lua", &self.lua),
            ("--props", &self.props),
            ("--frames-dir", &self.directory),
            ("--resource-manifest", &self.manifest),
            ("--audio", &self.audio),
            ("--font", &self.font),
        ] {
            if let Some(p) = path {
                put(key, p.clone());
            }
        }
        for (key, paths) in [
            ("--image", &self.images),
            ("--video-resource", &self.videos),
            ("--shader", &self.shaders),
        ] {
            for path in paths {
                put(key, path.clone());
            }
        }
        if self.profile {
            args.push("--profile".into());
        }
        if self.transparent {
            args.push("--transparent".into());
        }
        if self.cfr {
            args.push("--constant-frame-rate".into());
        }
        args
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn parse(args: &[&str]) -> Result<Request, ParseError> {
        Request::parse(
            &args.iter().map(|s| s.to_string()).collect::<Vec<_>>(),
            "vulkan",
        )
    }
    #[test]
    fn backend_detection_only_runs_when_needed() {
        let never = || -> &'static str { panic!("unexpected device probe") };
        for args in [
            vec!["--backend".into(), "software".into()],
            vec!["--backend=software".into()],
        ] {
            let r = Request::parse_with_backend(&args, never).unwrap();
            assert_eq!(r.backend, "software");
        }
        assert!(matches!(
            Request::parse_with_backend(&["--help".into()], never),
            Err(ParseError::Help { .. })
        ));
        assert!(Request::parse_with_backend(&["--backend=".into()], never).is_err());
        // An asset name that looks like an option must not disable detection.
        let args = ["--image".into(), "--backend".into()];
        let r = Request::parse_with_backend(&args, || "software").unwrap();
        assert_eq!(r.backend, "software");
        assert_eq!(r.images, ["--backend"]);
    }

    #[test]
    fn cli_syntax_and_literal_values() {
        for args in [&["-f2", "-oexample.png"], &["-f=2", "-o=example.png"]] {
            let request = parse(args).unwrap();
            assert_eq!(request.first, 2);
            assert_eq!(request.output, Output::Still("example.png".into()));
        }
        assert_eq!(parse(&["--image", "--help"]).unwrap().images, ["--help"]);
        assert!(matches!(
            parse(&["--help"]),
            Err(ParseError::Help { all: false })
        ));
        assert!(matches!(
            parse(&["--help-all"]),
            Err(ParseError::Help { all: true })
        ));
        assert!(matches!(parse(&["--foo"]), Err(ParseError::Rejected(_))));
        assert!(matches!(parse(&["--fps"]), Err(ParseError::Rejected(_))));
        assert!(matches!(parse(&["--fps", "0"]), Err(ParseError::Usage(_))));
    }
    #[test]
    fn rates() {
        for (v, n) in [
            ("1k", 1000),
            ("2.675M", 2675000),
            ("1000M", 1_000_000_000),
            ("0.001M", 1000),
            ("0016000", 16000),
        ] {
            assert_eq!(parse_bitrate(v), Ok(n));
        }
        for v in [
            "0",
            "1.0001k",
            "2.",
            "0.000999M",
            "1.1",
            "1e6",
            "-1M",
            "1000.001M",
        ] {
            assert!(parse_bitrate(v).is_err(), "{v}");
        }
    }
    #[test]
    fn roundtrip() {
        let job = parse(&[
            "--frames=3:7",
            "--fps",
            "60000/2002",
            "--workers",
            "4",
            "--video-output",
            "a b.mp4",
            "--image",
            "--frames",
            "--image",
            "y",
            "--video-bitrate=2.5M",
        ])
        .unwrap();
        assert_eq!(job.fps.to_string(), "30000/1001");
        assert_eq!(
            parse(
                &job.arguments()
                    .iter()
                    .map(String::as_str)
                    .collect::<Vec<_>>()
            )
            .unwrap()
            .arguments(),
            job.arguments()
        );
    }
    #[test]
    fn invalid() {
        for args in [
            &["--width", "0"][..],
            &["--render-scale", "1"],
            &["--fps", "1/0"],
            &["--frames", "3:1"],
            &["--workers", "3"],
            &["--shutter-angle", "NaN"],
            &["--hardware-decoder", "vulkan", "--backend", "software"],
            &[
                "--frames",
                "all",
                "--video-output",
                "x.mp4",
                "--transparent",
            ],
        ] {
            assert!(parse(args).is_err(), "{args:?}");
        }
        assert!(pixel_size(999999, 999999, 400).is_err());
        assert_eq!(pixel_size(3, 1, 50), Ok((2, 1)));
    }
}
