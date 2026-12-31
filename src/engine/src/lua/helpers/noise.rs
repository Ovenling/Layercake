use super::*;

fn mix(mut v: u64) -> u64 {
    v = (v ^ (v >> 30)).wrapping_mul(0xbf58476d1ce4e5b9);
    v = (v ^ (v >> 27)).wrapping_mul(0x94d049bb133111eb);
    v ^ (v >> 31)
}
fn lattice(index: i64, seed: u64) -> f64 {
    (mix(index as u64 ^ seed) >> 11) as f64 * (2. / 9007199254740992.) - 1.
}
struct Noise {
    seed: u64,
    frequency: f64,
    lacunarity: f64,
    persistence: f64,
    octaves: u64,
}
impl Noise {
    fn parse(l: &Stack<'_>, shake: bool) -> Result<Self> {
        l.options(2)?;
        l.get(2, c"seed")?;
        let seed = match l.kind(-1) {
            NIL => b"layercake".as_slice(),
            STRING => l.string(-1).slice(),
            _ => return Err("string expected".into()),
        };
        let seed = mix(seed.iter().fold(14695981039346656037u64, |v, &b| {
            (v ^ u64::from(b)).wrapping_mul(1099511628211)
        }));
        l.pop(1);
        let frequency = l.option(c"frequency", if shake { 20. } else { 1. })?;
        let lacunarity = l.option(c"lacunarity", 2.)?;
        let persistence = l.option(c"persistence", 0.5)?;
        let count = l.option(c"octaves", if shake { 2. } else { 1. })?;
        if frequency <= 0.
            || lacunarity < 1.
            || !(0.0..=1.).contains(&persistence)
            || !(1.0..=8.).contains(&count)
            || count.fract() != 0.
        {
            return Err("noise requires positive frequency, lacunarity >= 1, persistence 0-1, and 1-8 integer octaves".into());
        }
        Ok(Self {
            seed,
            frequency,
            lacunarity,
            persistence,
            octaves: count as u64,
        })
    }
    fn sample(&self, time: f64, channel: u64) -> Result<f64> {
        let mut position = time * self.frequency;
        let (mut total, mut weight, mut weights) = (0., 1., 0.);
        for octave in 0..self.octaves {
            if !position.is_finite() || position.abs() > 4503599627370495. {
                return Err("noise coordinates exceed exact lattice range".into());
            }
            let base = position.floor();
            let t = position - base;
            let smooth = t * t * t * (t * (t * 6. - 15.) + 10.);
            let key = mix(self.seed ^ channel ^ mix(octave));
            total += weight
                * math::stable_lerp(
                    lattice(base as i64, key),
                    lattice(base as i64 + 1, key),
                    smooth,
                );
            weights += weight;
            weight *= self.persistence;
            position *= self.lacunarity;
        }
        Ok((total / weights).clamp(-1., 1.))
    }
}
pub(super) fn call(l: &Stack<'_>, op: Op) -> Result<i32> {
    let time = l.finite(1)?;
    let n = Noise::parse(l, op == Op::Shake)?;
    if op == Op::Noise {
        return l.result(n.sample(time, 0)?);
    }
    let start = l.option(c"start", 0.)?;
    let duration = l.option(c"duration", 1.)?;
    let amplitude = l.option(c"amplitude", 10.)?;
    let rotation = l.option(c"rotation", 2.)?;
    let decay = l.option(c"decay", 2.)?;
    let fade_in = l.option(c"fade_in", 0.05)?;
    if duration <= 0. || amplitude < 0. || rotation < 0. || decay < 0. || fade_in < 0. {
        return Err(
            "shake duration must be positive; amplitude, rotation, decay and fade_in non-negative"
                .into(),
        );
    }
    let local = time - start;
    let [x, y, angle] = if (0.0..duration).contains(&local) {
        let envelope = (1. - local / duration).powf(decay)
            * if fade_in > 0. {
                (local / fade_in).min(1.)
            } else {
                1.
            };
        [
            n.sample(local, 1)? * amplitude * envelope,
            n.sample(local, 2)? * amplitude * envelope,
            n.sample(local, 3)? * rotation * envelope,
        ]
    } else {
        [0.; 3]
    };
    l.table();
    l.put(c"x", x)?;
    l.put(c"y", y)?;
    l.put(c"rotation", angle)?;
    Ok(1)
}
