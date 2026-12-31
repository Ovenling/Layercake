#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float amount;
    float progress;
    float center_x;
    float center_y;
    float scale;
    float seed;
    vec3 color;
    vec3 accent;
} ubuf;
#define LAYERCAKE_PROGRESS_ONLY
#include "source_filter.glsl"

void main() {
    vec4 original = texture(source, v_uv);
    float time = clamp(ubuf.progress, 0., 1.);
    if (ubuf.amount <= 0. || time <= 0.) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }
    if (time >= 1.) {
        fragColor = fxFinish(original, vec4(0.));
        return;
    }

    vec2 res = fxResolution();
    vec2 origin = clamp(vec2(ubuf.center_x, ubuf.center_y), 0., 1.) * res;
    float unit = min(res.x, res.y);
    float strength = clamp(ubuf.scale, .35, 2.4);
    float seed = clamp(ubuf.seed, 0., 65535.);
    float tileSize = max(2., .033 * unit * strength);
    float travel = smoothstep(.06, .99, time);
    float expansion = 1. + 1.05 * strength * travel;
    vec2 gravity = vec2(0., .47 * unit * travel * travel);
    vec2 point = v_uv * res - origin;
    vec2 nominalCell = floor(((point - gravity) / expansion + origin) / tileSize);

    vec4 result = vec4(0.);
    // The inverse of the common motion bounds the search. A tile's individual
    // jitter plus its rotated extent can reach fewer than two nearby cells.
    for (int y = -2; y <= 2; ++y) {
        for (int x = -2; x <= 2; ++x) {
            vec2 tile = nominalCell + vec2(x, y);
            vec2 sampleCenter = (tile + .5) * tileSize;
            if (any(lessThan(tile, vec2(0.))) ||
                any(greaterThanEqual(tile * tileSize, res)))
                continue;
            float spinSeed = backgroundHash(tile, seed);
            float releaseSeed = backgroundHash(tile, seed + 3.);
            vec2 velocity = vec2(backgroundHash(tile, seed + 5.), backgroundHash(tile, seed + 7.)) * 2. - 1.;
            float wave = clamp(length(sampleCenter - origin) / unit, 0., 1.2) * .16;
            float age = smoothstep(.07 + wave + .11 * releaseSeed, .63 + .14 * releaseSeed, time);
            vec2 drift = velocity * (.91 * tileSize * age);
            vec2 position = (sampleCenter - origin) * expansion + gravity + drift;
            vec2 local = point - position;
            if (any(greaterThan(abs(local), vec2(tileSize))))
                continue;

            vec2 sampleOffset = fxRotate(local, (spinSeed - .5) * 2.9 * age);
            float edge = max(abs(sampleOffset.x), abs(sampleOffset.y));
            float tileRadius = tileSize * (.5 - .235 * age);
            float inset = min(.8, .24 * tileRadius);
            float coverage = mix(step(edge, tileRadius),
                1. - smoothstep(tileRadius - inset, tileRadius + inset, edge), smoothstep(0., .2, age));
            // Sample the original tile while the bright pixel tint catches up to it.
            vec4 sourcePixel = fxRead((sampleCenter + sampleOffset) / res);
            float highlight = smoothstep(.14, .31, age) * (1. - smoothstep(.36, .75, age));
            vec3 tint = mix(ubuf.color, ubuf.accent, .3 + .55 * releaseSeed);
            vec3 color = mix(fxStraight(sourcePixel), tint, highlight * .48);
            float opacity = 1. - smoothstep(.62 + .17 * releaseSeed, .99, time);
            vec4 piece = fxPaint(color, sourcePixel.a * coverage * opacity);
            result = piece + result * (1. - piece.a);
        }
    }
    // Avoid a one-pixel seam at the start, before the tiles have separated.
    result = mix(original, result, smoothstep(.035, .125, time));
    fragColor = fxFinish(original, result);
}
