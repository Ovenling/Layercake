//! Command line and atomic cache for layercake-analyze-audio.
use serde_json::Value as Json;
use sha2::{Digest, Sha256};
use std::{
    fs,
    path::{Path, PathBuf},
};

const HELP: &str = "Analyze audio into per-frame RMS, peak and frequency bands.

Options:
  -h, --help               Displays help on commandline options.
  --help-all               Displays all command line options.
  -o, --output <path>      Output JSON file
  --fps <number>           Analysis frames per second
  --sample-rate <number>   Mono sample rate
  --fft-size <number>      FFT window size (power of two)
  --cache-dir <directory>  Reuse analysis for identical audio and settings
";

const ARGUMENTS: &str = "
Arguments:
  input                    Audio file to analyze";

#[derive(Debug, PartialEq)]
struct Request<'a> {
    input: &'a str,
    output: &'a str,
    cache: Option<&'a str>,
    fps: f64,
    rate: i32,
    size: i32,
}
#[derive(Debug, PartialEq)]
enum Action<'a> {
    Analyze(Request<'a>),
    Help { all: bool },
}
fn parse(args: &[String]) -> Result<Action<'_>, String> {
    let (mut fps, mut rate, mut size) = ("60", "48000", "2048");
    let (mut input, mut output, mut cache) = (None, None, None);
    let mut iter = args.iter().map(String::as_str);
    let mut positional = false;
    let invalid = "One input and --output are required";
    while let Some(arg) = iter.next() {
        if positional || !arg.starts_with('-') || arg == "-" {
            if input.replace(arg).is_some() {
                return Err(invalid.into());
            }
            continue;
        }
        if arg == "--" {
            positional = true;
            continue;
        }
        let (key, inline) = arg
            .split_once('=')
            .map_or((arg, None), |(k, v)| (k, Some(v)));
        let mut value = || {
            inline
                .or_else(|| iter.next())
                .ok_or_else(|| format!("Missing value after '{key}'."))
        };
        match key {
            "-h" | "--help" | "--help-all" if inline.is_none() => {
                return Ok(Action::Help {
                    all: key == "--help-all",
                });
            }
            "-o" | "--output" => output = Some(value()?),
            "--cache-dir" => cache = Some(value()?),
            "--fps" => fps = value()?,
            "--sample-rate" => rate = value()?,
            "--fft-size" => size = value()?,
            k if k.starts_with("-o") => output = Some(&arg[2..]),
            _ => return Err(format!("Unknown option '{key}'.")),
        }
    }
    let input = input.ok_or(invalid)?;
    let output = output.ok_or(invalid)?;
    let bad = "Invalid numeric option";
    let fps = fps.trim().parse().map_err(|_| bad)?;
    let rate = rate.trim().parse().map_err(|_| bad)?;
    let size = size.trim().parse().map_err(|_| bad)?;
    super::analysis::validate(rate, fps, size)?;
    Ok(Action::Analyze(Request {
        input,
        output,
        cache,
        fps,
        rate,
        size,
    }))
}

// The v1 cache key specifies 17 significant decimal digits.
fn decimal(n: f64) -> String {
    let s = format!("{n:.16e}");
    let (base, e) = s.split_once('e').unwrap();
    let exp = e.parse::<i32>().unwrap();
    if !(-4..17).contains(&exp) {
        return format!(
            "{}e{exp:+03}",
            base.trim_end_matches('0').trim_end_matches('.')
        );
    }
    let places = (16 - exp) as usize;
    let s = format!("{n:.places$}");
    if places == 0 {
        s
    } else {
        s.trim_end_matches('0').trim_end_matches('.').into()
    }
}
fn cache(r: &Request<'_>, dir: &str) -> Result<PathBuf, String> {
    let mut digest = Sha256::new();
    digest.update(format!(
        "layercake-audio-cues-v1\n{}\n{}\n{}\n",
        decimal(r.fps),
        r.rate,
        r.size
    ));
    let key = crate::files::hash_file(Path::new(r.input), digest)?;
    Ok(Path::new(dir).join(format!("{key}.json")))
}
pub fn run(args: Vec<String>) -> Result<(), String> {
    let r = match parse(&args)? {
        Action::Help { .. } => {
            println!("Usage: layercake-analyze-audio [options] input\n{HELP}{ARGUMENTS}");
            return Ok(());
        }
        Action::Analyze(r) => r,
    };
    let output = Path::new(r.output);
    let path = r.cache.map(|dir| cache(&r, dir)).transpose()?;
    if let Some(path) = &path
        && let Ok(bytes) = fs::read(path)
        && let Ok(doc) = serde_json::from_slice::<Json>(&bytes)
        && doc["cueSuggestions"].is_array()
        && doc["fps"].as_f64() == Some(r.fps)
    {
        crate::files::save(output, &bytes)?;
        println!("Cached analysis: {}", r.output);
        return Ok(());
    }
    let mut analysis = super::analysis::Analysis::new(r.rate, r.fps, r.size)?;
    let mut hash = Sha256::new();
    super::samples(Path::new(r.input), r.rate, false, |data| {
        analysis.append(data)?;
        #[cfg(target_endian = "little")]
        hash.update(bytemuck::cast_slice::<f32, u8>(data));
        #[cfg(target_endian = "big")]
        for v in data {
            hash.update(v.to_le_bytes())
        }
        Ok(())
    })
    .map_err(|e| format!("Could not decode audio {}: {e}", r.input))?;
    let doc = analysis.document(r.size, &format!("{:x}", hash.finalize()))?;
    let mut bytes = serde_json::to_vec_pretty(&doc).map_err(|e| e.to_string())?;
    bytes.push(b'\n');
    crate::files::save(output, &bytes)?;
    if let Some(path) = path {
        crate::files::save(&path, &bytes)?
    }
    println!(
        "Analyzed {} frames at {} fps: {}",
        doc["frameCount"], r.fps, r.output
    );
    Ok(())
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn validates_before_decode() {
        let args = |values: &[&str]| values.iter().map(|v| v.to_string()).collect::<Vec<_>>();
        let good = args(&["--fps=59.94", "-ofile", "--", "-track.wav"]);
        assert_eq!(
            parse(&good).unwrap(),
            Action::Analyze(Request {
                input: "-track.wav",
                output: "file",
                cache: None,
                fps: 59.94,
                rate: 48000,
                size: 2048
            })
        );
        assert_eq!(
            parse(&args(&["--help-all"])),
            Ok(Action::Help { all: true })
        );
        for bad in [
            &["in", "-o", "out", "--fps", "NaN"],
            &["in", "-o", "out", "--sample-rate", "-2"],
            &["in", "-o", "out", "--fft-size", "60"],
        ] {
            assert!(parse(&args(bad)).is_err());
        }
    }
}
