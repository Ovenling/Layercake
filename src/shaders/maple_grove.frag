#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float foliage;
    float leaves;
    float breeze;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 sky;
    vec3 bark;
    vec3 gold;
    vec3 scarlet;
} ubuf;
#include "graphic_background.glsl"

void main() {
    vec2 p = bgPosition();
    float t = bgTime();
    float aa = 0.75 / bgResolution().y;
    float wind = clamp(ubuf.breeze, 0.0, 2.0);
    float foliage = clamp(ubuf.foliage, 0.0, 1.5);
    float light = exp(-3.5 * length(p - vec2(0.07, -0.09)));
    vec3 color = ubuf.sky * (0.86 + 0.28 * light);
    float carpet = backgroundFbm(p * vec2(11, 62), ubuf.seed);
    vec3 ground = mix(ubuf.scarlet, ubuf.gold, carpet);
    color = mix(color, ground, smoothstep(0.04, 0.50, p.y));

    // Stagger taller trunks at each side of a clearing.
    for (int i = 0; i < 4; ++i) {
        float row = float(i);
        float spacing = 0.094 + row * 0.069;
        float u = p.x / spacing + 0.32 * row + 0.71;
        float id = backgroundHash(vec2(floor(u), row), ubuf.seed);
        float x = fract(u) - 0.5 + (id - 0.5) * 0.42;
        float center = p.x - x * spacing;
        float base = 0.10 + 0.084 * row + id * 0.12;
        float height = base - p.y;
        float clear = smoothstep(0.04, 0.32, abs(p.x - 0.07));
        float lean = sin(id * 19.0 + height * 4.0);
        x += 0.083 * lean + wind * 0.014 * height * sin(2.0 * t + id * 5.0);
        float radius = 0.037 + id * 0.048 + 0.055 * exp(-max(height, 0.0) * 19.0);
        float trunk = abs(x) - radius * (1.0 - 0.52 * height);
        float fork = abs(abs(x) - max(height - 0.29, 0.0) * 0.68) - 0.031;
        float wood = 1.0 - smoothstep(-aa, aa, max(min(trunk, fork) * spacing, -height));
        vec3 bark = ubuf.bark + ubuf.scarlet * smoothstep(-0.04, 0.04, x) * 0.24;
        float opening = smoothstep(0.08, 0.225, abs(center - 0.07));
        float opacity = (0.14 + row * 0.28) * mix(1.0, opening, row / 3.0);
        color = mix(color, bark, wood * opacity);
        float textureNoise = backgroundFbm(p * 16.0 + vec2(t * 0.27 * wind, row * 3.1), ubuf.seed);
        float canopy = -0.35 + 0.33 * clear - row * 0.055 + (textureNoise - 0.5) * 0.38;
        float cover = 1.0 - smoothstep(-0.02, 0.02, p.y - canopy + (1.0 - foliage) * 0.55);
        vec3 pigment = mix(ubuf.gold, ubuf.scarlet, clamp(0.32 * row + 0.45 - 0.6 * textureNoise, 0.0, 1.0));
        color = mix(color, pigment * (1.12 - 0.14 * row), cover * min(1.0, foliage));
    }

    // Two falling layers, each leaf spinning around its own stem.
    for (int i = 0; i < 2; ++i) {
        float f = 4.0 + float(i) * 4.5;
        vec2 grid = p * f - vec2(t * 0.32 * wind, t * (1.2 + float(i) * 0.5));
        float id = backgroundHash(floor(grid), ubuf.seed + float(i));
        float a = t * (1.0 + id * 3.0) + id * 57.0;
        vec2 q = fract(grid) - 0.5 - vec2(0.22 * sin(a), 0.50 * (id - 0.5));
        q = mat2(cos(a), -sin(a), sin(a), cos(a)) * q;
        q.x /= 0.81 + 0.40 * cos(a * 1.7);
        float angle = atan(q.x, -q.y + 0.00001);
        float tips = pow(0.5 + 0.5 * cos(angle * 6.0), 2.0);
        float r = (0.064 + 0.062 * tips) * (0.65 + 0.35 * cos(angle));
        float leaf = min(length(q) - r, max(abs(q.x) - 0.007, abs(q.y - 0.034) - 0.05));
        float mask = 1.0 - smoothstep(-aa * f, aa * f, leaf);
        vec3 tint = mix(ubuf.scarlet, ubuf.gold, smoothstep(0.31, 0.66, id));
        color = mix(color, tint, mask * (1.0 - step(ubuf.leaves, id)));
    }
    fragColor = bgFinish(color);
}
