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
    float gap;
    float dashes;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 ground;
    vec3 track;
    vec3 stripe;
} ubuf;
#include "graphic_background.glsl"

void main() {
    float t = bgTime();
    float rows = clamp(ubuf.rows, 1.0, 24.0);
    vec2 p = bgPosition() * rows + vec2(0.42, 0.28) + t * vec2(0.55, -0.3);
    vec2 tile = floor(p);
    vec2 q = fract(p);
    if (backgroundHash(tile, ubuf.seed) < 0.5) q.x = 1.0 - q.x;
    if (q.x + q.y > 1.0) q = 1.0 - q;
    float gap = clamp(ubuf.gap, 0.0, 0.85);
    float halfWidth = 0.207107 * (1.0 - gap);
    float aa = 0.65 * rows / bgResolution().y;
    float d = abs(length(q) - 0.5);
    float track = 1.0 - smoothstep(halfWidth - aa, halfWidth + aa, d);
    vec3 color = mix(ubuf.ground, ubuf.track, track);

    // Neighboring quarter circles meet at their endpoints. Alternating the
    // direction on the checkerboard keeps each moving dash on one path.
    float direction = 1.0 - 2.0 * mod(tile.x + tile.y, 2.0);
    float phase = atan(q.y, q.x + 0.00001) * (6.0 / 3.141593) * direction - 2.0 * t;
    float dash = abs(fract(phase) - 0.5);
    float run = max(0.0, dash - 0.17) * 0.261799;
    float dashWidth = clamp(ubuf.dashes, 0.0, 1.0) * halfWidth * 0.4;
    float stripe = 1.0 - smoothstep(dashWidth - aa, dashWidth + aa, length(vec2(d, run)));
    float pinline = 1.0 - smoothstep(0.009 - aa, 0.009 + aa, abs(d - halfWidth * 0.74));
    color = mix(color, ubuf.stripe, max(stripe * min(1.0, dashWidth / aa), pinline));
    fragColor = bgFinish(color);
}
