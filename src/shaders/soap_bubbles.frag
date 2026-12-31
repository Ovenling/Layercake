#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float size;
    float iridescence;
    float drift;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 deep;
    vec3 shallow;
    vec3 light;
} ubuf;
#include "graphic_background.glsl"

vec3 floatLayer(vec3 water, vec2 p, float scale, float seed, float t, float strength) {
    // Advect the lattice per column. Radii and sway stay inside the cell
    // so no bubble ever vanishes at a tile boundary.
    p *= scale;
    p.y += t * (0.65 + 0.6 * backgroundHash(vec2(floor(p.x), 0.0), seed));
    vec2 id = floor(p);
    float pick = backgroundHash(id, seed + 1.0);
    float phase = 6.283185 * backgroundHash(id, seed + 2.0);
    float radius = 0.105 + 0.26 * pick * pick;
    vec2 center = vec2(0.5) + (0.45 - radius) *
                  vec2(sin(t * 2.1 + phase) * clamp(ubuf.drift, 0.0, 1.0), cos(phase));
    vec2 q = (fract(p) - center) / radius;
    float r = length(q);
    float aa = min(0.1, 0.6 * scale / (radius * bgResolution().y));
    if (r > 1.0 + aa) return water;

    float z = sqrt(max(0.0, 1.0 - r * r));
    float fresnel = pow(1.0 - z, 2.0);
    float thickness = 9.0 * q.y + 8.0 * z + 3.0 * sin(2.0 * t + phase + q.x * 2.0);
    vec3 film = 0.5 + 0.5 * cos(thickness + vec3(0.0, 2.09, 4.19));
    vec3 hue = mix(ubuf.light, film, clamp(ubuf.iridescence, 0.0, 1.0));
    float gleam = max(dot(vec3(q, z), normalize(vec3(-0.42, -0.64, 0.57))), 0.0);
    float window = pow(gleam, 72.0) + 0.5 * pow(gleam, 10.0);
    float rim = exp(-abs(r - 0.94) * 55.0);
    vec3 shell = water * (0.92 - 0.36 * fresnel) + hue * (0.08 + 0.8 * fresnel + 0.58 * rim)
               + ubuf.light * (window + 0.36 * pow(max(0.0, q.y), 4.0));
    return mix(water, shell, strength * (1.0 - smoothstep(1.0 - aa, 1.0 + aa, r)));
}

void main() {
    float t = bgTime();
    vec2 p = bgPosition() / clamp(ubuf.size, 0.25, 4.0);
    float light = 0.9 - v_uv.y + 0.16 * sin(p.x * 3.0 + t);
    vec3 water = mix(ubuf.deep, ubuf.shallow, smoothstep(-0.26, 1.16, light));
    water = floatLayer(water, p + 0.31, 8.0, ubuf.seed, t * 1.7, 0.22);
    water = floatLayer(water, p - 0.24, 3.15, ubuf.seed + 4.0, t * 1.3, 0.64);
    water = floatLayer(water, p + 0.38, 1.34, ubuf.seed + 8.0, t, 1.0);
    fragColor = bgFinish(water);
}
