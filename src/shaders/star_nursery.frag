#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float scale;
    float stars;
    float dust;
    float glow;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 space;
    vec3 gas;
    vec3 ember;
    vec3 starlight;
} ubuf;
#include "graphic_background.glsl"

// Keep each star inside its own cell. Its disk has a minimum pixel footprint,
// while the brighter stars get a halo and a pair of diffraction spikes.
vec3 starField(vec2 p, float density, float size, float seed, float t) {
    vec2 cell = floor(p * density);
    float chance = backgroundHash(cell, seed);
    if (chance > 0.42 * clamp(ubuf.stars, 0.0, 2.0)) return vec3(0.0);
    vec2 jitter = vec2(backgroundHash(cell, seed + 1.0), backgroundHash(cell, seed + 2.0));
    vec2 d = abs(fract(p * density) - 0.3 - 0.4 * jitter);
    float radius = length(d);
    float power = backgroundHash(cell, seed + 3.0);
    float twinkle = 0.82 + 0.18 * cos(2.0 * t + power * 24.0);
    float width = clamp(max(size * density, 0.56 * density / bgResolution().y), 0.001, 0.08);
    float core = exp(-dot(d, d) / (width * width));
    float halo = 0.36 * exp(-radius * 26.0);
    float spikes = exp(-min(d.x, d.y) / (width * 0.55) - radius * 15.0);
    float flux = twinkle * (0.3 + power * power);
    vec3 tint = mix(ubuf.starlight, vec3(0.72, 0.84, 1.0), jitter.x);
    return tint * flux * (core + power * (halo + spikes)) * (1.0 - smoothstep(0.20, 0.30, radius));
}

void main() {
    vec2 p = bgPosition();
    float t = bgTime();
    vec2 q = mat2(0.906, 0.423, -0.423, 0.906) * p * clamp(ubuf.scale, 0.2, 5.0);
    float seed = ubuf.seed;
    vec2 warp = vec2(backgroundFbm(2.7 * q + vec2(t * 0.18, 0.0), seed),
                     backgroundFbm(3.8 * q - vec2(0.0, t * 0.21), seed + 1.0)) - 0.5;
    q += 0.35 * warp;
    float gas = backgroundFbm(4.2 * q + t * 0.12, seed + 2.0);
    float filaments = backgroundFbm(14.0 * q - 2.3 * gas + 0.12 * t, seed + 3.0);
    float dust = backgroundFbm(42.0 * q + 2.2 * filaments, seed + 4.0);
    float lane = q.y + 0.12 * sin(4.0 * q.x + t) + (filaments - 0.5) * 0.18;
    float clouds = exp(-abs(lane) * 4.5) * (0.25 + 1.6 * gas) * (0.25 + 1.1 * filaments);
    vec3 tint = mix(ubuf.gas, ubuf.ember, smoothstep(-0.35, 0.35, q.x + 2.1 * warp.y));
    float absorption = smoothstep(0.32, 0.7, filaments + 0.26 * (dust - 0.5));
    float occlusion = exp(-abs(lane + 0.05) * 11.0) * absorption * clamp(ubuf.dust, 0.0, 2.0);
    float glow = clamp(ubuf.glow, 0.0, 3.0);
    vec3 color = ubuf.space + glow * clouds * max(1.0 - occlusion, 0.0)
               * (tint + ubuf.starlight * smoothstep(0.68, 1.5, clouds));
    color += starField(p, 49.0, 0.00054, seed + 11.0, t) * 0.65;
    color += starField(p, 12.0, 0.0011, seed + 18.0, t) * 1.25;
    color += starField(p, 4.7, 0.0020, seed + 25.0, t) * 1.9;
    fragColor = bgFinish(color);
}
