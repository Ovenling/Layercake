#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float arms;
    float dust;
    float inclination;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 void_color;
    vec3 halo;
    vec3 nebula;
    vec3 core;
} ubuf;
#include "graphic_background.glsl"

// Wind the disk into two logarithmic arms. Sample the dust in co-rotating
// Cartesian coordinates so it crosses the angular seam without a jump.
void main() {
    vec2 p = bgPosition();
    float t = bgTime();
    vec2 q = mat2(0.943, 0.333, -0.333, 0.943) * (p - vec2(0.065, -0.018));
    q.y /= cos(radians(clamp(ubuf.inclination, 0.0, 72.0)));
    float r = length(q);
    float spin = t * 0.53 / (0.47 + r);
    float angle = spin + backgroundHash(vec2(0), ubuf.seed) * 3.14;
    q = mat2(cos(angle), -sin(angle), sin(angle), cos(angle)) * q;
    float turn = atan(q.y, q.x + 0.00001) - 3.2 * log(0.081 + r);
    float cloudy = backgroundFbm(q * 12.0, ubuf.seed);
    float curls = backgroundFbm(q * 47.0 + 3.7 * cloudy, ubuf.seed + 4.0);
    float phase = 2.0 * turn + 1.4 * (cloudy - 0.5);
    float gap = 1.0 - cos(phase);
    float arms = clamp(ubuf.arms, 0.0, 2.0) * (exp(-3.8 * gap) + 0.38 * exp(-1.4 * gap));
    float envelope = exp(-2.9 * r * r) * (1.0 - smoothstep(0.53, 0.97, r));
    float lane = 1.0 - cos(phase - 0.58 + 0.74 * (curls - 0.5));
    float dust = clamp(ubuf.dust, 0.0, 1.0) * exp(-10.0 * lane) * smoothstep(0.045, 0.2, r);
    float clouds = arms * (0.23 + 2.2 * curls * cloudy) * (1.0 - dust);
    vec3 col = ubuf.void_color + ubuf.halo * envelope * (0.115 + 0.61 * clouds);
    col += ubuf.nebula * envelope * clouds * smoothstep(0.59, 0.79, curls);

    // Resolve the disk into flecks, with a separate fixed foreground star field.
    vec2 grainCell = q * 188.0;
    float light = backgroundHash(floor(grainCell), ubuf.seed + 2.0);
    float star = exp(-18.0 * length(fract(grainCell) - 0.5));
    float resolution = smoothstep(126.0, 540.0, bgResolution().y);
    col += mix(ubuf.core, vec3(1.0), light) * envelope * (0.13 + clouds) *
           resolution * (0.3 * light + star * light * 4.0);
    float bulge = 0.98 * exp(-8.9 * r) + 1.4 * exp(-36.0 * r);
    col += ubuf.core * bulge * (1.0 - 0.68 * dust) + vec3(0.42 * bulge * bulge);

    vec2 sky = p * 24.0;
    float id = backgroundHash(floor(sky), ubuf.seed + 9.0);
    vec2 d = abs(fract(sky) - 0.28 - 0.44 * vec2(id, fract(id * 47.0)));
    float spike = exp(-43.0 * min(d.x, d.y) - 9.0 * length(d));
    float sparkle = 0.78 + 0.22 * cos(4.1 * t + 36.0 * id);
    col += mix(ubuf.halo, vec3(1.0), 0.7) * sparkle * id * id *
           (exp(-28.0 * length(d)) + 0.52 * spike * smoothstep(0.91, 1.0, id));
    fragColor = bgFinish(col);
}
