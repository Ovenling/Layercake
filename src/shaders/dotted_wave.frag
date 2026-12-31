#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float rows;
    float height;
    float point_size;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 background;
    vec3 trough;
    vec3 crest;
} ubuf;
#include "graphic_background.glsl"

void main() {
    vec2 p = bgPosition();
    float rows = clamp(round(ubuf.rows), 6.0, 54.0);
    float height = clamp(ubuf.height, 0.0, 0.34);
    float size = clamp(ubuf.point_size, 0.2, 2.5);
    float t = bgTime();
    float phase = 6.283185 * backgroundHash(vec2(0), ubuf.seed);
    float aa = 0.6 / bgResolution().y;
    vec3 color = ubuf.background + 0.075 * ubuf.trough * exp(-abs(p.y + 0.15) * 7.0);

    // Project the nearest point on each receding row. Nothing outside half a
    // grid step can cover this pixel, so the cost does not depend on width.
    for (int i = 0; i < 54; ++i) {
        if (float(i) >= rows) break;
        float z = float(i) / (rows - 1.0);
        float perspective = 1.0 / (2.5 - 1.5 * z);
        float spacing = 1.25 * perspective / rows;
        float column = floor(p.x / spacing + 0.5);
        float x = column * spacing;
        float wave = sin(6.3 * x - 2.1 * t + z * 5.0)
                   + 0.58 * cos(11.5 * x + 6.0 * z + t + phase);
        float y = -0.27 + 0.64 * z * perspective + wave * height * perspective;
        float radius = min(0.38, size * (0.165 - 0.055 * wave)) * spacing;
        float d = length(p - vec2(x, y));
        float point = 1.0 - smoothstep(radius - aa, radius + aa, d);
        float resolved = min(1.0, radius / aa);
        vec3 hue = mix(ubuf.trough, ubuf.crest, smoothstep(-0.85, 1.25, -wave));
        float halo = exp(-d * 8.0 / spacing) * (1.0 - smoothstep(0.35, 0.5, d / spacing));
        color += hue * resolved * perspective * (1.4 * point + 0.72 * halo);
    }
    fragColor = bgFinish(color);
}
