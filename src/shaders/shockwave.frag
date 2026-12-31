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
    vec2 delta = (v_uv - center) * res;
    float distance = length(delta);
    vec2 normal = distance > 1e-5 ? delta / distance : vec2(0.);
    float pixel = 1. / unit;
    float radius = .017 + .98 * (1. - pow(1. - t, 1.8));
    float seed = clamp(ubuf.seed, 0., 65535.);
    float grain = backgroundNoise(normal * 11. + vec2(3. * t, -2. * t), seed);
    float band = mix(.013, .034, t);
    float wave = distance / unit - radius + (grain - .5) * band * .32;
    float nearOrigin = smoothstep(0., 4. * pixel, distance / unit);
    float fade = smoothstep(0., .048, t) * (1. - smoothstep(.48, .99, t)) * nearOrigin;

    // The signed pulse compresses the image ahead of the crest and stretches it behind.
    float pulse = wave / band;
    float dispersion = exp(-2.4 * pulse * pulse);
    float second = (wave + .063 * smoothstep(.03, .38, t)) / (band * .69);
    float wake = exp(-2.7 * second * second) * smoothstep(.03, .28, t);
    float shift = -pulse * dispersion * 51. + second * wake * 13.;
    vec4 refracted = fxRefract(normal * clamp(shift, -23., 23.) * fade, dispersion * fade * .7);
    float crest = exp(-abs(wave) / max(pixel, band * .105));
    float alpha = (crest * .66 + dispersion * .19 + wake * .17) * fade * (.6 + .4 * grain);
    vec4 shell = fxPaint(mix(ubuf.color, ubuf.accent, crest * .85), alpha);
    fragColor = fxFinish(original, shell + refracted * (1. - shell.a));
}
