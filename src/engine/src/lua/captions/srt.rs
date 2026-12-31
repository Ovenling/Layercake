//! SubRip timecodes use decimal milliseconds and allow more than 99 hours.
use super::{Cue, LIMIT, Result, Segment};
use std::fmt::Write;

fn digits(s: &str) -> bool {
    !s.is_empty() && s.bytes().all(|b| b.is_ascii_digit())
}

fn timecode(raw: &str) -> Option<f64> {
    let (hours, rest) = raw.split_once(':')?;
    let (minutes, rest) = rest.split_once(':')?;
    let (seconds, millis) = rest.split_once([',', '.'])?;
    if hours.len() < 2
        || minutes.len() != 2
        || seconds.len() != 2
        || millis.len() != 3
        || ![hours, minutes, seconds, millis].into_iter().all(digits)
    {
        return None;
    }
    let minutes: u32 = minutes.parse().ok()?;
    let seconds: u32 = seconds.parse().ok()?;
    if minutes >= 60 || seconds >= 60 {
        return None;
    }
    Some(
        hours.parse::<f64>().ok()? * 3600.
            + f64::from(minutes * 60 + seconds)
            + millis.parse::<f64>().ok()? / 1000.,
    )
}

fn interval(line: &str) -> Option<(f64, f64)> {
    let mut parts = line.split_whitespace();
    let start = timecode(parts.next()?)?;
    if parts.next()? != "-->" {
        return None;
    }
    let end = timecode(parts.next()?)?;
    parts.next().is_none().then_some((start, end))
}

pub(super) fn parse(input: &str, timed_words: bool) -> Result<Vec<Cue>> {
    let input = input
        .trim_start_matches('\u{feff}')
        .replace("\r\n", "\n")
        .replace('\r', "\n");
    let lines: Vec<_> = input.trim().split('\n').collect();
    let mut result = Vec::new();
    for block in lines.split(|line| line.trim_matches([' ', '\t']).is_empty()) {
        if block.is_empty() {
            continue;
        }
        if block.len() < 3 || !digits(block[0].trim()) {
            return Err("Invalid SRT cue index or missing text".into());
        }
        let (start, end) =
            interval(block[1]).ok_or_else(|| format!("Invalid SRT timestamp: {}", block[1]))?;
        if end <= start || end >= LIMIT {
            return Err("Invalid SRT interval".into());
        }
        let span = Segment {
            start,
            end,
            text: block[2..].join("\n"),
        };
        // Transcription requests one timed word per cue. Imported SRTs
        // contain cue timings only and must not acquire word highlights.
        let words = if timed_words {
            vec![span.clone()]
        } else {
            vec![]
        };
        result.push(Cue { span, words });
    }
    result.sort_by(|a, b| a.span.start.total_cmp(&b.span.start));
    Ok(result)
}

fn timestamp(ms: u64) -> String {
    format!(
        "{:02}:{:02}:{:02},{:03}",
        ms / 3_600_000,
        ms / 60_000 % 60,
        ms / 1000 % 60,
        ms % 1000
    )
}

pub(super) fn serialize(cues: &[Cue]) -> Result<String> {
    let mut result = String::new();
    for (i, cue) in cues.iter().enumerate() {
        let start = (cue.span.start * 1000.).round() as u64;
        let end = (cue.span.end * 1000.).round() as u64;
        if end <= start {
            return Err("Cue is too short for SRT millisecond precision".into());
        }
        let text = &cue.span.text;
        let mut lines = text.split('\n').skip(1).peekable();
        while let Some(line) = lines.next() {
            if lines.peek().is_some() && line.trim_matches([' ', '\t']).is_empty() {
                return Err("SRT cue text cannot be empty or contain blank lines".into());
            }
        }
        if text.trim().is_empty() {
            return Err("SRT cue text cannot be empty or contain blank lines".into());
        }
        writeln!(
            result,
            "{}\n{} --> {}\n{text}\n",
            i + 1,
            timestamp(start),
            timestamp(end)
        )
        .map_err(|_| "Could not serialize SRT")?;
    }
    Ok(result)
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn multiline_unicode_bom_and_stable_time_order() {
        let s = "\u{feff}7\r\n100:00:01,002 --> 101:00:00,000\r\nlater\r\n\r\n\
            6\r\n00:00:00.000 --> 00:00:01,070\r\n🎞️\r\n字幕\r\n\r\n\
            5\r\n00:00:00,000 --> 00:00:01,000\r\nalso";
        let data = parse(s, false).unwrap();
        assert_eq!(data[0].span.text, "🎞️\n字幕");
        assert_eq!(data[1].span.text, "also");
        assert!(data[2].words.is_empty());
        let canonical = serialize(&data).unwrap();
        assert!(canonical.contains("3\n100:00:01,002 --> 101:00:00,000\n"));
        assert_eq!(parse(&canonical, false).unwrap(), data);
        assert_eq!(parse(&canonical, true).unwrap()[0].words[0], data[0].span);
    }
    #[test]
    fn rejects_malformed_timestamps_and_precision_loss() {
        for raw in [
            "00:60:00,000",
            "00:00:60,000",
            "0:00:00,000",
            "00:00:00,1",
            "00:00:00:000",
        ] {
            assert!(timecode(raw).is_none());
        }
        let mut data = parse("1\n00:00:00,000 --> 00:00:01,000\nx", false).unwrap();
        data[0].span.end = 0.0001;
        assert!(serialize(&data).is_err());
        data[0].span.end = 1.;
        data[0].span.text = "x\n  \ny".into();
        assert!(serialize(&data).is_err());
    }
}
