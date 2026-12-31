#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float face_light;
    float tower_x;
    float rate;
    float time;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 sky;
    vec3 fog;
    vec3 stone;
    vec3 copper;
    vec3 ivory;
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

float hand(vec2 q, float angle, float reach, float width) {
    vec2 direction = vec2(sin(angle), -cos(angle));
    float d = clamp(dot(q, direction), -0.012, reach);
    return length(q - direction * d) - width;
}

void main() {
    vec2 p = bgPosition();
    float t = bgTime();
    float rate = clamp(ubuf.rate, 0.0, 4.0);
    float power = clamp(ubuf.face_light, 0.0, 1.8);
    float aspect = bgResolution().x / bgResolution().y;
    float center = (clamp(ubuf.tower_x, 0.0, 1.0) - 0.5) * aspect;
    vec3 color = mix(ubuf.sky, ubuf.fog, smoothstep(-0.48, 0.31, p.y));
    vec2 star = p * 11.0;
    float id = backgroundHash(star, ubuf.seed);
    vec2 ray = (fract(star) - 0.5 - 0.63 * (vec2(fract(id * 23.0), id) - 0.5)) / 11.0;
    float spark = min(abs(ray.x), abs(ray.y)) + length(ray) * 0.14;
    color += ubuf.ivory * shape(spark - 0.0015) * step(0.61, id) * (0.66 + 0.28 * sin(4.0 * t + 28.0 * id));
    vec2 crescent = p - vec2(-0.197 * aspect, -0.238);
    float moon = max(length(crescent) - 0.068, 0.068 - length(crescent - vec2(0.037, -0.021)));
    color = mix(color, ubuf.ivory, shape(moon));
    color += ubuf.ivory * 0.18 * exp(-11.0 * length(crescent));

    // Mist blows between successive rows of steeply pitched slate roofs.
    for (int i = 0; i < 3; ++i) {
        float row = float(i);
        float cell = 0.105 + 0.076 * row;
        float u = p.x / cell + 0.361 * row;
        float lot = backgroundHash(vec2(u, row), ubuf.seed);
        float x = abs(fract(u) - 0.5);
        float y = p.y - 0.058 - row * 0.145 + 0.25 * lot;
        float pitch = 1.2 + 1.22 * lot;
        float roof = (x * pitch - 0.49) * cell - y;
        vec3 wall = mix(ubuf.stone, ubuf.fog, 0.34 - row * 0.17);
        wall *= 1.0 - 0.31 * shape(y - cell * 0.51);
        float pane = box(vec2(x - 0.19, mod(y / cell, 0.42) - 0.21), vec2(0.044, 0.087));
        wall += ubuf.ivory * (0.47 * shape(pane * cell) * step(cell * 0.5, y) * step(0.53, lot));
        color = mix(color, wall, shape(roof));
        float wisp = backgroundFbm(vec2(3.1 * p.x - t * (0.21 + row * 0.14), p.y * 18.0 + row), ubuf.seed);
        color = mix(color, ubuf.fog, 0.55 * smoothstep(0.45, 0.83, wisp));
    }

    vec2 q = p - vec2(center, -0.037);
    float x = abs(q.x);
    float panel = max(x - 0.137, -q.y - 0.162);
    float roof = max(1.39 * x - q.y - 0.356, q.y + 0.14);
    float spire = box(q + vec2(0, 0.34), vec2(0.003, 0.073));
    vec3 masonry = ubuf.stone * (0.81 + 0.31 * step(0.116, x) + 0.13 * step(0.0, q.x));
    float flute = abs(mod(q.x + 0.0225, 0.045) - 0.0225);
    float lancet = max(flute - 0.011, 0.224 + 1.64 * flute - q.y);
    masonry = mix(masonry, ubuf.ivory, shape(lancet) * 0.59 * power);
    color = mix(color, masonry, shape(min(panel, min(roof, spire))));
    float cornice = box(vec2(q.x, abs(q.y) - 0.15), vec2(0.157, 0.007));
    float ridge = max(abs(1.39 * x - q.y - 0.356) - 0.006, q.y + 0.141);
    float finial = length(q + vec2(0, 0.399)) - 0.011;
    color = mix(color, ubuf.copper, shape(min(finial, min(cornice, ridge))));

    // The hour hand gains one full turn for every twelve minute-hand turns.
    float radius = length(q);
    color = mix(color, ubuf.copper, shape(radius - 0.126));
    vec3 dial = mix(ubuf.stone, ubuf.ivory, power * (0.96 - radius * 1.35));
    color = mix(color, dial, shape(radius - 0.114));
    color += ubuf.ivory * 0.21 * power * exp(-15.0 * abs(radius - 0.103));
    float angle = radius > 0.001 ? atan(q.x, -q.y) : 0.0;
    float ticks = abs(fract(angle * 9.549297 + 0.5) - 0.5);
    float hour = step(0.93, cos(angle * 12.0));
    float marks = max(abs(radius - 0.097) - 0.004 - 0.006 * hour, ticks * 0.010 - 0.00085 - 0.001 * hour);
    float minute = 1.047198 + 1.32 * t * rate;
    float hourAngle = minute / 12.0 - 1.047198;
    if (ubuf.time >= 0.0) {
        minute = 6.2831853 * mod(ubuf.time, 3600.0) / 3600.0;
        hourAngle = 6.2831853 * mod(ubuf.time, 43200.0) / 43200.0;
    }
    float hands = min(hand(q, minute, 0.088, 0.0034), hand(q, hourAngle, 0.061, 0.0053));
    color = mix(color, ubuf.sky, shape(min(marks, hands)));
    color = mix(color, ubuf.copper, shape(radius - 0.008));
    fragColor = bgFinish(color);
}
