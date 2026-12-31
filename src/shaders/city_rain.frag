#version 440
#extension GL_GOOGLE_include_directive : require
#include "background_noise.glsl"
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float horizon;
    float skyline;
    float rain;
    float reflections;
    float speed;
    float time_offset;
    float seed;
    vec3 sky;
    vec3 fog;
    vec3 tower;
    vec3 neon;
    vec3 signage;
} ubuf;

float streaks(vec2 p, float t, float aa, float seed) {
    vec2 q = vec2((p.x + p.y * 0.18) * 48.0, (p.y - t) * 6.0);
    float id = backgroundHash(floor(q), seed);
    float dx = abs(fract(q.x) - 0.15 - 0.7 * id);
    float dy = abs(fract(q.y) - 0.5);
    float width = max(0.022, aa * 42.0);
    return id * id * (1.0 - smoothstep(0.0, width, dx)) * (0.022 / width)
         * (1.0 - smoothstep(0.0, 0.04 + id * 0.24, dy));
}

void main() {
    vec2 res = max(ubuf.layercake_resolution, vec2(1));
    vec2 p = vec2((v_uv.x - 0.5) * res.x / res.y, v_uv.y);
    float aa = 1.0 / res.y;
    float t = ubuf.layercake_time * ubuf.speed + ubuf.time_offset;
    float horizon = clamp(ubuf.horizon, 0.15, 0.94);
    float depth = max(0.0, p.y - horizon);
    float rain = clamp(ubuf.rain, 0.0, 2.0);
    // Fold the same skyline across the waterline and break its reflection
    // with short, horizontally stretched ripples.
    float ripple = backgroundNoise(vec2(p.x * 22.0 - t, p.y * 198.0 - t * 3.4), ubuf.seed);
    float distortion = (ripple - 0.5) * smoothstep(0.0, 0.055, depth);
    float x = p.x + distortion * (0.043 + depth * 0.24);
    float y = abs(p.y - horizon) + distortion * 0.18;
    float cloud = backgroundFbm(vec2(x * 3.5 - t * 0.25, y * 9.0), ubuf.seed);
    vec3 color = mix(ubuf.sky, ubuf.fog, exp(-y * 3.1) * (0.8 + cloud * 0.7));
    color += ubuf.neon * 0.22 * exp(-length(vec2(x + 0.41, y - 0.21)) * 2.7);
    float skyline = clamp(ubuf.skyline, 0.0, 2.0);
    for (int i = 0; i < 3; ++i) {
        float layer = float(i);
        float size = 0.049 + layer * 0.044;
        float u = x / size + 17.38 * layer;
        float cell = floor(u);
        float id = backgroundHash(vec2(cell, layer), ubuf.seed);
        float tint = backgroundHash(vec2(cell, layer + 9.0), ubuf.seed);
        float width = 0.32 + 0.16 * tint;
        float height = skyline * (0.078 + id * id * 0.42) * (1.0 - layer * 0.17);
        float dx = fract(u) - 0.5;
        float pixel = aa / size;
        float side = smoothstep(-pixel, pixel, width - abs(dx));
        float roof = height + size * step(abs(dx), 0.18) * 0.13 * step(0.47, id);
        float building = side * smoothstep(-aa, aa, roof - y);
        vec3 light = mix(ubuf.signage, ubuf.neon, step(0.47, tint));
        vec3 wall = mix(ubuf.tower, ubuf.fog, 0.35 - layer * 0.16);
        wall *= 0.84 + 0.32 * step(0.17, dx);
        vec2 grid = vec2((dx + 0.5) * 8.0, y / size * 9.0);
        float lit = backgroundHash(floor(grid) + vec2(cell * 9.0, 87.0 * layer), ubuf.seed);
        vec2 f = abs(fract(grid) - 0.5);
        vec2 window = 1.0 - smoothstep(vec2(0.14, 0.08), vec2(0.36, 0.23), f);
        float windows = mix(window.x * window.y, 0.16, smoothstep(0.38, 1.0, pixel * 9.0));
        wall += light * windows * step(0.68, lit) * (0.34 + layer * 0.21);
        // Vertical tubes and roof signs share each tower's neon colour.
        float tube = abs(dx + width - 0.085);
        float lamp = min(tube, abs(y - height + 0.013) / size);
        float emission = exp(-lamp * 15.0) + 0.7 * (1.0 - smoothstep(0.0, pixel + 0.024, lamp));
        float pulse = 0.91 + 0.09 * sin(t * 4.5 + id * 57.0);
        wall += light * emission * pulse * step(0.34, id) * (0.21 + layer * 0.37);
        color = mix(color, wall, building * step(aa, height));
    }
    vec3 wet = ubuf.tower * 0.72 + color * (0.36 + ripple) * clamp(ubuf.reflections, 0.0, 2.0);
    color = mix(color, wet, smoothstep(horizon - aa, horizon + aa, p.y));
    color += ubuf.fog * (0.32 * exp(-abs(p.y - horizon) * 21.0));
    float drops = streaks(p, t, aa, ubuf.seed) + 0.61 * streaks(p * 1.67, t * 1.3, aa * 1.67, ubuf.seed + 1.0);
    color += mix(ubuf.neon, vec3(1), 0.68) * drops * rain * 0.62;
    fragColor = vec4(clamp(color, 0.0, 1.0), 1.0) * ubuf.layercake_opacity;
}
