#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float prominences;
    float granulation;
    float corona;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 night;
    vec3 ember;
    vec3 plasma;
    vec3 gold;
} ubuf;
#include "graphic_background.glsl"

void main() {
    vec2 p = bgPosition();
    float aa = 0.7 / bgResolution().y;
    float t = bgTime();
    vec2 q = p - vec2(-0.06, 1.075);
    float h = length(q) - 1.08;
    float a = atan(q.x, -q.y);
    float seed = ubuf.seed;

    // Vary the flow rate with depth to shear the granular surface.
    vec2 uv = vec2(a - t * (0.051 + 0.022 * h), h);
    float granules = backgroundFbm(uv * vec2(32.0, 57.0), seed);
    float fine = backgroundNoise(uv * vec2(106.0, 203.0) + granules * 1.7 + t, seed);
    float intensity = 0.46 + (0.68 * granules + 0.32 * fine - 0.5) *
                      clamp(ubuf.granulation, 0.0, 1.5);
    vec3 surfaceColor = mix(ubuf.ember, ubuf.plasma, smoothstep(0.16, 0.6, intensity));
    surfaceColor = mix(surfaceColor, ubuf.gold, smoothstep(0.52, 0.83, intensity));
    surfaceColor *= 0.84 + 0.16 * exp(-abs(h) * 6.0);
    float loopNoise = backgroundNoise(vec2(a * 47.0, h * 14.0 - t * 2.1), seed + 5.0);
    float plume = backgroundFbm(vec2(19.0 * a - h + 0.31 * t, h * 3.0 - t), seed + 3.0);
    float spicules = smoothstep(0.32, 0.79, 0.64 * plume + 0.36 * loopNoise);
    float corona = clamp(ubuf.corona, 0.0, 2.0);
    vec3 sky = ubuf.night + ubuf.ember * corona * (0.58 + spicules) *
               exp(-max(h, 0.0) * (9.8 - 6.4 * spicules));

    // Each magnetic arch has two footpoints locked to the same rotating disk.
    float strength = clamp(ubuf.prominences, 0.0, 2.0);
    for (int i = 0; i < 2; ++i) {
        float k = float(i);
        float cell = uv.x * (2.6 + 2.1 * k) + 0.64 * k + 0.18;
        float id = backgroundHash(vec2(floor(cell), k), seed);
        float x = fract(cell) - 0.5;
        float cycle = t * (2.4 + id) + id * 29.0;
        float peak = (0.18 + 0.13 * id + 0.052 * sin(cycle)) / (1.0 + 1.6 * k);
        float f = max(h, 0.0) / peak;
        float bend = x - 0.08 * sin(cycle + 2.4 * f) * min(f, 1.0);
        float arch = length(vec2(bend / 0.29, f)) - 1.0;
        float curl = (loopNoise - 0.5) * 0.2 + 0.034 * sin(cycle * 2.0 + x * 24.0);
        float d = abs(arch + curl);
        float strands = 0.5 + 0.5 * cos(77.0 * (arch + 0.3 * curl));
        float field = exp(-6.5 * d) * (0.38 + 0.62 * strands) * (1.0 - smoothstep(0.39, 0.5, abs(x)));
        sky += strength * (ubuf.plasma + ubuf.gold * exp(-27.0 * d)) * field;
    }
    float rim = h - 0.019 * spicules;
    vec3 col = mix(surfaceColor, sky, smoothstep(-aa, aa, rim));
    col += ubuf.gold * (0.66 * exp(-92.0 * abs(rim)) + 0.22 * exp(-23.0 * abs(h)));
    fragColor = bgFinish(col);
}
