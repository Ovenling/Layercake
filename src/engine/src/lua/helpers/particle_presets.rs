use super::*;
use math::avalanche;
use particles::{append, checked, field, finite, random, seed};
use std::f64::consts::{PI, TAU};

#[derive(PartialEq, Eq, Copy, Clone)]
enum Kind {
    Confetti,
    Sparks,
    Dust,
    Snow,
    Trails,
    Burst,
    Smoke,
}
use Kind::*;
struct Field {
    kind: Kind,
    elapsed: f64,
    span: f64,
    w: f64,
    h: f64,
    capacity: i32,
    count: i32,
    size: f64,
    life: f64,
    speed: Option<f64>,
    spread: f64,
    gravity: f64,
    turbulence: f64,
    density: f64,
    colors: usize,
    path: Option<i32>,
    prefix: u32,
    smoke_phase: f64,
}
struct Pose {
    x: f64,
    y: f64,
    rotation: f64,
    scale: f64,
    scale_x: f64,
    opacity: f64,
    color: i64,
    gradient: bool,
}

fn path_point(l: &Stack<'_>, index: i32, q: f64) -> Result<(f64, f64)> {
    let path = l.path(index)?;
    if !path.length().is_finite() {
        return Err("particle path length must be finite".into());
    }
    let p = path.sample(q, true).point;
    Ok((p.x, p.y))
}
impl Field {
    fn parse(l: &Stack<'_>) -> Result<Self> {
        let name = l.string(1).text();
        let kind = match name {
            "confetti" => Confetti,
            "sparks" => Sparks,
            "dust" => Dust,
            "snow" => Snow,
            "trails" => Trails,
            "burst" => Burst,
            "smoke" => Smoke,
            _ => return Err("unknown particle preset".into()),
        };
        l.required_table(2)?;
        l.required_table(8)?;
        if l.kind(9) != STRING {
            return Err("string expected".into());
        }
        l.required_table(10)?;
        let (elapsed, span, w, h, capacity) = (
            finite(l, 3)?,
            finite(l, 4)?,
            finite(l, 5)?,
            finite(l, 6)?,
            finite(l, 7)?,
        );
        if span < 0.
            || w <= 0.
            || h <= 0.
            || w > 16384.
            || h > 16384.
            || !(1.0..=512.).contains(&capacity)
            || capacity.fract() != 0.
        {
            return Err("invalid particle field dimensions, duration or capacity".into());
        }
        let bounded = |key: &CStr, default, lo, hi| -> Result<f64> {
            let v = field(l, 2, key, default)?;
            if !(lo..=hi).contains(&v) {
                return Err(format!(
                    "particle {} is out of range",
                    key.to_string_lossy()
                ));
            }
            Ok(v)
        };
        let count = bounded(c"count", field(l, 8, c"count", 0.)?, 1., capacity)?;
        if count.fract() != 0. {
            return Err("particle count must be an integer".into());
        }
        let size = bounded(c"size", field(l, 8, c"size", 0.)?, 0.1, 128.)?;
        let life = bounded(c"lifetime", field(l, 8, c"lifetime", 0.)?, 0.05, 60.)?;
        l.get(2, c"speed")?;
        let speed = if l.absent(-1) {
            None
        } else {
            Some(bounded(c"speed", 0., 0., 4096.)?)
        };
        l.pop(1);
        let spread = bounded(
            c"spread",
            match kind {
                Confetti => 65.,
                Sparks => 75.,
                Smoke => (w * 0.2).min(48.),
                _ => 12.,
            },
            0.,
            180.,
        )?;
        l.get(2, c"gravity")?;
        let gravity = if l.absent(-1) {
            h * if kind == Confetti { 1.3 } else { 0.7 }
        } else {
            bounded(c"gravity", 0., -4096., 4096.)?
        };
        l.pop(1);
        let turbulence = bounded(c"turbulence", 12., 0., 128.)?;
        let density = bounded(c"density", 0.28, 0., 1.)?;
        let colors = l.length(10);
        if !(1..=16).contains(&colors) {
            return Err("particle colors must have 1-16 entries".into());
        }
        if kind == Smoke {
            l.required_table(11)?;
            if l.length(11) != colors {
                return Err("smoke gradients must match colors".into());
            }
        }
        for i in 1..=colors {
            for index in 10..=if kind == Smoke { 11 } else { 10 } {
                l.at(index, i as i64);
                if l.kind(-1) != STRING {
                    return Err("string expected".into());
                }
                l.pop(1);
            }
        }
        let mut path = None;
        if kind == Trails {
            l.get(2, c"path")?;
            if !l.absent(-1) {
                path_point(l, l.top(), 0.)?;
                path = Some(l.top())
            }
        }
        l.get(2, c"seed")?;
        let hash = match l.kind(-1) {
            NIL => seed(b"particles"),
            STRING => seed(l.string(-1).slice()),
            NUMBER => {
                finite(l, -1)?;
                seed(l.string(-1).slice())
            }
            _ => return Err("string expected".into()),
        };
        let prefix = append(append(append(hash, b":"), name.as_bytes()), b":");
        let smoke_phase = random(avalanche(hash), "smoke-flow", [0., 1.]) * PI * 2.;
        Ok(Self {
            kind,
            elapsed,
            span,
            w,
            h,
            capacity: capacity as i32,
            count: count as i32,
            size,
            life,
            speed,
            spread,
            gravity,
            turbulence,
            density,
            colors,
            path,
            prefix,
            smoke_phase,
        })
    }
    fn sample(&self, l: &Stack<'_>, i: i32) -> Result<Pose> {
        let mut p = Pose {
            x: 0.,
            y: 0.,
            rotation: 0.,
            scale: self.size,
            scale_x: 1.,
            opacity: 0.,
            color: 1,
            gradient: false,
        };
        if i > self.count || self.elapsed <= 0. || self.elapsed >= self.span {
            return Ok(p);
        }
        let raw = append(self.prefix, i.to_string().as_bytes());
        let mut hash = avalanche(raw);
        let (mut age, mut birth) = (self.elapsed, 0.);
        let looping = matches!(self.kind, Dust | Snow | Smoke);
        if looping {
            let shifted = if self.kind == Smoke {
                self.elapsed - (i - 1) as f64 * self.life / self.count as f64
            } else {
                self.elapsed + random(hash, "phase", [0., self.life])
            };
            let cycle = (shifted / self.life).floor();
            age = shifted - cycle * self.life;
            if self.kind == Smoke {
                birth = self.elapsed - age
            }
            // Lua's floor yields integers where representable. Preserve its
            // formatting even for cycle numbers outside the integer range.
            if (i64::MIN as f64..i64::MAX as f64).contains(&cycle) {
                l.push_integer(cycle as i64)
            } else {
                l.push_number(cycle)
            }
            hash = avalanche(append(append(raw, b":"), l.string(-1).slice()));
            l.pop(1);
        } else if self.kind == Trails {
            age = (i - 1) as f64 * self.life / self.count as f64;
            birth = self.elapsed - age;
        } else if self.kind != Burst {
            birth = random(hash, "birth", [0., (self.span * 0.15).min(0.35)]);
            age = self.elapsed - birth;
        }
        let lifetime = if looping {
            self.life
        } else {
            self.life.min(self.span - birth)
        };
        if !(age >= 0. && age < lifetime && birth >= 0.) {
            return Ok(p);
        }
        let q = age / lifetime;
        let rand = |name, low, high| random(hash, name, [low, high]);
        p.color = (rand("color", 0., self.colors as f64) as i64 + 1).min(self.colors as i64);
        let (w, h, spread, size) = (self.w, self.h, self.spread, self.size);
        match self.kind {
            Confetti | Sparks => {
                let confetti = self.kind == Confetti;
                let angle = ((if confetti { -90. } else { -70. }) + rand("angle", -spread, spread))
                    * (PI / 180.);
                let speed = self
                    .speed
                    .unwrap_or(w.min(h) * if confetti { 1.5 } else { 1.2 })
                    * rand("speed", 0.65, if confetti { 1.15 } else { 1.2 });
                p.x = w * if confetti { 0.5 } else { 0.4 } + angle.cos() * speed * age;
                p.y = h * if confetti { 0.82 } else { 0.72 }
                    + angle.sin() * speed * age
                    + 0.5 * self.gravity * age * age;
                if confetti {
                    p.rotation = rand("rotation", 0., 360.) + rand("spin", -240., 240.) * age;
                    p.scale_x = 0.2 + 0.8 * (age * 6. + rand("flutter", 0., 6.)).cos().abs();
                } else {
                    p.rotation = (angle.sin() * speed + self.gravity * age)
                        .atan2(angle.cos() * speed)
                        * (180. / PI)
                        - 90.
                }
            }
            Burst => {
                let angle = TAU * (i - 1) as f64 / self.count as f64 + rand("angle", -0.15, 0.15);
                let radius = self.speed.unwrap_or(w.min(h) * 0.9)
                    * rand("speed", 0.65, 1.1)
                    * (1. - (-3. * age).exp())
                    / 3.;
                p.x = w / 2. + angle.cos() * radius;
                p.y = h / 2. + angle.sin() * radius;
                p.scale = size * (1. - 0.65 * q);
            }
            Snow => {
                p.x = rand("x", 0., w) + (age * 1.5 + rand("phase", 0., 6.)).sin() * spread;
                p.y = -size + self.speed.unwrap_or((h + size * 2.) / lifetime) * age;
                p.scale = size * rand("size", 0.5, 1.3);
            }
            Dust => {
                let speed = self.speed.unwrap_or(12.);
                p.x = rand("x", 0., w) + (age + rand("phase", 0., 6.)).sin() * speed;
                p.y = rand("y", 0., h) - age * speed * 0.35;
                p.scale = size * rand("size", 0.6, 1.5);
            }
            Smoke => {
                let phase = rand("phase", 0., TAU);
                let flow = self.smoke_phase + birth * 0.9;
                p.x = w / 2.
                    + rand("origin", -spread * 0.1, spread * 0.1)
                    + rand("drift", -spread, spread) * q * q
                    + ((age * 1.7 + flow).sin() - flow.sin()) * self.turbulence * q;
                p.y = h * 0.9
                    - self.speed.unwrap_or(h * 0.85 / lifetime) * rand("speed", 0.85, 1.15) * age;
                p.scale = size * rand("size", 0.8, 1.15) * (0.55 + 1.65 * q);
                p.scale_x = 0.85 + 0.18 * (age * 2. + phase).sin();
                p.rotation = rand("rotation", 0., 360.) + rand("spin", -12., 12.) * age;
                p.gradient = true;
            }
            Trails => {
                (p.x, p.y) = if let Some(path) = self.path {
                    path_point(l, path, (birth / self.span).clamp(0., 1.))?
                } else {
                    (
                        w / 2. + (birth * 2.1).cos() * w * 0.32,
                        h / 2. + (birth * 4.2).sin() * h * 0.26,
                    )
                };
                p.scale = size * (1. - 0.85 * q);
            }
        }
        let fade = match self.kind {
            Trails => 1. - q,
            Smoke => {
                let rise = (q / 0.18).min(1.);
                let fall = ((1. - q) / 0.55).min(1.);
                self.density * rise * rise * (3. - 2. * rise) * fall * fall * (3. - 2. * fall)
            }
            _ => (age / (lifetime * 0.035).max(0.01))
                .min(1.)
                .min((1. - q) / 0.3),
        };
        p.opacity = fade.max(0.)
            * (self.elapsed / 0.12)
                .min(1.)
                .min((self.span - self.elapsed) / 0.2);
        Ok(p)
    }
}
pub(super) fn call(l: &Stack<'_>, _: Op) -> Result<i32> {
    let field = Field::parse(l)?;
    l.table();
    let output = l.top();
    for i in 1..=field.capacity {
        let p = field.sample(l, i)?;
        l.table();
        for (key, x) in [
            (c"x", p.x),
            (c"y", p.y),
            (c"rotation", p.rotation),
            (c"scale", p.scale),
            (c"scale_x", p.scale_x),
            (c"scale_y", 1.),
            (c"opacity", p.opacity),
            (c"body_opacity", 1.),
            (c"image_opacity", 0.),
            (c"custom_opacity", 0.),
            (c"image_width", 1.),
            (c"image_height", 1.),
        ] {
            l.put(key, checked(x)?)?;
        }
        match field.kind {
            Confetti => l.push_string("M -.5 -.9 L .5 -.9 L .5 .9 L -.5 .9 Z"),
            Sparks => l.push_string("M -.18 -1.5 L .18 -1.5 L .18 1.5 L -.18 1.5 Z"),
            _ => l.duplicate(9),
        }
        l.set(-2, c"data")?;
        l.at(10, p.color);
        l.set(-2, c"fill")?;
        if p.gradient {
            l.at(11, p.color)
        } else {
            l.push_string("")
        }
        l.set(-2, c"gradient")?;
        l.push_string("");
        l.set(-2, c"src")?;
        l.store(output, i64::from(i));
    }
    Ok(1)
}
