//! Deterministic particle IDs and direct updates of bounded retained pools.
//! No integration state is carried between requests, including reverse seeks.
use super::*;
use math::avalanche;
use std::f64::consts::PI;
pub(super) fn append(hash: u32, bytes: &[u8]) -> u32 {
    bytes
        .iter()
        .fold(hash, |h, &b| (h ^ u32::from(b)).wrapping_mul(0x01000193))
}
pub(super) fn seed(bytes: &[u8]) -> u32 {
    append(append(0x811c9dc5, b"string:"), bytes)
}
pub(super) fn unit_random(hash: u32, key: u32) -> f64 {
    avalanche(hash ^ avalanche(key) ^ 0x9e3779b9) as f64 / 4294967296.
}
pub(super) fn random(hash: u32, key: &str, [a, b]: [f64; 2]) -> f64 {
    a + (b - a) * unit_random(hash, seed(key.as_bytes()))
}
pub(super) fn finite(l: &Stack<'_>, index: i32) -> Result<f64> {
    if l.kind(index) != NUMBER {
        return Err("particle values must be numbers".into());
    }
    let value = l.number(index);
    if !value.is_finite() {
        return Err("particle values must be finite".into());
    }
    Ok(value)
}
pub(super) fn field(l: &Stack<'_>, index: i32, key: &CStr, default: f64) -> Result<f64> {
    l.get(index, key)?;
    let v = if l.absent(-1) {
        default
    } else {
        finite(l, -1)?
    };
    l.pop(1);
    Ok(v)
}
pub(super) fn checked(value: f64) -> Result<f64> {
    if value.is_finite() {
        Ok(value)
    } else {
        Err("particle motion exceeds the finite numeric range".into())
    }
}
fn range(l: &Stack<'_>, key: &CStr, default: [f64; 2]) -> Result<[f64; 2]> {
    l.get(1, key)?;
    let bounds = match l.kind(-1) {
        NIL => default,
        TABLE => {
            if l.length(-1) != 2 {
                return Err("particle range requires {minimum, maximum}".into());
            }
            l.at(-1, 1);
            l.at(-2, 2);
            let limits = [finite(l, -2)?, finite(l, -1)?];
            l.pop(2);
            limits
        }
        _ => [finite(l, -1)?; 2],
    };
    l.pop(1);
    if bounds[0] > bounds[1] {
        return Err("particle range minimum exceeds maximum".into());
    }
    Ok(bounds)
}
fn ticks(time: f64, rate: f64, magnitude: f64) -> f64 {
    let t = time * rate;
    let tolerance = (8. * f64::EPSILON * magnitude * rate).min(1e-7);
    if (t - t.round()).abs() <= tolerance {
        t.round()
    } else {
        t
    }
}
#[derive(Default, Clone)]
struct Emitter {
    start: f64,
    duration: f64,
    rate: f64,
    lifetime: f64,
    x: f64,
    y: f64,
    spread_x: f64,
    spread_y: f64,
    direction: f64,
    spread: f64,
    gravity_x: f64,
    gravity_y: f64,
    end_scale: f64,
    fade_in: f64,
    fade_out: f64,
    size: f64,
    speed: [f64; 2],
    rotation: [f64; 2],
    spin: [f64; 2],
    scale: [f64; 2],
    opacity: [f64; 2],
    capacity: i32,
    colors: i32,
}
impl Emitter {
    fn create(l: &Stack<'_>) -> Result<i32> {
        l.required_table(1)?;
        l.nil();
        while l.next(1) {
            if l.kind(-2) != STRING
                || !matches!(
                    l.string(-2).text(),
                    "seed"
                        | "start"
                        | "duration"
                        | "rate"
                        | "lifetime"
                        | "capacity"
                        | "x"
                        | "y"
                        | "spread_x"
                        | "spread_y"
                        | "direction"
                        | "spread"
                        | "gravity_x"
                        | "gravity_y"
                        | "speed"
                        | "rotation"
                        | "spin"
                        | "scale"
                        | "end_scale"
                        | "opacity"
                        | "fade_in"
                        | "fade_out"
                        | "size"
                        | "colors"
                )
            {
                return Err("unknown particle emitter option".into());
            }
            l.pop(1);
        }
        let v = |key, d| field(l, 1, key, d);
        let lifetime = v(c"lifetime", 2.)?;
        let rate = v(c"rate", 20.)?;
        let capacity = v(c"capacity", ticks(lifetime, rate, lifetime).ceil() + 1.)?;
        let mut e = Self {
            start: v(c"start", 0.)?,
            duration: v(c"duration", f64::INFINITY)?,
            rate,
            lifetime,
            x: v(c"x", 0.)?,
            y: v(c"y", 0.)?,
            spread_x: v(c"spread_x", 0.)?,
            spread_y: v(c"spread_y", 0.)?,
            direction: v(c"direction", -90.)?,
            spread: v(c"spread", 0.)?,
            gravity_x: v(c"gravity_x", 0.)?,
            gravity_y: v(c"gravity_y", 0.)?,
            end_scale: v(c"end_scale", 1.)?,
            fade_in: v(c"fade_in", 0.1)?,
            fade_out: v(c"fade_out", 0.3)?,
            size: v(c"size", 3.)?,
            speed: range(l, c"speed", [20., 40.])?,
            rotation: range(l, c"rotation", [0., 360.])?,
            spin: range(l, c"spin", [0.; 2])?,
            scale: range(l, c"scale", [1.; 2])?,
            opacity: range(l, c"opacity", [1.; 2])?,
            capacity: capacity as i32,
            colors: 0,
        };
        if !(rate > 0.
            && lifetime > 0.
            && e.duration >= 0.
            && (1.0..=10000.).contains(&capacity)
            && capacity.fract() == 0.
            && e.spread_x >= 0.
            && e.spread_y >= 0.
            && e.spread >= 0.
            && e.speed[0] >= 0.
            && e.scale[0] >= 0.
            && e.end_scale >= 0.
            && e.size > 0.
            && e.opacity[0] >= 0.
            && e.opacity[1] <= 1.
            && (0.0..=1.).contains(&e.fade_in)
            && (0.0..=1.).contains(&e.fade_out))
        {
            return Err("invalid particle emitter bounds (capacity 1-10000, positive rate/lifetime/size, fades and opacity 0-1)".into());
        }
        l.get(1, c"seed")?;
        if l.absent(-1) {
            l.pop(1);
            l.push_string("layercake")
        }
        if l.kind(-1) != STRING {
            return Err("particle seed must be a string".into());
        }
        let seed = l.top();
        l.get(1, c"colors")?;
        if l.absent(-1) {
            l.pop(1);
            l.table();
            l.push_string("#ffffff");
            l.store(-2, 1);
        }
        l.required_table(-1)?;
        let count = l.length(-1);
        if !(1..=10000).contains(&count) {
            return Err("particle colors must be a non-empty array (max 10000)".into());
        }
        e.colors = count as i32;
        l.table();
        for i in 1..=count {
            l.at(-2, i as i64);
            if l.kind(-1) != STRING {
                return Err("particle colors must be strings".into());
            }
            l.store(-2, i as i64);
        }
        l.table();
        for (name, op) in [
            (c"sample", Op::Particles),
            (c"update", Op::Particles),
            (c"capacity", Op::Capacity),
            (c"size", Op::Size),
        ] {
            l.bind(name, op, false)?;
        }
        l.push_user(c"Layercake.ParticleEmitter", e, &[seed, l.top() - 1]);
        Ok(1)
    }
    fn load(l: &Stack<'_>) -> Result<Self> {
        l.user::<Self>(1)
            .map(|v| (*v).clone())
            .ok_or_else(|| "expected a particle emitter".into())
    }
    fn sample(&self, hash: u32, age: f64) -> ([f64; 5], i64) {
        let q = age / self.lifetime;
        let angle =
            (self.direction + random(hash, "direction", [-self.spread, self.spread])) * PI / 180.;
        let speed = random(hash, "speed", self.speed);
        let x = self.x
            + random(hash, "origin-x", [-self.spread_x, self.spread_x])
            + angle.cos() * speed * age
            + 0.5 * self.gravity_x * age * age;
        let y = self.y
            + random(hash, "origin-y", [-self.spread_y, self.spread_y])
            + angle.sin() * speed * age
            + 0.5 * self.gravity_y * age * age;
        let rotation =
            random(hash, "rotation", self.rotation) + random(hash, "spin", self.spin) * age;
        let scale = random(hash, "scale", self.scale) * (1. + (self.end_scale - 1.) * q);
        let fade = |v: f64, length: f64| {
            if length > 0. {
                (v / length).clamp(0., 1.)
            } else {
                1.
            }
        };
        let opacity = random(hash, "opacity", self.opacity)
            * fade(q, self.fade_in).min(fade(1. - q, self.fade_out));
        let color = random(hash, "color", [0., self.colors as f64]) as i64 + 1;
        ([x, y, rotation, scale, opacity], color)
    }
    fn evaluate(&self, l: &Stack<'_>) -> Result<i32> {
        let time = finite(l, 2)?;
        let elapsed = time - self.start;
        let update = !l.absent(3);
        let capacity = i64::from(self.capacity);
        if update {
            l.required_table(3)?;
            if l.length(3) != capacity as usize {
                return Err("particle update requires a pool matching capacity".into());
            }
            // Validate every slot before mutating the retained scene.
            for i in 1..=capacity {
                l.at(3, i);
                l.required_table(-1)?;
                l.get(-1, c"props")?;
                l.required_table(-1)?;
                l.pop(1);
                child(l)?;
                l.get(-1, c"props")?;
                l.required_table(-1)?;
                l.pop(4);
            }
        }
        let clock = if update && l.numeric(4).is_ok() {
            finite(l, 4)?
        } else {
            time
        };
        let magnitude = time.abs().max(clock.abs()).max(self.start.abs());
        let latest = ticks(elapsed, self.rate, magnitude).floor();
        if !latest.is_finite() || latest.abs() > 9007199254740991. {
            return Err("particle time/rate exceeds the exact particle ID range".into());
        }
        let mut last = latest as i64;
        if self.duration.is_finite() {
            let emitted = ticks(self.duration, self.rate, self.duration).ceil();
            if emitted < latest + 1. {
                last = emitted as i64 - 1;
            }
        }
        let first = (last - capacity + 1).max(0);
        l.user_value(1);
        if l.kind(-1) != STRING {
            return Err("particle seed must be a string".into());
        }
        let prefix = append(seed(l.string(-1).slice()), b":particle:");
        l.user_value(2);
        l.required_table(-1)?;
        let colors = l.top();
        if !update {
            l.table()
        }
        let output = l.top();
        let tolerance =
            (self.lifetime * 1e-7).min(8. * f64::EPSILON * magnitude.max(elapsed.abs()));
        for i in 0..capacity {
            let id = first + i;
            let age = (elapsed - id as f64 / self.rate).max(0.);
            let active = id <= last && age < self.lifetime - tolerance;
            if update {
                l.at(3, i + 1);
                target(l)?;
            } else {
                l.table();
                l.push_integer(id);
                l.set(-2, c"id")?;
                l.push_bool(active);
                l.set(-2, c"active")?;
            }
            let (values, color) = if active {
                let hash = avalanche(append(prefix, id.to_string().as_bytes()));
                self.sample(hash, age)
            } else {
                ([0., 0., 0., 1., 0.], 1)
            };
            for index in if active {
                [0, 1, 2, 3, 4]
            } else {
                [4, 0, 1, 2, 3]
            } {
                let key = [c"x", c"y", c"rotation", c"scale", c"opacity"][index];
                l.push_number(checked(values[index])?);
                write(l, key)?;
            }
            if update {
                l.pop(1);
                child(l)?;
                target(l)?;
            }
            l.at(colors, color);
            write(l, c"fill")?;
            if update {
                l.pop(4)
            } else {
                l.store(output, i + 1)
            }
        }
        if update {
            l.truncate(1)
        }
        Ok(1)
    }
}
fn child(l: &Stack<'_>) -> Result<()> {
    l.get(-1, c"children")?;
    l.required_table(-1)?;
    l.at(-1, 1);
    l.required_table(-1)
}
fn target(l: &Stack<'_>) -> Result<()> {
    l.required_table(-1)?;
    l.raw(-1, c"_layercake_write");
    if l.kind(-1) != FUNCTION {
        l.pop(1);
        l.get(-1, c"props")?;
        l.required_table(-1)?;
    }
    Ok(())
}
fn write(l: &Stack<'_>, key: &CStr) -> Result<()> {
    if l.kind(-2) == TABLE {
        return l.set(-2, key);
    }
    let node = l.top() - 2;
    l.duplicate(node + 1);
    l.duplicate(node);
    l.push_string(key.to_str().unwrap_or_default());
    l.duplicate(node + 2);
    l.call(3, 0)?;
    l.pop(1);
    Ok(())
}
pub(super) fn call(l: &Stack<'_>, op: Op) -> Result<i32> {
    match op {
        Op::Emitter => Emitter::create(l),
        Op::Capacity => {
            l.push_integer(i64::from(Emitter::load(l)?.capacity));
            Ok(1)
        }
        Op::Size => l.result(Emitter::load(l)?.size),
        _ => Emitter::load(l)?.evaluate(l),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn near_ticks_do_not_delay_emissions() {
        assert_eq!(ticks(0.3 - 0.1, 10., 0.3), 2.);
        assert!(ticks(0.19999, 10., 0.3) < 2.);
    }
}
