use super::*;

struct Word {
    start: f64,
    end: f64,
    html: String,
    length: usize,
}
struct Line {
    start: f64,
    end: f64,
    text: String,
    html: String,
    display: String,
    length: usize,
    words: Vec<Word>,
}
struct Rise {
    distance: f64,
    duration: f64,
    unspoken: f64,
}
pub(super) struct Track {
    lines: Vec<Line>,
    end_prefix: Vec<f64>,
    highlight: String,
    rise: Option<Rise>,
}
struct Span {
    start: usize,
    length: usize,
    offset: f64,
    opacity: f64,
}
pub(super) struct Sample {
    text: String,
    html: String,
    active: bool,
    word: usize,
    spans: Vec<Span>,
}
fn escape(s: &str) -> String {
    let mut html = String::with_capacity(s.len());
    for ch in s.chars() {
        match ch {
            '&' => html.push_str("&amp;"),
            '<' => html.push_str("&lt;"),
            '>' => html.push_str("&gt;"),
            '"' => html.push_str("&quot;"),
            '\n' => html.push_str("<br/>"),
            _ => html.push(ch),
        }
    }
    html
}

fn prepare_words(segments: Vec<Segment>, rise: bool) -> Vec<Word> {
    let mut cr = false;
    segments
        .into_iter()
        .map(|segment| {
            // A CRLF can straddle word boundaries. Its newline belongs to the
            // first word. Caption offsets count UTF-16 code units, including spaces.
            let shown = if rise {
                let mut s = String::with_capacity(segment.text.len());
                for ch in segment.text.chars() {
                    if ch != '\n' || !cr {
                        s.push(if ch == '\r' { '\n' } else { ch });
                    }
                    cr = ch == '\r';
                }
                s
            } else {
                segment.text
            };
            Word {
                start: segment.start,
                end: segment.end,
                html: escape(&shown),
                length: shown.encode_utf16().count(),
            }
        })
        .collect()
}

impl Track {
    pub(super) fn new(l: &Stack<'_>) -> Result<Self> {
        let input = cues(l)?;
        options(l, "Caption style must be a table")?;
        let color = text(l, 2, c"highlight_color", "#ffd166")?;
        let scale = field(l, 2, c"active_word_scale", 1.)?;
        let font = field(l, 2, c"font_size", 72.)?;
        if scale <= 0. || font <= 0. || !(scale * font).is_finite() {
            return Err(
                "Caption active_word_scale and font_size must be positive and finite".into(),
            );
        }
        let [r, g, b, _] =
            crate::paint::color::parse(&color).ok_or("Invalid caption highlight color")?;
        let size = if scale != 1. {
            format!(";font-size:{}px", font * scale)
        } else {
            String::new()
        };
        let highlight = format!("<span style=\"color:#{r:02x}{g:02x}{b:02x}{size}\">");
        let animated = match text(l, 2, c"word_animation", "none")?.as_str() {
            "none" => false,
            "rise" => true,
            _ => return Err("Caption word_animation must be none or rise".into()),
        };
        let distance = field(l, 2, c"rise_distance", 16.)?;
        let duration = field(l, 2, c"rise_duration", 0.18)?;
        let unspoken = field(l, 2, c"unspoken_opacity", 0.6)?;
        if distance < 0. || duration < 0. {
            return Err("Caption rise_distance and rise_duration must be non-negative".into());
        }
        if !(0.0..=1.).contains(&unspoken) {
            return Err("Caption unspoken_opacity must be between 0 and 1".into());
        }
        let rise = animated.then_some(Rise {
            distance,
            duration,
            unspoken,
        });
        let mut lines = Vec::with_capacity(input.len());
        let mut end_prefix = Vec::with_capacity(input.len());
        let mut last = 0_f64;
        for cue in input {
            let Segment { start, end, text } = cue.span;
            last = last.max(end);
            end_prefix.push(last);
            let words = prepare_words(cue.words, animated);
            let mut html = String::new();
            let mut display = String::new();
            let mut length = 0;
            if words.is_empty() {
                html = escape(&text);
                // Apply the renderer's ordinary HTML whitespace rules to
                // untimed lines which overlap animated, pre-wrapped words.
                if animated {
                    let plain = text.split_whitespace().collect::<Vec<_>>().join(" ");
                    length = plain.encode_utf16().count();
                    display = escape(&plain);
                }
            }
            lines.push(Line {
                start,
                end,
                text,
                html,
                display,
                length,
                words,
            });
        }
        Ok(Self {
            lines,
            end_prefix,
            highlight,
            rise,
        })
    }

