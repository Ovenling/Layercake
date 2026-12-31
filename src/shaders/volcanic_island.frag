#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float lava;
    float smoke;
    float sparks;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 night;
    vec3 horizon;
    vec3 basalt;
    vec3 molten;
} ubuf;
#include "graphic_background.glsl"

void main() {
    vec2 p = bgPosition();
    float aa = 0.72 / bgResolution().y;
    float t = bgTime();
    float level = 0.171;
    float water = smoothstep(-aa, aa, p.y - level);
    float wave = backgroundNoise(p * vec2(14.0, 197.0) - vec2(t, 2.0 * t), ubuf.seed);
    vec2 q = vec2(p.x + 0.092, level - abs(p.y - level));
    q += water * vec2(0.064, 0.052) * (wave - 0.5);
    float fire = clamp(ubuf.lava, 0.0, 2.0);
    float flicker = backgroundNoise(vec2(t * 3.0, 0), ubuf.seed);
    vec3 color = mix(ubuf.night, ubuf.horizon, smoothstep(-0.48, 0.22, q.y));
    float glow = exp(-7.5 * length(q - vec2(0, -0.16)));
    color += ubuf.molten * glow * fire * (0.74 + flicker * 0.53);

    // The ash column widens as a crosswind carries it away from the vent.
    float h = max(0.0, -q.y - 0.138);
    float ash = backgroundFbm(q * vec2(9.0, 7.0) + vec2(-t, t * 1.86), ubuf.seed);
    float plume = abs(q.x - h * (0.39 + 1.31 * h) + 0.10 * (ash - 0.5)) - 0.051 - 0.61 * h;
    float mask = (1.0 - smoothstep(-0.08, 0.07, plume)) * smoothstep(0.0, 0.081, h);
    vec3 smoke = mix(ubuf.basalt, ubuf.horizon, 0.83 * ash * ash) + ubuf.molten * glow * fire;
    color = mix(color, smoke, mask * clamp(ubuf.smoke, 0.0, 1.0));

    float rock = backgroundFbm(q * vec2(34.0, 10.0), ubuf.seed);
    float crest = -0.146 + 0.59 * max(0.0, abs(q.x) - 0.052) + 0.033 * (rock - 0.5);
    float cone = smoothstep(-aa, aa, q.y - crest);
    vec3 basalt = ubuf.basalt * (0.61 + rock) + ubuf.horizon * 0.107 * rock;
    float down = max(0.0, q.y + 0.15);
    float core = abs(q.x) + 2.3 * abs(q.y + 0.142) - 0.073;
    basalt += ubuf.molten * fire * (1.0 - smoothstep(-0.01, 0.011, core));
    for (int i = 0; i < 5; ++i) {
        float id = float(i);
        float shoulder = (id - 2.0) * (0.018 + 0.64 * down);
        float jag = backgroundNoise(vec2(q.y * 41.0, id), ubuf.seed);
        float channel = abs(q.x - shoulder + 0.051 * down * sin(39.0 * down + id)
                          + 0.034 * (jag - 0.5));
        float flow = backgroundNoise(vec2(down * 27.0 - 3.6 * t, id), ubuf.seed);
        float stream = 1.0 - smoothstep(-aa, aa, channel - (0.002 + 0.008 * flow));
        basalt += ubuf.molten * fire * (0.42 + flow) * (1.6 * stream + 0.51 * exp(-73.0 * channel));
    }
    color = mix(color, basalt, cone);

    // Ballistic sparks follow both the rising jet and the returning arc.
    for (int i = 0; i < 14; ++i) {
        if (abs(q.x) > 0.25 || abs(q.y + 0.23) > 0.19) break;
        float id = backgroundHash(vec2(float(i), 31.0), ubuf.seed);
        float age = fract(id + 0.87 * t);
        float reach = 0.053 + 0.127 * fract(38.7 * id);
        vec2 spark = vec2((id - 0.5) * (age * 0.32 + 0.025), -0.142 - 4.0 * reach * age * (1.0 - age));
        float d = length(q - spark);
        float hot = 1.0 - smoothstep(0.002 - aa, 0.002 + aa, d);
        color += ubuf.molten * (hot + 0.44 * exp(-158.0 * d)) * sin(3.141593 * age)
               * clamp(ubuf.sparks, 0.0, 2.0);
    }
    vec3 sea = mix(color, ubuf.night, 0.30 + 0.51 * smoothstep(level, 0.5, p.y));
    sea += ubuf.horizon * 0.36 * smoothstep(0.73, 0.97, wave);
    fragColor = bgFinish(mix(color, sea, water));
}
