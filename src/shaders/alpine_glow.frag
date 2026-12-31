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
    float sun_x;
    float sun_y;
    float sun_radius;
    float relief;
    float mist;
    float speed;
    float time_offset;
    float seed;
    vec3 sky;
    vec3 haze;
    vec3 sun;
    vec3 ridge;
} ubuf;

// Linear interpolation preserves the sharp crests of the folded rock.
float peaks(float x, float row) {
    vec2 cell = vec2(floor(x), row);
    return mix(backgroundHash(cell, ubuf.seed),
               backgroundHash(cell + vec2(1, 0), ubuf.seed), fract(x));
}

void main() {
    vec2 res = max(ubuf.layercake_resolution, vec2(1));
    float aa = 1.0 / res.y;
    vec2 p = (v_uv - vec2(ubuf.sun_x, ubuf.sun_y)) * vec2(res.x / res.y, 1);
    float t = ubuf.layercake_time * ubuf.speed + ubuf.time_offset;
    float mist = clamp(ubuf.mist, 0.0, 1.5);
    float radius = clamp(ubuf.sun_radius, 0.0, 1.0);
    float d = length(p) - radius;
    vec3 color = mix(ubuf.sky, ubuf.haze, smoothstep(-0.1, 0.44, v_uv.y));
    color += ubuf.sun * (0.20 * exp(-abs(d) * 5.0) + 0.23 * exp(-abs(d) * 30.0));
    color = mix(color, ubuf.sun, 1.0 - smoothstep(-aa, aa, d));
    float clouds = backgroundFbm(p * vec2(3.5, 32.0) - vec2(t * 0.32, 0), ubuf.seed);
    color = mix(color, ubuf.haze, smoothstep(0.51, 0.88, clouds) * mist * 0.48);

    float relief = clamp(ubuf.relief, 0.0, 2.0);
    float valley = smoothstep(0.01, 0.72, abs(p.x));
    for (int i = 0; i < 6; ++i) {
        float layer = float(i);
        float x = p.x * (4.7 - layer * 0.45) + layer * 9.6;
        float profile = peaks(x, layer) * 0.64 + peaks(x * 3.7, layer + 10.0) * 0.25
                      + peaks(x * 16.0, layer + 20.0) * 0.11;
        // Alternately project a shoulder from each side into the valley.
        float side = smoothstep(-0.55, 0.55, (i % 2 == 0 ? p.x : -p.x) + 0.12);
        float ridge = 0.47 + 0.106 * layer - relief * (profile * (0.14 + 0.15 * valley)
                    + side * (0.035 + 0.021 * layer) + 0.08 * valley);
        float depth = v_uv.y - ridge;
        float width = max(aa, fwidth(depth) * 0.6);
        vec3 rock = mix(ubuf.haze, ubuf.ridge, 0.28 + 0.144 * layer);
        float rim = exp(-abs(depth) * 100.0);
        rock += ubuf.sun * rim * exp(-abs(p.x) * 4.0) * 0.17;
        // Separate wind speeds keep each stream of fog in its own ravine.
        vec2 wind = vec2(t * (0.24 + layer * 0.055), layer * 12.0);
        float vapor = backgroundNoise(vec2(p.x * 4.1, v_uv.y * 25.0) - wind, ubuf.seed);
        float veil = smoothstep(0.0, 0.21, depth + 0.12 * (vapor - 0.38));
        vec3 air = mix(ubuf.haze, ubuf.sun, 0.53 * exp(-abs(p.x) * 3.5));
        rock = mix(rock, air, veil * mist * (0.62 - layer * 0.12));
        color = mix(color, rock, smoothstep(-width, width, depth));
    }
    color += (backgroundHash(v_uv * res, ubuf.seed) - 0.5) * 0.022;
    fragColor = vec4(clamp(color, 0.0, 1.0), 1.0) * ubuf.layercake_opacity;
}
