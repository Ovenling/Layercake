#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float lanes;
    float spread;
    float bend;
    float glow;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 background;
    vec3 cool;
    vec3 warm;
} ubuf;
#include "graphic_background.glsl"

void main() {
    float t = bgTime();
    vec2 p = bgPosition();
    float bend = clamp(ubuf.bend, 0.0, 2.0);
    float lanes = clamp(round(ubuf.lanes), 2.0, 48.0);
    float spread = clamp(ubuf.spread, 0.0, 2.0);
    float glow = clamp(ubuf.glow, 0.0, 3.0);
    float sweep = 0.21 * sin(3.6 * p.x + 0.35 * sin(t)) + 0.08 * cos(5.0 * p.x - t);
    float middle = p.y - bend * sweep;
    vec3 color = ubuf.background;
    for (int i = 0; i < 48; ++i) {
        if (float(i) >= lanes) break;
        float f = float(i) / (lanes - 1.0);
        float seed = backgroundHash(vec2(i, 0), ubuf.seed);
        // The two bundles travel in opposite directions and cross near
        // the center. Each pulse follows its own strand's curvature.
        float side = i % 2 == 0 ? -1.0 : 1.0;
        vec3 hue = side < 0.0 ? ubuf.cool : ubuf.warm;
        float fan = 0.09 + 0.22 * abs(p.x);
        float path = middle + spread * (0.23 * p.x * side + (f - 0.5) * fan
                   + 0.04 * sin(4.1 * p.x + seed * 6.28 + t));
        float d = abs(path);
        float aa = max(fwidth(path), 0.0001);
        float width = 0.00065 + 0.0025 * seed * seed;
        float core = (1.0 - smoothstep(0.0, width + aa, d)) * width / (width + aa);
        float phase = p.x * side - t * (0.85 + 0.55 * seed) + seed * 7.0;
        float pulse = pow(0.5 + 0.5 * cos(phase * 3.5), 12.0);
        float light = 0.18 + 1.35 * pulse;
        color += mix(hue, vec3(1.0), pulse * 0.55) * core * light;
        color += hue * glow * (0.22 * exp(-d * 92.0) + 0.046 * exp(-d * 15.0)) * light;
    }
    fragColor = bgFinish(color);
}
