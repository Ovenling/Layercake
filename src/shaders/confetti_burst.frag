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
    float shape_point_count;
    vec4 shape_points[36];
} ubuf;
#define LAYERCAKE_PROGRESS_ONLY
#include "source_filter.glsl"

vec2 burstShapePoint(int index) {
    vec4 pair = ubuf.shape_points[index / 2];
    return index % 2 == 0 ? pair.xy : pair.zw;
}

float boxDistance(vec2 p, vec2 halfSize) {
    vec2 delta = abs(p) - halfSize;
    return length(max(delta, 0.)) + min(max(delta.x, delta.y), 0.);
}

void main() {
    vec4 original = texture(source, v_uv);
    float t = ubuf.progress;
    if (ubuf.amount <= 0. || t <= 0. || t >= 1.) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }
    vec2 res = fxResolution();
    vec2 center = clamp(vec2(ubuf.center_x, ubuf.center_y), 0., 1.);
    float unit = min(res.x, res.y) * clamp(ubuf.scale, .15, 4.);
    vec2 p = (v_uv - center) * res / unit;
    bool hasShape = ubuf.shape_point_count >= 72.;
    float lowestReach = hasShape ? 1.2 : .67;
    if (abs(p.x) > .76 || p.y < -.54 || p.y > lowestReach) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }

    float pixel = 1. / unit;
    float seed = clamp(ubuf.seed, 0., 65535.);
    float reach = smoothstep(0., .48, t);
    float fall = smoothstep(.55, 1., t);
    vec4 overlay = vec4(0.);
    for (int index = 0; index < 72; ++index) {
        vec2 key = vec2(float(index), 31.);
        float direction = backgroundHash(key, seed);
        float energy = backgroundHash(key, seed + 1.);
        float shape = backgroundHash(key, seed + 2.);
        float start = shape * (hasShape ? .05 : .14);
        float age = (t - start) / (1. - start);
        if (age <= 0.)
            continue;
        vec2 motion;
        if (hasShape) {
            // The pieces first trace the whole contour, then fall away from it.
            motion = burstShapePoint(index) * (.96 * reach);
            motion.y -= .12 * sin(fxPi * reach);
            motion += vec2((direction - .5) * .27 * fall, fall * fall * mix(.30, .61, energy));
        } else {
            motion = vec2((direction - .5) * 1.34 * (1. - exp(-4.2 * age)),
                          age * (1.65 * age - mix(.83, 1.62, energy)));
            motion.x += age * sin((age * 4.2 + shape * 2.) * fxPi) * .031;
        }
        vec2 local = p - motion;
        if (max(abs(local.x), abs(local.y)) > .029)
            continue;

        float rotation = 2. * fxPi * (shape + age * mix(-.7, 1.3, direction));
        float flip = cos(2. * fxPi * (direction + age * mix(1.3, 3.7, shape)));
        vec2 halfSize = vec2(mix(.004, .012, shape) * (.19 + .81 * abs(flip)),
                             mix(.004, .019, energy));
        // Longer strips bow slightly as their face turns over.
        local = fxRotate(local, rotation);
        local.x -= clamp(local.y / halfSize.y, -1., 1.) * local.y * .22 * (1. - abs(flip));
        float edge = boxDistance(local, halfSize);
        float opacity = (1. - smoothstep(-pixel, pixel, edge)) * smoothstep(0., .04, age)
            * (1. - smoothstep(mix(.67, .85, shape), 1., t));

        float paletteIndex = backgroundHash(key, seed + 3.);
        vec3 tint = paletteIndex < .35 ? ubuf.color : paletteIndex < .73 ? ubuf.accent :
            mix(vec3(1., .77, .22), mix(ubuf.color, ubuf.accent, .5), .23);
        tint *= .62 + .38 * abs(flip);
        tint = mix(tint, vec3(1.), max(0., flip) * .23);
        vec4 piece = fxPaint(tint, opacity);
        overlay = piece + overlay * (1. - piece.a);
    }
    fragColor = fxFinish(original, overlay + original * (1. - overlay.a));
}
