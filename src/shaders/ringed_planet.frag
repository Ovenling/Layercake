#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float rings;
    float radius;
    float tilt;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 space;
    vec3 gas;
    vec3 sand;
    vec3 ice;
} ubuf;
#include "graphic_background.glsl"

void main() {
    vec2 p = bgPosition();
    float t = bgTime();
    float pixel = 0.72 / bgResolution().y;
    float radius = clamp(ubuf.radius, 0.02, 1.0);
    float aa = pixel / radius;
    float angle = radians(ubuf.tilt);
    vec2 q = mat2(cos(angle), -sin(angle), sin(angle), cos(angle)) * p / radius;
    float d = length(q);
    vec2 grid = p * 21.0;
    float id = backgroundHash(floor(grid), ubuf.seed);
    vec2 star = fract(grid) - 0.19 - 0.62 * vec2(id, fract(id * 17.0));
    float stars = 1.0 - smoothstep(0.0, 0.037 + 21.0 * pixel, length(star));
    vec3 color = ubuf.space + ubuf.ice * stars * id * id * (0.62 + 0.34 * sin(id * 47.0 + t * 6.0));
    color += ubuf.gas * 0.31 * exp(-abs(d - 1.0) * 1.9);

    // Surface points rotate in longitude. The axis leans towards the viewer.
    vec3 n = vec3(q, sqrt(max(0.0, 1.0 - d * d)));
    float latitude = n.y * 0.958 - n.z * 0.286;
    vec2 equator = vec2(n.z * 0.958 + n.y * 0.286, n.x);
    // Taper the rotation at the pole, where longitude is undefined.
    vec2 drift = mat2(cos(t), -sin(t), sin(t), cos(t)) * equator
               * (1.8 / max(length(equator), 0.31));
    float vapor = backgroundFbm(drift + vec2(latitude * 8.0, latitude * 28.0), ubuf.seed);
    float stripe = 0.53 + 0.22 * sin(latitude * 17.0 + vapor * 2.7) + 0.24 * sin(latitude * 41.0 + vapor);
    vec3 gas = mix(ubuf.gas, ubuf.sand, smoothstep(0.26, 0.74, stripe));
    gas = mix(gas, ubuf.ice, 0.47 * smoothstep(0.37, 0.78, vapor));
    float diffuse = smoothstep(-0.21, 0.84, dot(n, normalize(vec3(-0.74, -0.51, 0.62))));
    vec3 planet = gas * (0.13 + diffuse * 0.94);
    planet += ubuf.ice * pow(1.0 - n.z, 3.0) * (0.14 + 0.56 * diffuse);
    color = mix(color, planet, 1.0 - smoothstep(1.0 - aa, 1.0 + aa, d));

    // The far half of the rings disappears behind the planetary disc.
    float r = length(q * vec2(1.0, 3.35));
    float edge = max(0.001, 0.62 * fwidth(r));
    float mask = 1.0 - smoothstep(0.29 - edge, 0.29 + edge, abs(r - 1.55));
    mask *= smoothstep(0.028 - edge, 0.028 + edge, abs(r - 1.66));
    mask *= max(smoothstep(-aa, aa, q.y), smoothstep(1.0 - aa, 1.0 + aa, d));
    float gaps = (0.13 * sin(r * 82.0) + 0.106 * cos(r * 166.0)) * (1.0 - smoothstep(0.009, 0.043, edge));
    vec3 rings = mix(ubuf.sand, ubuf.ice, 0.44 + 0.43 * sin(r * 22.0));
    rings *= 1.0 - 0.72 * smoothstep(0.5, 1.26, q.x - q.y * 1.7);
    color = mix(color, rings, (0.74 + gaps) * mask * clamp(ubuf.rings, 0.0, 1.0));
    fragColor = bgFinish(color);
}
