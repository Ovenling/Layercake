#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float flowers;
    float breeze;
    float rolling;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 sky;
    vec3 grass;
    vec3 shadow;
    vec3 poppy;
    vec3 cream;
} ubuf;
#include "graphic_background.glsl"

void main() {
    vec2 p = bgPosition();
    float t = bgTime();
    float aa = 0.72 / bgResolution().y;
    float wind = clamp(ubuf.breeze, 0.0, 2.0);
    float rolling = clamp(ubuf.rolling, 0.0, 2.0);
    vec3 color = mix(ubuf.sky, ubuf.cream, smoothstep(-0.46, 0.28, p.y));
    float veil = backgroundFbm(vec2(p.x * 3.9 - t * 0.49, p.y * 16.0), ubuf.seed);
    color = mix(color, ubuf.cream, smoothstep(0.58, 0.78, veil) * 0.73);

    for (int i = 0; i < 5; ++i) {
        float row = float(i);
        float hill = -0.12 + row * 0.111 + rolling * (0.076 * sin(p.x * 4.0 + row * 1.94)
                   + 0.027 * cos(p.x * 6.0 - row));
        float d = p.y - hill;
        float sun = 0.22 + 0.68 * exp(-abs(d) * 10.0) + 0.15 * sin(p.x * 9.0 + row);
        vec3 green = mix(ubuf.shadow, ubuf.grass, sun);
        green = mix(green, ubuf.cream, 0.36 - row * 0.09);
        color = mix(color, green, smoothstep(-aa, aa, d));

        // Each row has a field of poppies and daisies at a different scale.
        float size = 0.018 + row * row * 0.0056;
        vec2 grid = p / size + vec2(9.7 * row, 13.0 * row);
        grid.x += backgroundHash(vec2(floor(grid.y), row), ubuf.seed);
        float id = backgroundHash(floor(grid), ubuf.seed);
        float a = wind * 0.096 * sin(p.x * 6.0 + t * 3.7 + id * 1.6);
        vec2 q = fract(grid) - vec2(0.36 + 0.28 * fract(id * 11.0), 0.22 + 0.45 * fract(id * 47.0));
        float stem = abs(q.x - a * max(1.0 - q.y * 3.0, 0.0)) - 0.012;
        float pixel = aa / size;
        float visible = smoothstep(-0.01, 0.024, d) * clamp(ubuf.flowers * (0.47 + id), 0.0, 1.0);
        color = mix(color, ubuf.shadow, (1.0 - smoothstep(-pixel, pixel, stem)) * visible
                  * smoothstep(0.0, 0.06, q.y) * (1.0 - smoothstep(0.23, 0.33, q.y)));
        q.x -= a;
        float angle = atan(q.y, q.x + 0.00001) + id * 12.0 + 2.0 * a;
        float petal = cos((id < 0.51 ? 5.0 : 8.0) * angle);
        float r = (0.133 + 0.034 * petal) * (0.74 + id * 0.56);
        vec3 bloom = id < 0.51 ? ubuf.poppy : ubuf.cream;
        bloom = mix(vec3(1.0, 0.68, 0.065), bloom, smoothstep(0.043 - pixel, 0.043 + pixel, length(q)));
        color = mix(color, bloom, visible * (1.0 - smoothstep(r - pixel, r + pixel, length(q))));
    }
    fragColor = bgFinish(color);
}
