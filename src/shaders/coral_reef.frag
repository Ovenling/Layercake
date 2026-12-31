#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float shafts;
    float coral_height;
    float fish;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 deep;
    vec3 surface;
    vec3 coral;
    vec3 shoal;
} ubuf;
#include "graphic_background.glsl"

float branch(vec2 p, vec2 base, vec2 tip) {
    vec2 limb = tip - base;
    return length(p - base - limb * clamp(dot(p - base, limb) / dot(limb, limb), 0.0, 1.0));
}

void main() {
    vec2 p = bgPosition();
    float aa = 0.72 / bgResolution().y;
    float t = bgTime();
    float u = (p.x + 0.21) / (1.0 + 0.8 * v_uv.y);
    float caustic = backgroundFbm(vec2(u * 8.4 + t * 0.37, t * 0.63), ubuf.seed);
    vec3 color = mix(ubuf.surface, ubuf.deep, smoothstep(-0.62, 0.43, p.y));
    color += vec3(0.68, 1.0, 0.94) * pow(caustic, 3.0) * exp(-v_uv.y * 2.0) * clamp(ubuf.shafts, 0.0, 2.0);
    vec2 dust = p * 22.0 + vec2(-t * 0.83, t * 2.9);
    float pick = backgroundHash(floor(dust), ubuf.seed);
    float bubble = length(fract(dust) - 0.22 - 0.56 * vec2(pick, fract(pick * 37.0)));
    color += ubuf.surface * smoothstep(0.68, 1.0, pick) * (1.0 - smoothstep(0.014, 0.061, bubble));

    // Schools drift at different speeds; local tail width follows a fin beat.
    for (int i = 0; i < 2; ++i) {
        float layer = float(i);
        float f = 4.1 + layer * 2.6;
        vec2 grid = p * vec2(f, 1.6 * f) - vec2(t * (0.84 + layer * 0.31), 0.0);
        float id = backgroundHash(floor(grid), ubuf.seed + layer);
        vec2 q = fract(grid) - 0.5 - vec2(0.34 * (id - 0.5), 0.21 * sin(19.0 * id + 3.0 * t));
        float body = length(q * vec2(1.0, 1.44)) - 0.20;
        float fin = max(abs(q.y) + q.x + 0.15, -q.x - 0.295 - 0.028 * sin(12.0 * t + id));
        float school = 1.0 - smoothstep(0.17, 0.40, abs(p.y + 0.06 - 0.12 * sin(p.x * 4.0 - t)));
        float fish = (1.0 - smoothstep(-aa * f, aa * f, min(body, fin))) * step(0.48, id);
        vec3 scales = mix(ubuf.shoal, ubuf.deep, smoothstep(0.054, 0.071, abs(q.x)) * 0.29);
        float eye = length(q - vec2(0.117, -0.027));
        scales = mix(ubuf.deep, scales, smoothstep(0.018, 0.026 + aa * f, eye));
        color = mix(color, scales, fish * school * clamp(ubuf.fish, 0.0, 1.0));
    }

    for (int i = 0; i < 3; ++i) {
        float row = float(i);
        float size = 0.105 + row * 0.069;
        float x = p.x / size + row * 0.38;
        float id = backgroundHash(vec2(floor(x), row), ubuf.seed);
        float base = 0.30 + 0.083 * row - 0.12 * abs(p.x) + 0.028 * sin(p.x * 11.0 + row);
        float height = (0.56 + 0.50 * id) * clamp(ubuf.coral_height, 0.0, 2.0);
        vec2 q = vec2(fract(x) - 0.5, (base - p.y) / (size * max(height, 0.001)));
        q.x += 0.049 * sin(q.y * 7.0 + t * 2.1 + id * 9.0) * min(1.0, abs(q.y));
        float d = branch(q, vec2(0), vec2(0, 1.02)) - 0.055;
        // Alternating branch heights leave open gaps between the forks.
        vec2 side = vec2(abs(q.x), q.y + 0.067 * sign(q.x) * sin(id * 19.0));
        for (int j = 0; j < 3; ++j) {
            float v = float(j) * 0.30;
            vec2 fork = vec2(0.31 - 0.19 * v, 0.27 + v);
            vec2 tip = fork + vec2(0.042, 0.081 + id * 0.071);
            d = min(d, branch(side, vec2(0, 0.07 + v), fork) - 0.046);
            d = min(d, branch(side, fork, tip) - 0.039);
        }
        float mask = min(base - p.y, max(d * size, (0.001 - height) * size));
        vec3 tint = mix(ubuf.deep, ubuf.coral, 0.12 + 0.41 * row);
        float shade = 0.86 + (0.31 * id - 0.074) * smoothstep(0.0, 0.17, base - p.y);
        color = mix(color, tint * shade, 1.0 - smoothstep(-aa, aa, mask));
    }
    fragColor = bgFinish(color);
}
