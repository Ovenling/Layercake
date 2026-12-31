#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float windows;
    float travel;
    float moon_size;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 sky;
    vec3 mist;
    vec3 iron;
    vec3 enamel;
    vec3 lamp;
} ubuf;
#include "graphic_background.glsl"

float shape(float d) {
    float aa = 0.75 / bgResolution().y;
    return 1.0 - smoothstep(-aa, aa, d);
}

float box(vec2 p, vec2 radius) {
    vec2 edge = abs(p) - radius;
    return max(edge.x, edge.y);
}

void main() {
    vec2 p = bgPosition();
    float t = bgTime();
    float travel = clamp(ubuf.travel, 0.0, 2.0);
    float windows = clamp(ubuf.windows, 0.0, 2.0);
    float moon = clamp(ubuf.moon_size, 0.0, 0.28);
    float drift = 0.038 * t * travel;
    vec2 star = p * 19.0;
    float seed = backgroundHash(star, ubuf.seed);
    vec2 q = fract(star) - 0.5 - 0.7 * (vec2(seed, fract(seed * 37.0)) - 0.5);
    vec3 color = mix(ubuf.sky, ubuf.mist, smoothstep(-0.51, 0.19, p.y));
    color += ubuf.mist * shape(length(q) / 19.0 - 0.0013) * step(0.64, seed);
    float mx = -min(0.32, 0.18 * bgResolution().x / bgResolution().y);
    float disc = length(p - vec2(mx, -0.264)) - moon;
    vec3 light = mix(vec3(1), ubuf.mist, 0.21);
    color += light * exp(-14.0 * abs(disc)) * 0.38 * smoothstep(0.0, 0.04, moon);
    color = mix(color, light, shape(disc) * step(0.0001, moon));
    float cloud = backgroundFbm(p * vec2(3, 32) + vec2(0.26 * t, 0), ubuf.seed);
    color = mix(color, ubuf.mist, smoothstep(0.55, 0.84, cloud) * 0.43);

    // Peaks, snow caps and foothills slide past at different depths.
    for (int i = 0; i < 4; ++i) {
        float row = float(i);
        float x = p.x + drift * (0.25 + 0.65 * row);
        float f = backgroundFbm(vec2(x * 3.4, 3.0 * row), ubuf.seed + 1.0);
        float ridge = 0.069 + 0.112 * row - 0.33 * f + 0.06 * sin(x * 9.0 + row);
        vec3 face = mix(ubuf.mist, ubuf.iron, 0.30 + row * 0.18);
        float cap = 0.046 - (p.y - ridge) - 0.027 * sin(x * 60.0);
        if (i == 0) face = mix(face, light, 0.56 * smoothstep(0.0, 0.008, cap));
        color = mix(color, face, shape(ridge - p.y));
    }

    // Parallel ribs of a masonry viaduct.
    float x = p.x + 3.5 * drift;
    vec2 arch = vec2(mod(x, 0.37) - 0.185, min(p.y - 0.337, 0.0));
    float radius = length(arch);
    float wall = max(0.131 - p.y, 0.154 - radius);
    float band = shape(radius - 0.169) + shape(abs(p.y - 0.148) - 0.005);
    color = mix(color, ubuf.iron * (1.1 + 0.66 * band), shape(wall));
    color = mix(color, ubuf.iron, shape(abs(p.y - 0.126) - 0.007));

    // Follow the passing carriages with the camera. Window lights and
    // passenger silhouettes stay attached to their carriage as it moves.
    float u = (p.x - 0.32 * t * travel) / 0.432;
    q = vec2((fract(u) - 0.5) * 0.432, p.y - 0.053);
    float tire = length(vec2(abs(abs(q.x) - 0.147) - 0.022, q.y - 0.052));
    float coupler = abs(q.y - 0.025) - 0.007;
    color = mix(color, ubuf.iron, shape(min(tire - 0.016, coupler)));
    float body = box(q, vec2(0.197, 0.035));
    vec2 edge = max(abs(q) - vec2(0.197, 0.035), 0.0);
    body = min(body, length(edge) - 0.010);
    vec3 paint = mix(ubuf.enamel, ubuf.iron, shape(-q.y - 0.036));
    paint = mix(paint, ubuf.iron, shape(abs(q.y + 0.008) - 0.025) * 0.8);
    paint = mix(paint, ubuf.lamp, shape(abs(q.y - 0.026) - 0.0025));
    float col = q.x / 0.048 + 4.0;
    float id = backgroundHash(vec2(floor(u), floor(col)), ubuf.seed);
    vec2 pane = vec2((fract(col) - 0.5) * 0.048, q.y + 0.008);
    float glass = max(box(pane, vec2(0.018, 0.016)), abs(q.x) - 0.192);
    float head = length(pane - vec2(0.007, 0.004)) - 0.006;
    float seat = min(head, length(pane - vec2(0.007, 0.019)) - 0.011);
    float lit = windows * (0.48 + 0.52 * id) * (1.0 - 0.84 * shape(seat) * step(0.52, id));
    paint = mix(paint, ubuf.lamp * lit, shape(glass));
    color = mix(color, paint, shape(body));
    color += ubuf.lamp * windows * 0.12 * exp(-abs(q.y + 0.008) * 24.0);

    float post = mod(x + 0.28, 0.89) - 0.445;
    float pole = box(vec2(post, p.y - 0.011), vec2(0.005, 0.115));
    float bar = box(vec2(post, p.y + 0.086), vec2(0.031, 0.004));
    float wire = abs(p.y + 0.086 - 0.045 * abs(post) * (0.89 - abs(post))) - 0.0013;
    color = mix(color, ubuf.iron, shape(min(pole, min(bar, wire))));
    fragColor = bgFinish(color);
}
