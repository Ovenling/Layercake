#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float ears;
    float gusts;
    float sun_radius;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 sky;
    vec3 haze;
    vec3 straw;
    vec3 earth;
} ubuf;
#include "graphic_background.glsl"

void main() {
    vec2 p = bgPosition();
    float aa = 0.72 / bgResolution().y;
    float t = bgTime();
    float gusts = clamp(ubuf.gusts, 0.0, 1.6);
    vec3 color = mix(ubuf.sky, ubuf.haze, smoothstep(-0.52, 0.05, p.y));
    float cloud = backgroundFbm(p * vec2(4.1, 25.0) - vec2(0.73 * t, 0), ubuf.seed);
    color = mix(color, ubuf.haze, smoothstep(0.54, 0.72, cloud) * 0.66);
    float r = length(p - vec2(0.22, -0.17));
    float radius = clamp(ubuf.sun_radius, 0.0, 0.25);
    float disk = 1.0 - smoothstep(radius - aa, radius + aa, r);
    color += vec3(1.0, 0.85, 0.51) * (0.74 * disk + 0.60 * exp(-7.2 * r));
    for (int i = 0; i < 3; ++i) {
        float row = float(i);
        float crest = 0.026 + 0.066 * row + 0.037 * cos(6.8 * p.x - row * 1.36);
        float swath = sin(14.0 * p.x - t * 2.6 + row + p.y * 31.0);
        vec3 gold = mix(ubuf.earth, ubuf.straw, (i == 2 ? 0.79 : 0.33) + 0.11 * gusts * swath);
        color = mix(color, gold, smoothstep(-aa, aa, p.y - crest));
    }

    // Work in the curved stalk's local frame. Test neighboring columns so
    // the awns can lean across a cell boundary without being clipped.
    for (int i = 0; i < 4; ++i) {
        float row = float(i);
        float size = 0.049 + 0.015 * row * row;
        float cell = p.x / size + row * 7.4;
        for (int j = -1; j <= 1; ++j) {
            float column = floor(cell) + float(j);
            float pick = backgroundHash(vec2(column, row), ubuf.seed);
            float top = 0.078 + 0.022 * row - size * (1.03 + 0.81 * pick);
            float y = (p.y - top) / size;
            float wind = 0.28 + 0.29 * gusts * sin(6.0 * size * column - 2.6 * t + pick);
            float bend = max(0.0, 1.0 - y * 0.41);
            float x = cell - column - 0.31 - 0.33 * pick - wind * bend * bend;
            float stem = max(abs(x) - 0.017, 0.15 - y);
            float edge = aa / size;
            float shade = 0.33 + 0.31 * pick + 0.16 * sin(0.91 * row + 3.0 * wind);
            vec3 straw = mix(ubuf.earth, ubuf.straw, shade);
            color = mix(color, straw, 1.0 - smoothstep(-edge, edge, stem));
            float offset = y - 0.056 * sign(x) - 0.64 * (0.12 - abs(x));
            float grain = fract(offset * 8.0) - 0.5;
            float kernel = length(vec2((abs(x) - 0.051) / 0.073, grain / 0.49)) - 1.0;
            float head = max(kernel * 0.061, max(-y, y - 0.88) + 0.92 * abs(x));
            float awn = max(abs(x) - 0.005, abs(y) - 0.22);
            float cover = 1.0 - smoothstep(-edge, edge, min(head, awn));
            vec3 glint = mix(straw, ubuf.straw * 1.19, 0.40 - 0.27 * sign(x));
            color = mix(color, glint, cover * clamp(ubuf.ears, 0.0, 1.0));
        }
    }
    fragColor = bgFinish(color);
}
