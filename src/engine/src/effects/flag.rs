//! Software implementation of the flag-wave shader.
use super::{Image, Options, Target, channels, image::byte, rgba};
use std::f64::consts::{PI, TAU};

pub(in crate::effects) fn flag_wave(
    input: Image,
    mut output: Target,
    o: Options,
    seconds: f64,
) -> bool {
    if !output.accepts(input) {
        return false;
    }
    let amount = o.unit("amount", 1.);
    let amplitude = o.number("amplitude", 12.).clamp(0., 48.);
    if amount == 0. || amplitude == 0. {
        return false;
    }
    let wavelength = o.number("wavelength", 72.).clamp(12., 256.);
    let flutter = o.unit("flutter", 0.35);
    let shading = o.unit("shading", 0.5);
    let angle = o.number("angle", 0.).clamp(-3600., 3600.) * PI / 180.;
    let clock = o.number("phase", 0.).clamp(-10000., 10000.)
        + (seconds + o.number("time_offset", 0.).clamp(-100000., 100000.))
            * o.number("speed", 0.18).clamp(-100., 100.);
    let (ay, ax) = angle.sin_cos();
    let (px, py) = (-ay, ax);
    let light_length = (0.4_f64 * 0.4 + 0.6 * 0.6 + 1.).sqrt();
    output.draw(|x, y| {
        let (u, v) = (x as f64 + 0.5, y as f64 + 0.5);
        let along = u * ax + v * ay;
        let across = u * px + v * py;
        let wave = along / wavelength * TAU - clock * TAU;
        let secondary = across / wavelength * 3. + clock * 4.;
        let (s, c) = wave.sin_cos();
        let (s2, c2) = (wave * 1.7 + secondary).sin_cos();
        let offset = amplitude * (s + flutter * 0.35 * s2);
        let slope = amplitude / wavelength * TAU * (c + flutter * 0.6 * c2);
        let dot = (-0.4 * px * slope - 0.6 * py * slope + 1.)
            / ((slope * slope + 1.).sqrt() * light_length);
        let light = 1. - shading + shading * (0.58 + 0.42 * dot.max(0.));
        let sx = x as f64 - px * offset;
        let sy = y as f64 - py * offset;
        let mut filtered = [0.; 4];
        if input.inside(sx, sy) {
            input.accumulate(
                sx.clamp(0., (input.width() - 1) as f64),
                sy.clamp(0., (input.height() - 1) as f64),
                &mut filtered,
            );
        }
        for v in &mut filtered[..3] {
            *v *= light;
        }
        let c = channels(input.at(x, y));
        rgba(std::array::from_fn(|i| {
            byte(c[i] as f64 * (1. - amount) + filtered[i] * amount)
        }))
    });
    true
}
