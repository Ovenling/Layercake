#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float progress; float center_x; float center_y; float scale; float seed;
    vec3 color; vec3 accent;
} ubuf;
#define LAYERCAKE_PROGRESS_ONLY
#include "source_filter.glsl"

const int glassSectors = 16;
const int divisionsPerSide = 4;

vec2 rimPoint(int index, vec2 resolution, float seed) {
    int edge = (index / divisionsPerSide) % 4;
    int subdivision = index % divisionsPerSide;
    // Keep the four corners fixed so the wedges tile the complete capture.
    float variation = subdivision == 0 ? 0. : (backgroundHash(vec2(index, 7.), seed) - .5) * .72;
    float position = (float(subdivision) + variation) / float(divisionsPerSide);
    if (edge == 0) return vec2(position, 0.) * resolution;
    if (edge == 1) return vec2(1., position) * resolution;
    if (edge == 2) return vec2(1. - position, 1.) * resolution;
    return vec2(0., 1. - position) * resolution;
}

float inwardDistance(vec2 a, vec2 b, vec2 point) {
    vec2 edge = b - a;
    vec2 inward = vec2(-edge.y, edge.x);
    return dot(inward, point - a) / max(length(edge), .001);
}

vec4 shadeShard(vec2 point, vec2 a, vec2 b, vec2 c, vec2 origin, vec2 resolution,
                float progress, float size, float seed, float index) {
    vec2 pivot = (a + b + c) / 3.;
    vec2 delta = pivot - origin;
    float distance = length(delta) / length(resolution);
    vec2 direction = delta / max(length(delta), .001);
    vec2 key = vec2(index, 19.);
    float random = backgroundHash(key, seed);
    float weight = backgroundHash(key + 1., seed);
    float delay = .15 + .22 * distance + .12 * random;
    float fall = clamp((progress - delay) / (.91 - delay), 0., 1.);
    float spin = (random - .5) * 2.6 * fall * size;
    float downward = resolution.y * (1.5 + .4 * weight) * fall * fall;
    vec2 spread = direction * resolution.y * (.055 * fall + .14 * fall * fall) * size;
    vec2 flatPoint = pivot + fxRotate(point - pivot - spread - vec2(0., downward), -spin);
    if (any(lessThan(flatPoint, min(a, min(b, c)) - 1.)) ||
        any(greaterThan(flatPoint, max(a, max(b, c)) + 1.))) return vec4(0.);

    float edge = min(inwardDistance(a, b, flatPoint),
                     min(inwardDistance(b, c, flatPoint), inwardDistance(c, a, flatPoint)));
    if (edge < (fall > 0. ? -.65 : 0.)) return vec4(0.);
    vec4 sampleColor = fxRead(flatPoint / resolution);
    if (sampleColor.a <= 0.) return vec4(0.);

    // Crack lines propagate out from the impact while the shards are in place.
    float crackFront = smoothstep(0., .23, progress) * length(resolution);
    float fracture = (1. - smoothstep(crackFront - 10., crackFront, length(flatPoint - origin)))
                     * smoothstep(0., .025, progress);
    float cut = (1. - smoothstep(.35, 2.3 * size, max(edge, 0.))) * fracture;
    float gleam = cut * (.45 + .55 * abs(sin(4. * spin + weight * fxPi)));
    vec3 tint = mix(clamp(ubuf.color, 0., 1.), clamp(ubuf.accent, 0., 1.), gleam);
    vec3 color = mix(fxStraight(sampleColor), tint, min(.9, .72 * gleam + .12 * fall));
    float coverage = fall > 0. ? smoothstep(-.65, .65, edge) : 1.;
    float visibility = 1. - smoothstep(.83, 1., fall);
    return fxPaint(color, sampleColor.a * coverage * visibility);
}

void main() {
    vec4 original = texture(source, v_uv);
    float progress = clamp(ubuf.progress, 0., 1.);
    if (ubuf.amount <= 0. || progress <= 0.) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }
    if (progress >= 1.) {
        fragColor = fxFinish(original, vec4(0.));
        return;
    }

    vec2 resolution = fxResolution();
    vec2 point = v_uv * resolution;
    vec2 origin = clamp(vec2(ubuf.center_x, ubuf.center_y), vec2(.1), vec2(.9)) * resolution;
    float size = clamp(ubuf.scale, .45, 1.7);
    float seed = clamp(ubuf.seed, 0., 65535.);
    vec4 shards = vec4(0.);
    for (int sector = 0; sector < glassSectors; ++sector) {
        int next = (sector + 1) % glassSectors;
        vec2 rimA = rimPoint(sector, resolution, seed);
        vec2 rimB = rimPoint(next, resolution, seed);
        vec2 innerA = mix(origin, rimA, .22 + .35 * backgroundHash(vec2(sector, 23.), seed));
        vec2 innerB = mix(origin, rimB, .22 + .35 * backgroundHash(vec2(next, 23.), seed));
        float index = float(sector * 3);
        // Every wedge splits into three triangles with shared vertices.
        vec4 inner = shadeShard(point, origin, innerA, innerB, origin, resolution,
                                progress, size, seed, index);
        vec4 outerA = shadeShard(point, innerA, rimA, rimB, origin, resolution,
                                 progress, size, seed, index + 1.);
        vec4 outerB = shadeShard(point, innerA, rimB, innerB, origin, resolution,
                                 progress, size, seed, index + 2.);
        shards = inner + shards * (1. - inner.a);
        shards = outerA + shards * (1. - outerA.a);
        shards = outerB + shards * (1. - outerB.a);
    }
    fragColor = fxFinish(original, shards);
}
