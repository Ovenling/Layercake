#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float offset;
    float rotation;
    float bevel;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "kinetic_filter.glsl"

void main() {
    vec4 original = texture(source, v_uv);
    if (ubuf.amount <= 0.) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }
    vec2 res = fxResolution();
    float size = clamp(ubuf.size, 12., 240.);
    float seed = clamp(ubuf.seed, 0., 65535.);
    vec2 p = v_uv * res / size;

    // Keep two nearest sites. Their bisector gives the cut between panes.
    vec2 first = vec2(0.), second = vec2(0.);
    float nearSq = 100., nextSq = 100.;
    for (int y = -1; y <= 1; ++y) {
        for (int x = -1; x <= 1; ++x) {
            vec2 cell = floor(p) + vec2(x, y);
            vec2 jitter = vec2(backgroundHash(cell, seed), backgroundHash(cell + 31., seed));
            vec2 site = cell + .5 + .52 * (jitter - .5);
            float dist = dot(p - site, p - site);
            if (dist < nearSq) {
                nextSq = nearSq;
                second = first;
                nearSq = dist;
                first = site;
            } else if (dist < nextSq) {
                nextSq = dist;
                second = site;
            }
        }
    }

    float t = 2. * fxPi * fract(fxClock() + backgroundHash(first + 71., seed));
    vec2 drift = vec2(cos(t), sin(t));
    float rotation = radians(clamp(ubuf.rotation, -90., 90.)) * sin(t);
    vec2 reflected = (first + fxRotate(p - first, rotation)) * size;
    vec4 pixel = fxRead((reflected + drift * clamp(ubuf.offset, 0., 100.)) / res);

    vec2 normal = second - first;
    float distancePx = .5 * size * (nextSq - nearSq) / length(normal);
    float bevel = clamp(ubuf.bevel, 0., 10.);
    float edge = min(1., bevel) * (1. - smoothstep(0., bevel + .5, distancePx));
    float facing = dot(normalize(normal), vec2(-.8, -.6));
    vec3 color = fxStraight(pixel) * (1. - edge * .65);
    color += vec3(.78, .9, 1.) * edge * (.5 + .5 * facing) * (.8 + .2 * cos(t));
    fragColor = fxFinish(original, fxPaint(color, pixel.a));
}
