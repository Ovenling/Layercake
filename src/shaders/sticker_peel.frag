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
    float progress = clamp(ubuf.progress, 0., 1.);
    if (ubuf.amount <= 0. || progress <= 0.) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }
    if (progress >= 1.) {
        fragColor = fxFinish(original, vec4(0.));
        return;
    }

    vec2 res = fxResolution();
    vec2 center = clamp(vec2(ubuf.center_x, ubuf.center_y), 0., 1.);
    vec2 axis = normalize(vec2(.78, -.63) + (center - .5) * .56);
    vec2 uvStep = axis / res;
    float unit = min(res.x, res.y);
    float curl = smoothstep(0., .16, progress);
    float radius = max(.8, unit * clamp(ubuf.scale, .35, 2.4) * .105 * curl);
    float first = axis.x * res.x;
    float last = axis.y * res.y - 2. * radius;
    float travel = smoothstep(0., 1., progress);
    float hinge = mix(first, last, travel);
    float distance = dot(v_uv * res, axis) - hinge;
    float fold = clamp(distance / radius, 0., 1.);
    float facing = sqrt(max(0., 1. - fold * fold));
    float roundEdge = 1. - smoothstep(radius - .65, radius + .65, distance);

    vec4 face = vec4(0.);
    if (distance <= 0.) {
        float shadow = curl * .27 * exp(distance / max(1., radius * .21));
        face = vec4(original.rgb * (1. - shadow), original.a);
    } else if (roundEdge > 0.) {
        float frontOffset = radius * asin(fold) - distance;
        vec4 front = fxRead(v_uv + uvStep * frontOffset);
        face = vec4(front.rgb * (.65 + .35 * facing), front.a) * roundEdge;
    }

    // Map the far side of the cylinder back to the peeled artwork. The short
    // straight tail folds over the attached face and carries the paper backing.
    if (roundEdge > 0.) {
        bool straightTail = distance < 0.;
        float backOffset = straightTail
            ? radius * fxPi - 2. * distance
            : radius * (fxPi - asin(fold)) - distance;
        vec2 backingUV = v_uv + uvStep * backOffset;
        vec4 backing = fxRead(backingUV);
        float tailLength = min(radius * 1.06, max(0., first - hinge - radius * fxPi));
        float tail = 1. - smoothstep(tailLength * .52, tailLength + .65, -distance);
        float visible = roundEdge * (straightTail ? tail : 1.);
        float highlight = exp(-pow((fold - .76) * 6., 2.));
        float paperGrain = backgroundNoise(backingUV * res * .27, clamp(ubuf.seed, 0., 65535.));
        vec3 stock = mix(ubuf.color, ubuf.accent, .76 + .17 * facing);
        vec3 tint = mix(stock, fxStraight(backing), .12);
        tint = mix(tint, ubuf.accent, highlight * .48) * (.95 + paperGrain * .05);
        vec4 underside = fxPaint(tint, backing.a * visible * curl);
        face = underside + face * (1. - underside.a);
    }

    fragColor = fxFinish(original, face);
}
