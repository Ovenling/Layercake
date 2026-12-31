//! Reveal timing and Unicode segmentation for authored text animations.
use super::*;

fn finite(l: &Stack<'_>, i: i32) -> Result<f64> {
    let v = l.numeric(i)?;
    if v.is_finite() {
        Ok(v)
    } else {
        Err("text animation numbers must be finite".into())
    }
}
fn string<'a>(l: &'a Stack<'_>, i: i32) -> Result<&'a str> {
    if !matches!(l.kind(i), STRING | NUMBER) {
        return Err("string expected".into());
    }
    std::str::from_utf8(l.string(i).slice()).map_err(|_| "text reveal requires valid UTF-8".into())
}
fn words(l: &Stack<'_>, i: i32) -> Result<bool> {
    if l.absent(i) {
        return Ok(false);
    }
    match string(l, i)? {
        "character" => Ok(false),
        "word" => Ok(true),
        _ => Err("reveal mode must be character or word".into()),
    }
}
fn blink(time: f64, period: f64, duty: f64) -> bool {
    let mut phase = time % period / period;
    if phase < 0. {
        phase += 1.
    }
    phase < duty
}
fn typewriter(l: &Stack<'_>) -> Result<()> {
    let time = finite(l, 2)?;
    l.options(3)?;
    l.get(3, c"mode")?;
    let word = words(l, -1)?;
    l.pop(1);
    let option = |key| -> Result<Option<f64>> {
        l.get(3, key)?;
        let n = if l.absent(-1) {
            None
        } else {
            Some(finite(l, -1)?)
        };
        l.pop(1);
        Ok(n)
    };
    let start = option(c"start")?.unwrap_or(0.);
    let duration = option(c"duration")?;
    let stagger = option(c"stagger")?;
    let period = option(c"cursor_period")?.unwrap_or(1.);
    let duty = option(c"cursor_duty")?.unwrap_or(0.5);
    if duration.is_some_and(|v| v < 0.)
        || stagger.is_some_and(|v| v <= 0. || duration.is_some())
        || period <= 0.
        || !(0.0..=1.).contains(&duty)
    {
        return Err("use non-negative duration or positive stagger, positive cursor_period and cursor_duty 0-1".into());
    }
    l.get(3, c"cursor")?;
    let cursor = match l.kind(-1) {
        BOOLEAN if l.boolean(-1) => "|",
        NIL | BOOLEAN => "",
        _ => string(l, -1)?,
    };
    let elapsed = time - start;
    if !elapsed.is_finite() {
        return Err("text time exceeds numeric range".into());
    }
    let amount = if let Some(step) = stagger {
        (elapsed / step).max(0.)
    } else {
        match duration {
            Some(0.) if elapsed >= 0. => 1.,
            Some(0.) => 0.,
            _ => elapsed / duration.unwrap_or(1.),
        }
    };
    let suffix = if elapsed >= 0. && blink(elapsed, period, duty) {
        cursor
    } else {
        ""
    };
    text_prefix(l, string(l, 1)?, word, amount, stagger.is_some(), suffix);
    Ok(())
}
pub(super) fn call(l: &Stack<'_>, op: Op) -> Result<i32> {
    match op {
        Op::Blink => {
            let time = finite(l, 1)?;
            let period = if l.absent(2) { 1. } else { finite(l, 2)? };
            let duty = if l.absent(3) { 0.5 } else { finite(l, 3)? };
            if period <= 0. || !(0.0..=1.).contains(&duty) {
                return Err("cursor period must be positive and duty between 0 and 1".into());
            }
            l.push_bool(blink(time, period, duty));
        }
        Op::Reveal => {
            let amount = finite(l, 2)?;
            let word = words(l, 3)?;
            text_prefix(l, string(l, 1)?, word, amount, false, "");
        }
        _ => typewriter(l)?,
    }
    Ok(1)
}

fn text_prefix(l: &Stack<'_>, s: &str, words: bool, amount: f64, by_count: bool, cursor: &str) {
    use unicode_general_category::{GeneralCategory::OtherSymbol, get_general_category};
    use unicode_segmentation::UnicodeSegmentation;
    let ends: Vec<_> = if words {
        s.split_word_bound_indices()
            .filter(|(_, word)| {
                word.chars()
                    .any(|c| c.is_alphanumeric() || get_general_category(c) == OtherSymbol)
            })
            .map(|(i, _)| i)
            .skip(1)
            .chain(std::iter::once(s.len()).filter(|_| !s.is_empty()))
            .collect()
    } else {
        s.grapheme_indices(true).map(|(i, g)| i + g.len()).collect()
    };
    let n = if by_count {
        amount
    } else {
        amount.clamp(0., 1.) * ends.len() as f64
    };
    let i = (n as usize).min(ends.len());
    let end = if i == 0 { 0 } else { ends[i - 1] };
    l.push_string(&format!("{}{cursor}", &s[..end]));
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn cursor_duty_wraps_on_reverse_seeks() {
        assert!(blink(-0.75, 1., 0.5));
        assert!(!blink(-0.1, 1., 0.5));
        assert!(!blink(0.5, 1., 0.5));
        assert!(blink(1., 1., 0.5));
    }
}
