#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float strips;
    float stagger;
    float flutter;
    float gap;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "kinetic_filter.glsl"

void main() {
    vec4 original = texture(source, v_uv);
    if (ubuf.amount <= 0.) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }
    vec2 res = fxResolution();
    float count = clamp(floor(ubuf.strips + .5), 2., 120.);
    float stagger = clamp(ubuf.stagger, 0., 1.);
    float flutter = clamp(ubuf.flutter, 0., 1.);
    float gap = clamp(ubuf.gap, 0., .65);
    float seed = clamp(ubuf.seed, 0., 65535.);
    float x = v_uv.x * count;
    vec4 result = vec4(0.);

    // Each strip sways by less than half a pitch. Only adjacent strips
    // can cross the current column. Draw their overlaps in a stable order.
    for (int i = -1; i <= 1; ++i) {
        float column = floor(x) + float(i);
        if (column < 0. || column >= count) continue;
        float delay = backgroundHash(vec2(column, 0.), seed);
        float t = fract(fxClock() + stagger * delay);
        float fall = t - sin(2. * fxPi * t) / (2. * fxPi);
        float y = fract(v_uv.y - fall);
        float wave = 2. * fxPi * (y + t + backgroundHash(vec2(column, 1.), seed));
        float fold = flutter * sin(wave);
        float local = x - column - .5 - .42 * fold;
        float width = (1. - gap) * (1. - .5 * abs(fold));
        float edge = (.5 * width - abs(local)) * res.x / count;
        float coverage = smoothstep(-.5, .5, edge);
        coverage *= smoothstep(0., 1., min(y, 1. - y) * res.y);
        float sourceX = column + .5 + clamp(local / width, -.5, .5);
        vec4 pixel = fxRead(vec2(sourceX / count, y));
        pixel.rgb *= 1. - flutter * (.22 - .22 * cos(wave));
        result = kineticOver(pixel * coverage, result);
    }
    fragColor = fxFinish(original, result);
}
