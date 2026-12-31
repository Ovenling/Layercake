#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float rows;
    float gap;
    float swing;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 paper;
    vec3 ink;
    vec3 rust;
    vec3 ochre;
    vec3 jade;
} ubuf;
#include "graphic_background.glsl"

vec3 pigment(float index) {
    if (index < 1.0) return ubuf.ink;
    if (index < 2.0) return ubuf.rust;
    if (index < 3.0) return ubuf.ochre;
    return ubuf.jade;
}

float cover(float distance, float aa) {
    return 1.0 - smoothstep(-aa, aa, distance);
}

void main() {
    float rows = clamp(round(ubuf.rows), 1.0, 16.0);
    vec2 p = bgPosition() * rows + vec2(0.5, fract(rows * 0.5));
    vec2 cell = floor(p);
    vec2 q = fract(p) - 0.5;
    float aa = 0.52 * rows / bgResolution().y;
    float radius = 0.5 - clamp(ubuf.gap, 0.0, 0.42) * 0.5;
    float pick = backgroundHash(cell, ubuf.seed);
    float index = floor(4.0 * backgroundHash(cell, ubuf.seed + 1.0));
    vec3 front = pigment(index);
    vec3 back = pigment(mod(index + 1.0 + floor(2.95 * pick), 4.0));
    float phase = 6.283185 * backgroundHash(cell, ubuf.seed + 2.0);
    float swing = sin(bgTime() * 2.0 + phase) * clamp(ubuf.swing, 0.0, 4.0);
    float angle = 1.570796 * floor(4.0 * pick) + swing;
    vec2 r = mat2(cos(angle), -sin(angle), sin(angle), cos(angle)) * q;
    float disc = cover(length(q) - radius, aa);
    vec3 color = ubuf.paper;
    if (pick < 0.28) {
        // Counterweighted half discs with a moving pivot.
        vec3 halves = mix(front, back, smoothstep(-aa, aa, r.x));
        color = mix(color, halves, disc);
        color = mix(color, ubuf.paper, cover(length(r - vec2(0.20, 0.0)) - 0.115, aa));
    } else if (pick < 0.52) {
        // Nested arches, with a sliding base.
        vec2 arch = vec2(q.x, min(q.y - 0.13 * swing, 0.0));
        float d = length(arch);
        color = mix(color, front, cover(d - radius, aa));
        color = mix(color, ubuf.paper, cover(d - radius * 0.71, aa));
        color = mix(color, back, cover(d - radius * 0.51, aa));
    } else if (pick < 0.78) {
        float band = abs(fract((r.y + 0.5) * 5.0) - 0.5);
        color = mix(color, front, cover(band - 0.29, aa * 5.0) * disc);
        color = mix(color, back, cover(r.x, aa) * disc);
    } else {
        vec2 slide = vec2(swing * 0.18, 0.0);
        color = mix(front, back, cover(length(q + slide) - radius * 0.61, aa));
        color = mix(color, ubuf.paper, cover(length(q - slide) - radius * 0.31, aa));
    }
    float tile = cover(max(abs(q.x), abs(q.y)) - radius, aa);
    fragColor = bgFinish(mix(ubuf.paper, color, tile));
}
