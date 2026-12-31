#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float tendrils;
    float pulse;
    float plankton;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 abyss;
    vec3 water;
    vec3 bell;
    vec3 light;
} ubuf;
#include "graphic_background.glsl"

// The origin is the base of the bell. Delay the pulse down each tentacle
// so the tips follow the contraction after the rim has already opened.
vec3 jelly(vec3 water, vec2 p, vec2 center, float size, float phase, float depth) {
    float t = bgTime();
    float a = 3.6 * t + phase;
    float pulse = clamp(ubuf.pulse, 0.0, 1.5);
    float beat = pulse * (sin(a) + 0.26 * sin(2.0 * a));
    center += size * vec2(0.24 * sin(t + phase), 0.20 * cos(1.6 * t + phase) + 0.056 * beat);
    vec2 q = (p - center) / size;
    float tilt = 0.24 * sin(t + phase) + 0.13;
    q = mat2(cos(tilt), -sin(tilt), sin(tilt), cos(tilt)) * q;
    float aa = 0.72 / (size * bgResolution().y);
    float width = 1.0 + 0.12 * beat;
    float h = 0.82 - 0.095 * beat;
    vec3 tint = mix(ubuf.bell, ubuf.light, 0.5 + 0.4 * cos(phase));
    vec3 col = water + 0.22 * tint * exp(-1.37 * dot(q, q));
    float y = max(0.0, q.y);
    float strands = clamp(ubuf.tendrils, 0.0, 1.5);
    if (q.y > -0.12 && q.y < 2.65 && abs(q.x) < 1.7) {
        for (int i = 0; i < 9; ++i) {
            float k = float(i) - 4.0;
            float reach = 1.3 + 1.22 * (0.5 + 0.5 * sin(k * 4.5 + phase));
            float drop = y / reach;
            float x = k * 0.174 * (width - 0.12 * drop);
            x += y * (0.14 * sin(3.3 * y - 2.4 * t + phase) + 0.075 * sin(a - 6.0 * y + k));
            float r = (0.013 + 0.02 * exp(-abs(k))) * max(0.0, 1.0 - drop);
            float d = abs(q.x - x);
            float fade = (1.0 - smoothstep(0.73, 1.0, drop)) * smoothstep(-0.12, 0.02, q.y);
            float thread = (1.0 - smoothstep(max(0.0, r - aa), r + aa, d)) * min(1.0, r / aa);
            col += tint * strands * fade * (0.6 * thread + 0.19 * exp(-d * 28.0));
        }
    }
    vec2 b = vec2(q.x / width, q.y / h);
    float edge = length(vec2(b.x, min(b.y, 0.0))) - 1.0;
    float seam = b.y - 0.07 - 0.043 * cos(22.0 * b.x + 0.6 * sin(a)) + 0.09 * b.x * b.x;
    float shell = 1.0 - smoothstep(-aa, aa, max(edge, seam));
    float ribs = 0.5 + 0.5 * cos(21.0 * b.x / (1.32 + b.y * 0.52) + 0.5 * sin(a));
    float highlight = exp(-13.0 * abs(edge)) + 0.7 * exp(-18.0 * abs(seam));
    col = mix(col, ubuf.bell * 0.45 + tint * (0.39 + 0.18 * ribs), 0.68 * shell);
    col += shell * (ubuf.light * highlight + tint * (0.32 * ribs + 0.22 * exp(-abs(b.x) * 5.0)));
    return mix(water, col, depth);
}

void main() {
    vec2 p = bgPosition();
    float t = bgTime();
    float phase = 6.283185 * backgroundHash(vec2(4, 1), ubuf.seed);
    float shafts = backgroundNoise(vec2((p.x + 0.24 * p.y) * 9.0, t * 0.3), ubuf.seed);
    vec3 col = mix(ubuf.abyss, ubuf.water, (1.0 - v_uv.y) * (0.48 + 0.5 * shafts));
    col = jelly(col, p, vec2(0.57, -0.28), 0.076, phase + 2.9, 0.35);
    col = jelly(col, p, vec2(-0.57, -0.24), 0.106, phase + 1.3, 0.53);
    col = jelly(col, p, vec2(-0.28, 0.17), 0.144, phase + 4.7, 0.78);
    col = jelly(col, p, vec2(0.16, -0.15), 0.226, phase, 1.0);
    vec2 cell = 17.0 * p + vec2(0.4 * sin(t + 8.0 * p.y), t * 0.66);
    float id = backgroundHash(floor(cell), ubuf.seed);
    vec2 d = fract(cell) - 0.3 - 0.4 * vec2(id, fract(34.6 * id));
    col += ubuf.light * clamp(ubuf.plankton, 0.0, 2.0) * id * id * exp(-420.0 * dot(d, d));
    fragColor = bgFinish(col);
}
