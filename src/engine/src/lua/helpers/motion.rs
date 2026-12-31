//! Compute an absolute pose from the authored clock. No mutable frame history.
use super::*;
use std::f64::consts::{PI, TAU};

fn finite(l: &Stack<'_>, i: i32, name: &str) -> Result<f64> {
    l.finite(i)
        .map_err(|_| format!("{name} must be a finite number"))
}
fn option(l: &Stack<'_>, key: &CStr, default: f64) -> Result<f64> {
    l.get(3, key)?;
    let value = if l.absent(-1) {
        default
    } else {
        finite(l, -1, &key.to_string_lossy())?
    };
    l.pop(1);
    Ok(value)
}
fn text(l: &Stack<'_>, key: &CStr, default: &str) -> Result<String> {
    l.get(3, key)?;
    let value = match l.kind(-1) {
        NIL => default.to_owned(),
        STRING => l.string(-1).text().to_owned(),
        _ => return Err("string expected".into()),
    };
    l.pop(1);
    Ok(value)
}
fn checked(n: f64) -> Result<f64> {
    if n.is_finite() {
        Ok(n)
    } else {
        Err("motion result exceeds the finite numeric range".into())
    }
}
fn put(l: &Stack<'_>, table: i32, key: &CStr, n: f64) -> Result<()> {
    l.push_number(checked(n)?);
    l.set(table, key)
}
fn bound(l: &Stack<'_>, index: i32, name: &str) -> Result<f64> {
    if l.kind(11) != FUNCTION {
        return Err("function expected".into());
    }
    l.duplicate(11);
    l.duplicate(index);
    l.call(1, 1)?;
    let value = finite(l, -1, name)?;
    l.pop(1);
    if value < 0.001 {
        return Err(format!("{name} must be positive"));
    }
    Ok(value)
}
struct Pose {
    out: i32,
    offset: i32,
    factor: i32,
    absolute: i32,
}
impl Pose {
    fn new(l: &Stack<'_>) -> Result<Self> {
        l.table();
        let out = l.top();
        let group = |name| -> Result<i32> {
            l.table();
            l.duplicate(-1);
            l.set(out, name)?;
            Ok(l.top())
        };
        Ok(Self {
            out,
            offset: group(c"offset")?,
            factor: group(c"factor")?,
            absolute: group(c"absolute")?,
        })
    }
    fn looping(&self, l: &Stack<'_>, name: &str, time: f64) -> Result<()> {
        let period = finite(l, 6, "motion period")?;
        if period <= 0. {
            return Err("motion period must be positive".into());
        }
        let phase = option(l, c"phase", 0.)?;
        let q = time / period + phase;
        let wave = (TAU * q).sin();
        let offset = |k, v| put(l, self.offset, k, v);
        match name {
            "float" => {
                offset(c"x", option(l, c"x", 0.)? * wave)?;
                offset(c"y", option(l, c"y", 12.)? * wave)
            }
            "breathe" => put(
                l,
                self.factor,
                c"scale",
                1. + option(l, c"amount", 0.04)? * (1. - (TAU * q).cos()) / 2.,
            ),
            "orbit" => {
                offset(
                    c"x",
                    option(l, c"radius_x", 24.)? * ((TAU * q).cos() - (TAU * phase).cos()),
                )?;
                offset(
                    c"y",
                    option(l, c"radius_y", 24.)? * (wave - (TAU * phase).sin()),
                )
            }
            "sway" => offset(c"rotation", option(l, c"angle", 4.)? * wave),
            _ => {
                let f = q.rem_euclid(1.);
                offset(c"x", option(l, c"x", 160.)? * f)?;
                offset(c"y", option(l, c"y", 0.)? * f)
            }
        }
    }
    fn emphasis(&self, l: &Stack<'_>, name: &str, q: f64) -> Result<()> {
        let envelope = (PI * q).sin().powf(2.);
        let cycles = |n| option(l, c"cycles", n);
        match name {
            "pulse" => put(
                l,
                self.factor,
                c"scale",
                1. + option(l, c"amount", 0.12)? * (PI * cycles(1.)? * q).sin().powf(2.),
            ),
            "shake" => {
                let a = TAU * cycles(6.)? * q;
                put(
                    l,
                    self.offset,
                    c"x",
                    option(l, c"x", 12.)? * a.sin() * envelope,
                )?;
                put(
                    l,
                    self.offset,
                    c"y",
                    option(l, c"y", 3.)? * (a * 1.5).sin() * envelope,
                )
            }
            "bounce" => put(
                l,
                self.offset,
                c"y",
                -option(l, c"height", 24.)?
                    * (PI * option(l, c"bounces", 2.)? * q).sin().abs()
                    * envelope,
            ),
            "flash" => put(
                l,
                self.factor,
                c"opacity",
                1. - (1. - option(l, c"opacity", 0.2)?) * (PI * cycles(3.)? * q).sin().powf(2.),
            ),
            _ => {
                l.table();
                l.push_string("glow");
                l.set(-2, c"type")?;
                l.put(c"radius", option(l, c"radius", 16.)?)?;
                l.put(
                    c"strength",
                    checked(option(l, c"strength", 0.65)? * envelope)?,
                )?;
                l.push_string(&text(l, c"color", "#FFF1A0")?);
                l.set(-2, c"color")?;
                l.set(self.out, c"effect")
            }
        }
    }
    fn custom(&self, l: &Stack<'_>, eased: f64) -> Result<()> {
        l.nil();
        while l.next(8) {
            if l.kind(-2) != STRING {
                return Err("string expected".into());
            }
            l.required_table(-1)?;
            let endpoint = |i, name| -> Result<f64> {
                l.at(-1, i);
                let v = finite(l, -1, name)?;
                l.pop(1);
                Ok(v)
            };
            let from = endpoint(1, "motion from")?;
            let to = endpoint(2, "motion to")?;
            l.duplicate(-2);
            l.push_number(checked(from + (to - from) * eased)?);
            l.cache(self.absolute);
            l.pop(1);
        }
        Ok(())
    }
    fn reveal(&self, l: &Stack<'_>, progress: f64) -> Result<()> {
        let p = progress.clamp(0., 1.);
        put(l, self.factor, c"opacity", if p > 0. { 1. } else { 0. })?;
        if p >= 1. {
            return Ok(());
        }
        let (w, h) = (bound(l, 9, "reveal width")?, bound(l, 10, "reveal height")?);
        let direction = text(l, c"direction", "left")?;
        let [x, y, width, height] = match direction.as_str() {
            "left" => [0., 0., w * p, h],
            "right" => [w - w * p, 0., w * p, h],
            "top" => [0., 0., w, h * p],
            "bottom" => [0., h - h * p, w, h * p],
            _ => return Err("invalid reveal direction".into()),
        };
        l.table();
        l.put(c"x", x)?;
        l.put(c"y", y)?;
        l.put(c"width", width)?;
        l.put(c"height", height)?;
        l.put(c"feather", option(l, c"feather", 0.)?)?;
        l.set(self.out, c"clip")
    }
    fn visibility(
        &self,
        l: &Stack<'_>,
        name: &str,
        exit: bool,
        elapsed: f64,
        q: f64,
    ) -> Result<()> {
        let eased = if q == 0. || q == 1. {
            q
        } else {
            if l.kind(7) != FUNCTION {
                return Err("function expected".into());
            }
            l.duplicate(7);
            l.push_number(q);
            l.call(1, 1)?;
            let v = finite(l, -1, "animation easing result")?;
            l.pop(1);
            v
        };
        if !l.absent(8) {
            l.required_table(8)?;
            if !exit || elapsed >= 0. {
                self.custom(l, eased)?
            }
            return Ok(());
        }
        let p = if exit { 1. - eased } else { eased };
        let factor = |k, v| put(l, self.factor, k, v);
        factor(c"opacity", p)?;
        match name {
            "slide" => {
                put(l, self.offset, c"x", option(l, c"x", 0.)? * (1. - p))?;
                put(l, self.offset, c"y", option(l, c"y", 40.)? * (1. - p))?;
            }
            "scale" => {
                let scale = option(l, c"scale", 0.8)?;
                factor(c"scale", scale + (1. - scale) * p)?;
            }
            "flip" => {
                let key = match text(l, c"axis", "x")?.as_str() {
                    "x" => c"scale_y",
                    "y" => c"scale_x",
                    _ => return Err("invalid flip axis".into()),
                };
                factor(
                    key,
                    ((option(l, c"angle", 90.)? * (PI / 180.)) * (1. - p)).cos(),
                )?;
            }
            "collapse" => {
                let axis = text(l, c"axis", "both")?;
                if !matches!(axis.as_str(), "x" | "y" | "both") {
                    return Err("invalid collapse axis".into());
                }
                if axis != "y" {
                    factor(c"scale_x", p)?
                }
                if axis != "x" {
                    factor(c"scale_y", p)?
                }
            }
            "reveal" => self.reveal(l, p)?,
            _ => {}
        }
        if q == 0. || q == 1. {
            factor(c"opacity", if exit { 1. - q } else { q })?
        }
        Ok(())
    }
}
pub(super) fn call(l: &Stack<'_>, _: Op) -> Result<i32> {
    l.truncate(11);
    if l.kind(1) != STRING || l.kind(2) != STRING {
        return Err("string expected".into());
    }
    let family = l.string(1).text();
    let name = l.string(2).text();
    let valid = match family {
        "entrance" | "exit" => matches!(
            name,
            "fade" | "slide" | "scale" | "flip" | "reveal" | "collapse"
        ),
        "emphasis" => matches!(name, "pulse" | "shake" | "bounce" | "flash" | "spotlight"),
        "loop" => matches!(name, "float" | "breathe" | "orbit" | "sway" | "scroll"),
        _ => return Err("unknown motion family".into()),
    };
    if !valid {
        return Err("unknown motion preset".into());
    }
    l.required_table(3)?;
    let elapsed = finite(l, 4, "motion elapsed time")?;
    let bounded = !l.absent(5);
    let duration = if bounded {
        finite(l, 5, "motion duration")?
    } else {
        0.
    };
    if duration < 0. || (family != "loop" && !bounded) || (family == "emphasis" && duration == 0.) {
        return Err("invalid motion duration".into());
    }
    let pose = Pose::new(l)?;
    let q = if duration > 0. {
        (elapsed / duration).clamp(0., 1.)
    } else if elapsed >= 0. {
        1.
    } else {
        0.
    };
    match family {
        "loop" => {
            if elapsed >= 0. {
                pose.looping(
                    l,
                    name,
                    if bounded {
                        elapsed.min(duration)
                    } else {
                        elapsed
                    },
                )?
            }
        }
        "emphasis" => {
            if elapsed > 0. && elapsed < duration {
                pose.emphasis(l, name, q)?
            }
        }
        _ => pose.visibility(l, name, family == "exit", elapsed, q)?,
    }
    l.duplicate(pose.out);
    Ok(1)
}
