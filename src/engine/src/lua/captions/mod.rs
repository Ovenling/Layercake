//! Lua bindings for timed caption cues, SRT files and transcription.
mod srt;
mod track;

use super::stack::*;
use std::ffi::CStr;
use track::Track;

const LIMIT: f64 = 1e10;

#[derive(Debug, Clone, PartialEq)]
struct Segment {
    start: f64,
    end: f64,
    text: String,
}
#[derive(Debug, PartialEq)]
struct Cue {
    span: Segment,
    words: Vec<Segment>,
}

fn string(l: &Stack<'_>, i: i32) -> Result<String> {
    if l.kind(i) != STRING {
        return Err("Expected caption string".into());
    }
    let text =
        std::str::from_utf8(l.string(i).slice()).map_err(|_| "Caption text must be valid UTF-8")?;
    Ok(text.strip_prefix('\u{feff}').unwrap_or(text).into())
}
fn text(l: &Stack<'_>, i: i32, k: &CStr, fallback: &str) -> Result<String> {
    l.get(i, k)?;
    let s = if l.kind(-1) == NIL {
        fallback.to_owned()
    } else {
        string(l, -1)?
    };
    l.pop(1);
    Ok(s)
}
fn number(l: &Stack<'_>, index: i32) -> Result<f64> {
    if l.kind(index) != NUMBER {
        return Err("Caption timing must be numeric".into());
    }
    let v = l.number(index);
    if !v.is_finite() {
        return Err("Caption timing must be finite".into());
    }
    Ok(v)
}
fn field(l: &Stack<'_>, i: i32, key: &CStr, fallback: f64) -> Result<f64> {
    l.get(i, key)?;
    let n = if l.kind(-1) == NIL {
        fallback
    } else {
        number(l, -1)?
    };
    l.pop(1);
    Ok(n)
}
fn options(l: &Stack<'_>, error: &str) -> Result<()> {
    if l.kind(2) <= NIL {
        l.truncate(1);
        l.table();
    }
    if l.kind(2) != TABLE {
        return Err(error.into());
    }
    Ok(())
}

fn read<T>(l: &Stack<'_>, i: i32, mut build: impl FnMut(Segment) -> Result<T>) -> Result<Vec<T>> {
    if l.kind(i) != TABLE {
        return Err("Captions must be an array".into());
    }
    let i = l.absolute(i);
    let mut last = 0.;
    let mut out = Vec::new();
    for item in 1..=l.length(i) {
        l.at(i, item as i64);
        if l.kind(-1) != TABLE {
            return Err("Caption must be a table".into());
        }
        let start = field(l, -1, c"start", -1.)?;
        let end = field(l, -1, c"end", -1.)?;
        if start < 0. || end <= start || end >= LIMIT {
            return Err("Caption requires 0 <= start < end < 1e10 seconds".into());
        }
        if start < last {
            return Err("Captions and words must be ordered by start time".into());
        }
        last = start;
        out.push(build(Segment {
            start,
            end,
            text: text(l, -1, c"text", "")?,
        })?);
        l.pop(1);
    }
    Ok(out)
}
fn cues(l: &Stack<'_>) -> Result<Vec<Cue>> {
    read(l, 1, |span| {
        l.get(-1, c"words")?;
        let words = if l.kind(-1) == NIL {
            vec![]
        } else {
            read(l, -1, Ok)?
        };
        l.pop(1);
        if words
            .iter()
            .any(|word| word.start < span.start || word.end > span.end)
        {
            return Err("Word timing must lie inside its caption".into());
        }
        if !words.is_empty()
            && !words
                .iter()
                .flat_map(|w| w.text.bytes())
                .eq(span.text.bytes())
        {
            return Err(
                "Word text must concatenate exactly to caption text (include spaces)".into(),
            );
        }
        Ok(Cue { span, words })
    })
}
fn push_segment(l: &Stack<'_>, seg: &Segment) -> Result<()> {
    l.table();
    for (key, val) in [(c"start", seg.start), (c"end", seg.end)] {
        l.push_number(val);
        l.set(-2, key)?;
    }
    l.push_string(&seg.text);
    l.set(-2, c"text")
}
fn push(l: &Stack<'_>, cues: &[Cue]) -> Result<()> {
    l.table();
    for (i, cue) in cues.iter().enumerate() {
        push_segment(l, &cue.span)?;
        if !cue.words.is_empty() {
            l.table();
            for (n, word) in cue.words.iter().enumerate() {
                push_segment(l, word)?;
                l.store(-2, n as i64 + 1)
            }
            l.set(-2, c"words")?;
        }
        l.store(-2, i as i64 + 1);
    }
    Ok(())
}

