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
    float grass_height;
    float breeze;
    float density;
    float glow;
    float speed;
    float time_offset;
    float seed;
    vec3 sky;
    vec3 mist;
    vec3 grass;
    vec3 light;
} ubuf;

float fireflies(vec2 grid, float t, float layer, float pixel) {
    vec2 cell = floor(grid);
    float id = backgroundHash(cell, ubuf.seed + layer);
    float phase = 6.2831853 * backgroundHash(cell, ubuf.seed + 11.0 + layer);
    float a = t * (0.5 + id) + phase;
    vec2 offset = 0.30 * vec2(sin(a), cos(1.37 * a + phase));
    float r = length(fract(grid) - 0.5 - offset);
    float size = (0.012 + 0.020 * id) * (1.0 - 0.24 * layer);
    float pulse = 0.5 + 0.5 * sin(a * 3.1 + phase);
    float core = 1.0 - smoothstep(size - pixel, size + pixel, r);
    float halo = 0.40 * exp(-r * r * 88.0) * (1.0 - smoothstep(0.14, 0.20, r));
    float visible = 1.0 - step(clamp(ubuf.density, 0.0, 1.0), id);
    return (core + halo) * (0.14 + pulse * pulse) * visible;
}

void main() {
    vec2 res = max(ubuf.layercake_resolution, vec2(1));
    vec2 p = vec2((v_uv.x - 0.5) * res.x / res.y, v_uv.y);
    float t = ubuf.layercake_time * ubuf.speed + ubuf.time_offset;
    float height = clamp(ubuf.grass_height, 0.0, 0.8);
    float breeze = clamp(ubuf.breeze, 0.0, 1.5);
    float glow = clamp(ubuf.glow, 0.0, 3.0);
    vec2 center = (p - vec2(0.09, 0.65)) * vec2(1.3, 1.9);
    float shafts = backgroundFbm(vec2((p.x + p.y * 0.44) * 7.0 - t * 0.21, p.y), ubuf.seed);
    float pool = exp(-dot(center, center)) * (0.56 + shafts * 0.55);
    vec3 color = mix(ubuf.sky, ubuf.mist, pool);
    color += ubuf.light * 0.17 * pool * pool;
    color += ubuf.light * glow * 0.57 * fireflies(p * 12.0 - vec2(t * 0.12, -t * 0.28), t, 1.0, 12.0 / res.y);

    // A bent ribbon tapers from a fixed root to a tip that follows the wind.
    // Check both neighbours so leaning blades cross cell boundaries freely.
    for (int i = 0; i < 4; ++i) {
        float layer = float(i);
        float frequency = 77.0 - layer * 18.0;
        float x = p.x * frequency + layer * 17.7;
        float pixel = frequency / res.y;
        float root = 1.0 - height * (0.50 - layer * 0.19);
        if (height == 0.0 || root - p.y > 1.37 * height) continue;
        float coverage = smoothstep(-0.225, 0.125, (p.y - root) / height);
        float tips = 0.0;
        for (int j = -1; j <= 1; ++j) {
            float cell = floor(x) + float(j);
            float id = backgroundHash(vec2(cell, layer), ubuf.seed);
            float lean = backgroundHash(vec2(cell, layer + 9.0), ubuf.seed) - 0.5;
            float edge = smoothstep(0.08, 0.68, abs((cell - layer * 17.7) / frequency));
            float len = height * (0.26 + 0.72 * id + 0.39 * edge);
            float h = max(root - p.y, 0.0) / max(len, 0.0001);
            float gust = 0.39 * sin(cell * 6.0 / frequency - t * 2.8 + id * 0.36);
            float dx = x - (cell + 0.5 + lean * 0.46) - min(h * h, 1.0) * (lean * 0.79 + gust * breeze);
            float width = (0.18 + layer * 0.039) * max(1.0 - h * h, 0.0);
            float blade = clamp((width - abs(dx)) / pixel + 0.5, 0.0, 1.0);
            if (id > 0.84) {
                float head = length(vec2(dx, (h - 0.92) * 1.54));
                blade = max(blade, clamp((0.114 - head) / pixel + 0.5, 0.0, 1.0));
            }
            blade *= 1.0 - smoothstep(0.99, 1.0, h);
            coverage = max(coverage, blade);
            tips = max(tips, h * blade * id);
        }
        vec3 grass = mix(ubuf.grass, ubuf.mist, 0.51 - layer * 0.17);
        grass *= 0.68 + 0.32 * pool;
        grass += ubuf.light * tips * 0.13 * pool;
        color = mix(color, grass, coverage);
    }
    float lights = fireflies(p * 5.6 + vec2(t * 0.15, t * 0.24), t, 0.0, 5.6 / res.y);
    color += ubuf.light * glow * lights * 1.36;
    color += (backgroundHash(v_uv * res, ubuf.seed) - 0.5) * 0.015;
    fragColor = vec4(clamp(color, 0.0, 1.0), 1.0) * ubuf.layercake_opacity;
}
