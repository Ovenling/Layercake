#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float count;
    float swing;
    float trail;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 background;
    vec3 cyan;
    vec3 magenta;
} ubuf;
#include "graphic_background.glsl"

void main() {
    vec2 p = bgPosition() + vec2(0.0, 0.61);
    float count = clamp(round(ubuf.count), 3.0, 32.0);
    float swing = clamp(ubuf.swing, 0.0, 1.0);
    float trail = clamp(ubuf.trail, 0.0, 2.0);
    float t = bgTime();
    float phase = backgroundHash(vec2(0), ubuf.seed) * 1.5;
    float aa = 0.65 / bgResolution().y;
    float r = length(p), a = atan(p.x, p.y);
    vec3 color = ubuf.background;

    // Each bob follows a fixed circular arc at its own angular frequency.
    // Its trail extends back to the last turning point and fades with speed.
    for (int i = 0; i < 32; ++i) {
        if (float(i) >= count) break;
        float f = float(i) / (count - 1.0);
        float arm = 0.23 + 0.84 * f;
        float theta = (2.6 - f) * t + phase + 7.2 * f;
        float angle = swing * sin(theta);
        float velocity = swing * cos(theta);
        float delta = a - angle;
        float gap = abs(r - arm);
        float d = length(p - arm * vec2(sin(angle), cos(angle)));
        float size = min(0.018, 0.33 / count);
        vec3 hue = mix(ubuf.cyan, ubuf.magenta, f);
        float orbit = 1.0 - smoothstep(swing - 0.02, swing + 0.02, abs(a));
        float arc = exp(-gap * 145.0) * orbit;
        float behind = max(0.0, -delta * sign(velocity));
        float tail = exp(-behind / (0.02 + 0.45 * abs(velocity)));
        tail *= smoothstep(-0.015, 0.0, -delta * sign(velocity)) * abs(velocity);
        color += hue * arc * (0.075 + 1.8 * trail * tail);
        float core = 1.0 - smoothstep(size - aa, size + aa, d);
        color += hue * (0.64 * exp(-d * 48.0) + core);
        color += vec3(0.80) * (1.0 - smoothstep(0.0, size, d));
    }
    fragColor = bgFinish(color);
}
