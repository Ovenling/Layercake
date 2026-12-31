#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float progress;
    float scatter;
    float glow;
    float band;
    float angle;
    vec3 tint;
    float seed;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "worlds_filter.glsl"
void main() {
    vec4 original = texture(source, v_uv);
    if (ubuf.amount <= 0. || ubuf.progress >= 1.) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }

    vec2 resolution = fxResolution();
    float size = clamp(ubuf.size, 2., 12.);
    float band = clamp(ubuf.band, .05, .8);
    float seed = clamp(ubuf.seed, 0., 65535.);
    vec2 cell = floor(v_uv * resolution / size);
    vec2 origin = cell * size;
    vec2 center = (origin + min(origin + size, resolution)) * .5;
    vec2 direction = craftDirection(clamp(ubuf.angle, -180., 180.));
    vec2 side = vec2(-direction.y, direction.x);
    float extent = max(dot(abs(direction), resolution), 1.);
    float position = clamp(dot(center - resolution * .5, direction) / extent + .5, 0., 1.);
    float random = backgroundHash(cell, seed);
    float threshold = mix(themedBayer(cell), random, .35);

    // Schedule every cell's reveal and settling within the progress interval.
    // The clock moves the scattered fragments without resetting revealed cells.
    float settleDuration = band * .72;
    float start = position * (1. - band) + threshold * (band - settleDuration);
    float age = (ubuf.progress - start) / settleDuration;
    if (age <= 0.) {
        fragColor = fxFinish(original, vec4(0.));
        return;
    }
    if (age >= 1.) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }

    float arrival = smoothstep(0., .30, age);
    float settled = smoothstep(.27, 1., age);
    float pulse = arrival * (1. - smoothstep(.23, .87, age));
    float sway = sin(fxClock() * (2. * fxPi) + random * 5.);
    vec2 offset = direction * (random * 2. - 1.) + side * .48 * sway;
    offset *= clamp(ubuf.scatter, 0., 40.) * (1. - settled);
    vec4 fragment = fxRead((center + offset) / resolution);
    vec3 glow = clamp(ubuf.tint, 0., 1.) * clamp(ubuf.glow, 0., 2.);
    vec3 color = fxStraight(fragment) + glow * pulse * (.55 + .2 * sway + .24 * random);
    vec4 scattered = fxPaint(color, fragment.a * arrival);
    fragColor = fxFinish(original, mix(scattered, original, settled));
}
