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

float starDistance(vec2 local, float radius) {
    vec2 arms = pow(abs(local), vec2(.57));
    return pow(arms.x + arms.y, 1. / .57) - radius;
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
    if (dot(p, p) > .72) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }

    float seed = clamp(ubuf.seed, 0., 65535.);
    float pixel = 1. / unit;
    vec4 glitter = vec4(0.);
    for (int index = 0; index < 44; ++index) {
        vec2 key = vec2(float(index), 93.);
        float angle = 2. * fxPi * (float(index) + backgroundHash(key, seed)) / 44.;
        float energy = backgroundHash(key, seed + 1.);
        float weight = backgroundHash(key, seed + 2.);
        float jitter = backgroundHash(key, seed + 3.);
        float delay = jitter * .14;
        float age = clamp((t - delay) / (1. - delay), 0., 1.);
        float radius = mix(.11, .65, energy) * (1. - exp(-4.4 * age));
        vec2 direction = vec2(cos(angle), sin(angle));
        vec2 point = direction * radius + vec2(0., .12 * age * age);
        vec2 local = p - point;
        float shutter = .43 + .57 * pow(.5 + .5 * sin(age * mix(21., 42., jitter) + weight * 12.), 2.);
        float size = mix(.007, .039, weight * weight) * shutter;
        if (any(greaterThan(abs(local), vec2(size + 6. * pixel))))
            continue;

        float opacity = smoothstep(0., .095, age) * (1. - smoothstep(mix(.39, .68, jitter), 1., age));
        float angleShift = (energy - .5) * 2. * fxPi + age * mix(-3.2, 3.2, jitter);
        vec2 rotated = fxRotate(local, angleShift);
        float distance = starDistance(rotated, size);
        float star = 1. - smoothstep(-.6 * pixel, 1.3 * pixel, distance);
        float bead = 1. - smoothstep(size * .17, size * .17 + pixel, length(local));
        float halo = exp(-length(local) / max(pixel, size * .47));
        float alpha = (star * .83 + bead * .35 + halo * .22) * opacity * shutter;
        vec3 hue = mix(ubuf.color, ubuf.accent, energy);
        hue = mix(hue, vec3(1.), clamp(.5 * bead + .21 * star, 0., 1.));
        vec4 flake = fxPaint(hue, clamp(alpha, 0., 1.));
        glitter = flake + glitter * (1. - flake.a);
    }
    fragColor = fxFinish(original, glitter + original * (1. - glitter.a));
}