    pub(super) fn sample(&self, time: f64) -> Sample {
        // The running maximum keeps earlier, overlapping lines searchable
        // even after a shorter, later cue has ended. Seeks are stateless.
        let first = self.end_prefix.partition_point(|&v| v <= time);
        let active = &self.lines[first..];
        let active = &active[..active.partition_point(|line| line.start <= time)];
        let wrap = self.rise.is_some()
            && active
                .iter()
                .any(|line| time < line.end && !line.words.is_empty());
        let mut result = Sample {
            text: String::new(),
            html: String::new(),
            active: false,
            word: 0,
            spans: vec![],
        };
        if wrap {
            result
                .html
                .push_str("<span style=\"white-space:pre-wrap\">");
        }
        let mut position = 0;
        for line in active.iter().filter(|line| time < line.end) {
            if result.active {
                result.text.push('\n');
                result.html.push_str("<br/>");
                position += 1;
            }
            result.active = true;
            result.text.push_str(&line.text);
            if line.words.is_empty() {
                result
                    .html
                    .push_str(if wrap { &line.display } else { &line.html });
                position += line.length;
            }
            for (i, word) in line.words.iter().enumerate() {
                if word.start <= time && time < word.end {
                    result.html.push_str(&self.highlight);
                    result.html.push_str(&word.html);
                    result.html.push_str("</span>");
                    result.word = i + 1;
                } else {
                    result.html.push_str(&word.html)
                }
                if let Some(rise) = &self.rise {
                    let duration = rise.duration.min(word.end - word.start);
                    let progress = if time < word.start {
                        0.
                    } else if duration == 0. {
                        1.
                    } else {
                        ((time - word.start) / duration).clamp(0., 1.)
                    };
                    let remaining = (1. - progress).powf(3.);
                    result.spans.push(Span {
                        start: position,
                        length: word.length,
                        offset: rise.distance * remaining,
                        opacity: 1. - (1. - rise.unspoken) * remaining,
                    });
                }
                position += word.length;
            }
        }
        if wrap {
            result.html.push_str("</span>");
        }
        result
    }
}

impl Sample {
    pub(super) fn push(self, l: &Stack<'_>) -> Result<()> {
        l.table();
        l.push_string(&self.text);
        l.set(-2, c"text")?;
        l.push_string(&self.html);
        l.set(-2, c"rich_text")?;
        l.push_bool(self.active);
        l.set(-2, c"active")?;
        l.push_integer(self.word as i64);
        l.set(-2, c"word_index")?;
        l.table();
        for (i, span) in self.spans.iter().enumerate() {
            l.table();
            l.push_integer(span.start as i64);
            l.set(-2, c"start")?;
            l.push_integer(span.length as i64);
            l.set(-2, c"length")?;
            l.push_number(span.offset);
            l.set(-2, c"offset_y")?;
            l.push_number(span.opacity);
            l.set(-2, c"opacity")?;
            l.store(-2, i as i64 + 1);
        }
        l.set(-2, c"word_spans")
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn crlf_split_across_words_in_utf16() {
        let words = prepare_words(
            ["👋\r", "\n<&"]
                .map(|text| Segment {
                    start: 0.,
                    end: 1.,
                    text: text.into(),
                })
                .into(),
            true,
        );
        assert_eq!((words[0].length, words[1].length), (3, 2));
        assert_eq!(words[0].html, "👋<br/>");
        assert_eq!(words[1].html, "&lt;&amp;");
    }
}
