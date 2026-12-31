#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float layers;
    float bend;
    float angle;
    float shadow;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 ink;
    vec3 plum;
    vec3 coral;
    vec3 peach;
} ubuf;
#include "graphic_background.glsl"

vec3 paper(float depth) {
    vec3 dark = mix(ubuf.ink, ubuf.plum, smoothstep(0.0, 0.52, depth));
    vec3 light = mix(ubuf.coral, ubuf.peach, smoothstep(0.68, 1.0, depth));
    return mix(dark, light, smoothstep(0.32, 0.73, depth));
}

void main() {
    float t = bgTime();
    float angle = radians(ubuf.angle);
    vec2 p = mat2(cos(angle), -sin(angle), sin(angle), cos(angle)) * bgPosition();
    float bend = clamp(ubuf.bend, 0.0, 2.0);
    float layers = clamp(round(ubuf.layers), 3.0, 16.0);
    float shadow = clamp(ubuf.shadow, 0.0, 1.0);
    float phase = 6.283185 * backgroundHash(vec2(0.0), ubuf.seed);
    float center = 0.14 * sin(p.x * 5.1 + t) + 0.032 * sin(p.x * 9.0 - t + phase);
    float y = p.y - bend * center;
    float bank = abs(y) + 0.07 * sin(2.6 * p.x - t) * bend;
    vec3 color = ubuf.ink;
    // Paint outward from the deepest cut, casting each lip's shadow onto
    // the previous sheet. Offset the opposite banks for an asymmetric cut.
    for (int i = 0; i < 16; ++i) {
        if (float(i) >= layers) break;
        float depth = (float(i) + 1.0) / layers;
        float offset = 0.053 * sin(p.x * 4.6 + 6.2 * depth + 1.24 * t)
                     + 0.023 * sin(p.x * 9.0 - 4.0 * depth - t + phase);
        float edge = bank - 0.62 * depth + bend * (offset + 0.19 * y);
        float aa = max(0.5 * fwidth(edge), 0.0001);
        color *= 1.0 - shadow * 0.8 * exp(-abs(edge) * layers * 4.5);
        vec3 sheet = paper(depth) * (0.96 + 0.06 * sin(p.x * 3.0 + 5.0 * depth));
        sheet += ubuf.peach * 0.15 * exp(-abs(edge) * 280.0);
        color = mix(color, sheet, smoothstep(-aa, aa, edge));
    }
    fragColor = bgFinish(color);
}
