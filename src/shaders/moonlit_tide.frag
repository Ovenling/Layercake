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
    float moon_x;
    float moon_y;
    float moon_radius;
    float waves;
    float shimmer;
    float speed;
    float time_offset;
    float seed;
    vec3 sky;
    vec3 mist;
    vec3 ocean;
    vec3 moon;
} ubuf;

void main() {
    vec2 res = max(ubuf.layercake_resolution, vec2(1));
    float aa = 1.0 / res.y;
    float t = ubuf.layercake_time * ubuf.speed + ubuf.time_offset;
    float horizon = clamp(ubuf.horizon, 0.1, 0.9);
    vec2 p = (v_uv - vec2(ubuf.moon_x, ubuf.moon_y)) * vec2(res.x / res.y, 1);
    float radius = clamp(ubuf.moon_radius, 0.0, 1.0);
    float d = length(p) - radius;
    vec3 sky = mix(ubuf.sky, ubuf.mist, exp(-abs(v_uv.y - horizon) * 5.0));

    vec2 cell = floor(p * 24.0);
    float id = backgroundHash(cell, ubuf.seed);
    vec2 star = vec2(id, backgroundHash(cell, ubuf.seed + 1.0));
    float dist = length(fract(p * 24.0) - (0.16 + star * 0.68)) / 24.0;
    float spark = 1.0 - smoothstep(0.0, 0.0017 + aa, dist);
    sky += ubuf.moon * spark * id * id * (0.58 + 0.29 * sin(t * 3.0 + id * 87.0));
    sky += ubuf.mist * exp(-abs(d) * 8.0) * 0.51 + ubuf.moon * exp(-abs(d) * 53.0) * 0.25;
    float rock = backgroundFbm(p * 2.6 / max(radius, aa), ubuf.seed);
    vec3 disc = ubuf.moon * (0.83 + smoothstep(0.2, 0.6, rock) * 0.17);
    sky = mix(sky, disc, (1.0 - smoothstep(-aa, aa, d)) * step(aa, radius));
    float wisps = backgroundFbm(p * vec2(3.0, 33.0) + vec2(t * 0.18, 0), ubuf.seed);
    sky = mix(sky, ubuf.mist, smoothstep(0.52, 0.82, wisps) * 0.47);

    // Logarithmic spacing shortens the waves toward the horizon. Reduce
    // contrast as a row of wavelets becomes smaller than one pixel.
    float depth = max(v_uv.y - horizon, 0.0);
    float scale = depth + 0.10;
    float row = 28.0 * log(scale);
    float resolved = 1.0 - smoothstep(0.25, 1.2, aa * 28.0 / scale);
    float waves = clamp(ubuf.waves, 0.0, 2.0);
    float swell = backgroundNoise(vec2(p.x * 6.5, row * 0.27 - t), ubuf.seed);
    vec2 q = vec2(p.x * 7.0 / scale, row + waves * (swell - 0.5) * 3.0);
    float wave = backgroundNoise(q + vec2(-t, -t * 2.5), ubuf.seed);
    float chop = backgroundNoise(q * 2.2 + vec2(t, -t * 4.0), ubuf.seed + 1.0);
    float ripple = (wave - 0.5) * 0.8 + (chop - 0.5) * 0.35;
    float crest = waves * mix((swell - 0.5) * 0.5, ripple, resolved);
    vec3 sea = mix(ubuf.ocean, ubuf.mist, clamp(0.44 * exp(-depth * 8.0) + 0.40 * crest, 0.0, 1.0));

    // The reflected path widens toward the viewer and breaks on wave crests.
    float x = (p.x + scale * (swell - 0.5) * waves * 0.38) / (radius + scale * 0.19);
    float path = exp(-x * x * 0.82);
    float glints = smoothstep(0.92, 1.19, path + crest * 1.65 + 0.22 * exp(-depth * 14.0));
    sea += ubuf.moon * (path * 0.21 + glints * 0.78) * clamp(ubuf.shimmer, 0.0, 3.0)
         * step(aa, radius) * (1.0 - smoothstep(horizon - radius, horizon + radius + aa, ubuf.moon_y));
    vec3 color = mix(sky, sea, smoothstep(horizon - aa, horizon + aa, v_uv.y));
    color += (backgroundHash(v_uv * res, ubuf.seed) - 0.5) * 0.011;
    fragColor = vec4(clamp(color, 0.0, 1.0), 1.0) * ubuf.layercake_opacity;
}
