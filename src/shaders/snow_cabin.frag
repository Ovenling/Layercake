#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float snow;
    float windows;
    float cabin_x;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 sky;
    vec3 ice;
    vec3 wood;
    vec3 fire;
} ubuf;
#include "graphic_background.glsl"

float shape(float d) {
    float aa = 0.75 / bgResolution().y;
    return 1.0 - smoothstep(-aa, aa, d);
}

void main() {
    vec2 p = bgPosition();
    float t = bgTime();
    vec3 color = mix(ubuf.sky, ubuf.ice, smoothstep(-0.56, 0.28, p.y));
    float snow = clamp(ubuf.snow, 0.0, 2.0);
    vec2 q = vec2((v_uv.x - ubuf.cabin_x) * bgResolution().x / bgResolution().y, p.y - 0.13);

    for (int i = 0; i < 3; ++i) {
        float row = float(i);
        float frequency = 10.0 - row * 2.4;
        float u = p.x * frequency + row * 12.0;
        float id = backgroundHash(vec2(floor(u), row), ubuf.seed);
        float root = 0.083 + 0.061 * row + 0.047 * sin(p.x * 6.0 + row);
        // Anchor all branches to the trunk, even on sloping snowdrifts.
        float dx = fract(u) - 0.5;
        float foot = 0.12 + 0.061 * row + 0.047 * sin((p.x - dx / frequency) * 6.0 + row);
        float height = (0.18 + 0.31 * id) * smoothstep(0.03, 0.43, abs(q.x - dx / frequency));
        float y = (foot - p.y) / max(height, 0.001);
        float tier = clamp(floor(4.0 * y), 0.0, 3.0);
        float r = 0.46 * (1.0 - 0.163 * tier - 0.511 * (4.0 * y - tier));
        float edge = (abs(dx) - r) / frequency;
        vec3 pine = mix(ubuf.ice, ubuf.sky, 0.45 + 0.26 * row);
        pine = mix(pine, ubuf.ice, 0.42 * smoothstep(0.76, 0.93, 4.0 * y - tier));
        color = mix(color, pine, shape(max(edge, p.y - foot)));
        color = mix(color, ubuf.ice * (0.73 + 0.11 * row), shape(root - p.y));
    }

    // A log cabin with a snowy gable, smoking chimney and window mullions.
    float smoke = max(0.0, -q.y - 0.266);
    float plume = q.x - 0.073 - smoke * (0.34 + 0.17 * sin(smoke * 24.0 - t * 4.0));
    color = mix(color, ubuf.ice, 0.68 * shape(-smoke) * exp(-abs(plume) / (0.014 + smoke * 0.15))
              * exp(-smoke * 5.0) * step(0.001, smoke));
    color = mix(color, ubuf.wood, shape(max(abs(q.x - 0.073) - 0.017, abs(q.y + 0.20) - 0.066)));
    float slope = q.y + 0.238 - abs(q.x) * 0.94;
    float wall = max(abs(q.x) - 0.138, max(q.y - 0.085, -slope));
    color = mix(color, ubuf.wood * (0.86 + 0.14 * sin(q.y * 347.0)), shape(wall));
    color = mix(color, ubuf.wood * 0.65, shape(max(abs(slope) - 0.029, abs(q.x) - 0.167)));
    color = mix(color, ubuf.ice, shape(max(abs(slope + 0.024) - 0.020, abs(q.x) - 0.174)));
    vec2 w = vec2(abs(q.x) - 0.066, q.y + 0.014);
    float pane = max(max(abs(w.x) - 0.036, abs(w.y) - 0.043), 0.003 - min(abs(w.x), abs(w.y)));
    float light = clamp(ubuf.windows, 0.0, 2.0) * (0.95 + 0.05 * sin(t * 7.0));
    color += ubuf.fire * light * (shape(pane) + 0.58 * exp(-length(w) * 21.0));
    float drift = 0.21 + 0.048 * sin(p.x * 4.1 - 0.47);
    color = mix(color, ubuf.ice + ubuf.fire * light * exp(-length(q * vec2(1.0, 0.61)) * 10.0) * 0.48,
                shape(drift - p.y));

    for (int i = 0; i < 3; ++i) {
        float layer = float(i);
        float f = 7.0 + 6.0 * layer;
        vec2 grid = p * f - vec2(t * 0.53, t * (2.6 + layer));
        float id = backgroundHash(floor(grid), ubuf.seed + layer);
        vec2 flake = fract(grid) - 0.5 - vec2(0.27 * sin(t * 3.0 + id * 31.0), 0.64 * (id - 0.5));
        float mask = shape((length(flake) - 0.016 - 0.035 * id) / f);
        color = mix(color, vec3(1), mask * clamp(snow * (1.0 - 0.22 * layer), 0.0, 1.0));
    }
    fragColor = bgFinish(color);
}
