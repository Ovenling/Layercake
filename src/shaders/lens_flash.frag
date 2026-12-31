#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float amount;
    float progress;
    float center_x;
    float center_y;
    float scale;
    float seed;
    vec3 color;
    vec3 accent;
} ubuf;
#define LAYERCAKE_PROGRESS_ONLY
#include "source_filter.glsl"

float apertureRadius(vec2 local) {
    vec2 p = abs(local);
    return max(p.x, dot(p, vec2(.5, .8660254)));
}

void main() {
    vec4 original = texture(source, v_uv);
    float t = ubuf.progress;
    if (ubuf.amount <= 0. || t <= 0. || t >= 1.) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }
    vec2 res = fxResolution();
    vec2 center = clamp(vec2(ubuf.center_x, ubuf.center_y), 0., 1.);
    float unit = min(res.x, res.y) * clamp(ubuf.scale, .15, 4.);
    vec2 p = (v_uv - center) * res / unit;
    float pixel = 1. / unit;
    float seed = clamp(ubuf.seed, 0., 65535.);

    float pulse = smoothstep(0., .19, t) * (1. - smoothstep(.20, .82, t));
    float peak = pow(pulse, 3.);
    float distance = length(p);
    float whiteCore = exp(-distance / (.017 + .054 * peak)) * peak;
    float wideGlow = exp(-distance / (.068 + .12 * pulse)) * pulse;
    float haloSize = .185 + .135 * t;
    float halo = exp(-abs(distance - haloSize) / (.012 + .015 * t)) * pulse;
    float lineWidth = max(1.3 * pixel, .002 + .009 * peak);
    float streak = exp(-abs(p.y) / lineWidth) * exp(-abs(p.x) / (.23 + .53 * pulse)) * pulse;
    float crossbar = exp(-abs(p.x) / (lineWidth * .6)) * exp(-abs(p.y) / .12) * peak;
    float luminance = whiteCore * .95 + wideGlow * .27 + streak * .69 + crossbar * .25 + halo * .074;
    vec3 heat = mix(ubuf.color, ubuf.accent, clamp(streak * .58 + whiteCore, 0., 1.));
    heat = mix(heat, vec3(1.), whiteCore);
    vec4 flare = fxPaint(heat, clamp(luminance, 0., 1.));

    // The reflected apertures follow the optical axis opposite the light.
    vec2 optical = (vec2(.5) - center) * res / unit;
    float defaultAngle = (backgroundHash(vec2(215., 3.), seed) - .5) * .7;
    vec2 defaultAxis = vec2(cos(defaultAngle), sin(defaultAngle)) * .24;
    if (length(optical) < .085)
        optical = defaultAxis;
    else
        optical *= min(1., .56 / length(optical));

    vec4 ghosts = vec4(0.);
    float ghostPulse = smoothstep(.02, .23, t) * (1. - smoothstep(.30, .91, t));
    for (int index = 0; index < 5; ++index) {
        vec2 key = vec2(float(index), 39.);
        float jitter = backgroundHash(key, seed);
        float ratio = .57 + float(index) * .5 + .17 * jitter;
        vec2 position = optical * ratio * (1.03 - .16 * t);
        float radius = (.025 + .022 * float(index)) * mix(.65, 1.31, jitter);
        vec2 local = fxRotate(p - position, .21 * float(index) + .25 * jitter);
        float hex = apertureRadius(local) / radius;
        float rings = exp(-abs(hex - 1.) / max(.02, pixel * 1.2 / radius));
        float fill = (1. - smoothstep(.53, 1., hex)) * .32;
        float opacity = (rings * .54 + fill) * ghostPulse * mix(.14, .29, jitter);
        vec3 hue = mix(ubuf.color, ubuf.accent, jitter);
        hue = mix(hue, vec3(.24, .53, .89), smoothstep(.17, .91, jitter) * .69);
        vec4 ghost = fxPaint(hue, opacity);
        ghosts = ghost + ghosts * (1. - ghost.a);
    }

    vec4 overlay = flare + ghosts * (1. - flare.a);
    fragColor = fxFinish(original, overlay + original * (1. - overlay.a));
}
