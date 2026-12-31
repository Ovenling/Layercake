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
    float scale;
    float billow;
    float silver_lining;
    float speed;
    float time_offset;
    float seed;
    vec3 sky;
    vec3 horizon_color;
    vec3 shadow;
    vec3 sunlight;
} ubuf;

// The first component traces the silhouette. The second lights a rounded
// patch on each lobe, offset towards the upper left.
vec2 bank(vec2 p, float layer, float time) {
    float y = 0.0;
    float light = 0.0;
    for (int i = -1; i <= 1; ++i) {
        float cell = floor(p.x) + float(i);
        float id = backgroundHash(vec2(cell, layer), ubuf.seed);
        float dx = p.x - cell - 0.5;
        float radius = 0.62 + 0.49 * id + 0.08 * sin(time + id * 17.0);
        float arc = sqrt(max(radius * radius - dx * dx, 0.0));
        float blend = max(0.14 - abs(arc - y), 0.0);
        y = max(y, arc) + blend * blend / 0.56;
        vec2 q = vec2(dx, p.y) / radius + vec2(0.22, 0.63);
        float patchLight = 1.0 - smoothstep(0.0, 0.95, dot(q, q));
        light += (1.0 - light) * patchLight;
    }
    return vec2(y, light);
}

void main() {
    vec2 res = max(ubuf.layercake_resolution, vec2(1));
    float aa = 1.0 / res.y;
    float horizon = clamp(ubuf.horizon, 0.12, 0.9);
    float scale = clamp(ubuf.scale, 0.2, 4.0);
    float t = ubuf.layercake_time * ubuf.speed + ubuf.time_offset;
    float x = (v_uv.x - 0.5) * res.x / res.y;
    float y = v_uv.y;
    float haze = smoothstep(-0.16, horizon + 0.04, y);
    vec3 color = mix(ubuf.sky, ubuf.horizon_color, haze);
    float cirrus = backgroundFbm(vec2(4.0 * x - t * 0.35, y * 25.0 + x * 3.0), ubuf.seed);
    color = mix(color, ubuf.horizon_color, smoothstep(0.55, 0.86, cirrus) * 0.58);

    float billow = clamp(ubuf.billow, 0.0, 2.0);
    float lining = clamp(ubuf.silver_lining, 0.0, 2.0);
    for (int i = 0; i < 5; ++i) {
        float layer = float(i);
        float size = 0.086 + layer * 0.042;
        float base = horizon + layer * (0.070 + layer * 0.019);
        float u = x / (size * scale) - t * (0.51 + layer * 0.083) + layer * 9.0;
        float tower = smoothstep(0.02, 0.69, abs(x + 0.11)) * (0.46 + 0.29 * sin(u * 0.67));
        float v = (y - base) / size + billow * (tower + 0.18);
        vec2 body = bank(vec2(u, v / max(0.3, billow)), layer, t);
        float detail = bank(vec2(3.3 * u + 0.23 * t, 0.0), layer + 8.0, t).x;
        float depth = y - base + billow * size * (body.x + detail * 0.22 + tower);
        float edge = max(aa, 0.62 * fwidth(depth));
        // Restrict the fine scallops to the rim. Deeper into the bank only
        // broad lobes contribute, so no crest projects a vertical stripe.
        float light = exp(-max(v + billow * 0.81, 0.0) / 0.62);
        float facing = light * 0.42 + body.y * min(billow, 1.0) * 0.40;
        vec3 cloud = mix(ubuf.shadow, ubuf.sunlight, facing);
        cloud += ubuf.sunlight * lining * (0.18 * light + 0.30 * exp(-abs(depth) / (size * 0.059)));
        cloud = mix(cloud, ubuf.horizon_color, 0.62 - 0.15 * layer);
        color = mix(color, cloud, smoothstep(-edge, edge, depth));
    }
    color += (backgroundHash(v_uv * res, ubuf.seed) - 0.5) * 0.015;
    fragColor = vec4(clamp(color, 0.0, 1.0), 1.0) * ubuf.layercake_opacity;
}
