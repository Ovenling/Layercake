#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float aurora;
    float trees;
    float stars;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 sky;
    vec3 pine;
    vec3 mint;
    vec3 violet;
} ubuf;
#include "graphic_background.glsl"

void main() {
    vec2 p = bgPosition();
    float aa = 0.8 / bgResolution().y;
    float t = bgTime();
    vec3 color = ubuf.sky + ubuf.violet * 0.32 * exp(-abs(p.y - 0.18) * 5.0);
    vec2 grid = p * 27.0;
    float id = backgroundHash(floor(grid), ubuf.seed);
    vec2 star = fract(grid) - 0.18 - 0.64 * vec2(id, fract(id * 37.0));
    float spark = 1.0 - smoothstep(0.0, 0.045 + aa * 27.0, length(star));
    color += spark * id * id * clamp(ubuf.stars, 0.0, 2.0) * (0.73 + 0.27 * sin(t * 4.0 + id * 91.0));

    // Curtains have a sharp lower edge and taper upwards along magnetic rays.
    for (int i = 0; i < 3; ++i) {
        float layer = float(i);
        float x = p.x - p.y * (0.22 - 0.23 * p.x) + 0.5 * layer;
        float u = 2.3 * x + 0.23 * t + layer;
        float folds = sin(3.4 * u + 1.2 * sin(u + t)) * 0.06 + 0.046 * cos(1.37 * u - t);
        float y = -p.y + folds + 0.04 - 0.115 * layer;
        float vertical = exp(-abs(y) * 7.5) * smoothstep(-0.047, 0.016, y);
        float rays = backgroundNoise(vec2(76.0 * x + t, 0.53 * t + layer), ubuf.seed);
        float veil = vertical * (0.53 + rays * 0.74) * (0.7 + 0.3 * cos(u * 2.7 + t));
        vec3 hue = mix(ubuf.mint, ubuf.violet, smoothstep(0.01, 0.24, y + 0.07 * layer));
        color += hue * veil * clamp(ubuf.aurora, 0.0, 2.0);
    }

    for (int i = 0; i < 4; ++i) {
        float layer = float(i);
        float f = 22.0 - 5.65 * layer;
        float u = p.x * f + layer * 0.33;
        float pick = backgroundHash(vec2(floor(u), layer), ubuf.seed);
        float dx = fract(u) - 0.5;
        float h = (0.12 + pick * 0.13 + 0.093 * layer + 0.24 * abs(p.x - dx / f))
                * clamp(ubuf.trees, 0.0, 1.7);
        float root = 0.31 + 0.089 * layer;
        float v = 6.0 * (root - p.y) / max(h, 0.001);
        float tier = clamp(floor(v), 0.0, 5.0);
        float r = 0.49 * (1.0 - 0.13 * tier - 0.35 * (v - tier));
        float edge = (abs(dx) - r) / f;
        float forest = min(root - p.y, max(edge, root - h - p.y));
        vec3 pine = ubuf.pine * (1.0 - 0.19 * layer) + ubuf.mint * (0.095 - 0.031 * layer);
        color = mix(color, pine, 1.0 - smoothstep(-aa, aa, forest));
    }
    fragColor = bgFinish(color);
}