fn group(l: &Stack<'_>) -> Result<()> {
    let input = cues(l)?;
    options(l, "Grouping options must be a table")?;
    let limit = field(l, 2, c"max_words", 6.)?;
    let duration = field(l, 2, c"max_duration", 3.)?;
    let gap = field(l, 2, c"max_gap", 0.5)?;
    if limit < 1. || limit.fract() != 0. || duration <= 0. || gap < 0. {
        return Err("Invalid caption grouping limits".into());
    }
    let mut units = Vec::new();
    for cue in input {
        if cue.words.is_empty() {
            units.push((true, cue.span));
        } else {
            units.extend(
                cue.words
                    .into_iter()
                    .enumerate()
                    .map(|(i, unit)| (i == 0, unit)),
            );
        }
    }
    units.sort_by(|a, b| a.1.start.total_cmp(&b.1.start));
    let mut count = 0;
    let mut output: Vec<Cue> = Vec::new();
    for (separate, mut word) in units {
        let n = word.text.split_ascii_whitespace().count();
        if let Some(previous) = output.last_mut()
            && (count + n) as f64 <= limit
            && word.end - previous.span.start <= duration
            && word.start >= previous.span.end
            && word.start - previous.span.end <= gap
        {
            if separate
                && let Some(first) = word.text.encode_utf16().next()
                && !previous.span.text.is_empty()
                && !previous.span.text.ends_with(char::is_whitespace)
                && !word.text.starts_with(char::is_whitespace)
                && !punctuation(first)
            {
                word.text.insert(0, ' ');
            }
            previous.span.end = word.end;
            previous.span.text.push_str(&word.text);
            previous.words.push(word);
            count += n;
        } else {
            count = n;
            output.push(Cue {
                span: word.clone(),
                words: vec![word],
            });
        }
    }
    push(l, &output)
}

fn punctuation(first: u16) -> bool {
    use unicode_general_category::{GeneralCategory::*, get_general_category};
    char::from_u32(u32::from(first)).is_some_and(|c| {
        matches!(
            get_general_category(c),
            ClosePunctuation
                | ConnectorPunctuation
                | DashPunctuation
                | FinalPunctuation
                | InitialPunctuation
                | OpenPunctuation
                | OtherPunctuation
        )
    })
}
fn transcription(l: &Stack<'_>) -> Result<String> {
    use std::{
        process::{Command, Stdio},
        time::{Duration, Instant},
    };
    let input = l.root().join(string(l, 1)?);
    if l.kind(2) != TABLE {
        return Err("Transcription requires options with model path".into());
    }
    let model = l.field_string(2, c"model", "")?;
    if model.is_empty() {
        return Err("Transcription requires a local whisper.cpp model".into());
    }
    let model = l.root().join(model);
    if !model.exists() {
        return Err("Whisper model file does not exist".into());
    }
    let program = l.field_string(2, c"program", "whisper-cli")?;
    let language = l.field_string(2, c"language", "auto")?;
    let dir = tempfile::tempdir().map_err(|e| e.to_string())?;
    let wav = dir.path().join("input.wav");
    let output = dir.path().join("captions");
    crate::media::transcription(&input, &wav)?;
    let mut child = Command::new(&program)
        .arg("-m")
        .arg(model)
        .arg("-f")
        .arg(wav)
        .args(["-l", &language, "-osrt", "-ml", "1", "-sow", "-of"])
        .arg(&output)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .spawn()
        .map_err(|e| format!("Caption process failed: {program}: {e}"))?;
    let start = Instant::now();
    loop {
        if let Some(s) = child.try_wait().map_err(|e| e.to_string())? {
            if !s.success() {
                return Err(format!("Caption process failed: {s}"));
            }
            break;
        }
        if start.elapsed() > Duration::from_secs(600) {
            let _ = child.kill();
            let _ = child.wait();
            return Err("Caption process failed: timed out".into());
        }
        std::thread::sleep(Duration::from_millis(20));
    }
    std::fs::read_to_string(output.with_extension("srt"))
        .map_err(|e| format!("Cannot read captions: {e}"))
}
pub(super) fn call(l: &Stack<'_>, name: &str) -> Result<i32> {
    match name {
        "load_srt" | "parse_srt" | "transcribe" => {
            let source = match name {
                "load_srt" => std::fs::read_to_string(l.root().join(string(l, 1)?))
                    .map_err(|e| format!("Cannot read captions: {e}"))?,
                "transcribe" => transcription(l)?,
                _ => string(l, 1)?,
            };
            let lines = srt::parse(source.trim_start_matches('\u{feff}'), name == "transcribe")?;
            push(l, &lines)?
        }
        "save_srt" | "to_srt" => {
            let data = srt::serialize(&cues(l)?)?;
            if name == "save_srt" {
                use std::io::Write;
                let path = l.root().join(string(l, 2)?);
                let mut file =
                    tempfile::NamedTempFile::new_in(path.parent().ok_or("Cannot write SRT")?)
                        .map_err(|_| "Cannot write SRT")?;
                file.write_all(data.as_bytes())
                    .map_err(|_| "Cannot write SRT")?;
                file.persist(path).map_err(|_| "Could not save SRT")?;
                return Ok(0);
            }
            l.push_string(&data)
        }
        "group" => group(l)?,
        "track" => {
            let track = Track::new(l)?;
            l.table();
            l.native("at", "captions.at")?;
            l.push_user(c"Layercake.CaptionTrack", track, &[]);
        }
        "at" => l
            .user::<Track>(1)
            .ok_or("Expected caption track")?
            .sample(number(l, 2)?)
            .push(l)?,
        _ => return Err("Unknown captions operation".into()),
    }
    Ok(1)
}
