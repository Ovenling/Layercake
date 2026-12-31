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

float tornEdge(float y, float seed) {
    float broad = backgroundNoise(vec2(y * 9.4, 21.), seed);
    float nicks = backgroundNoise(vec2(y * 38., 52.), seed + 17.);
    float grain = backgroundNoise(vec2(y * 190., 81.), seed + 39.);
    return (broad - .5) * .106 + (nicks - .5) * .026 + (grain - .5) * .004;
}

vec4 sheet(vec2 point, float side, vec2 res, vec2 center, float unit,
           float time, float strength, float seed) {
    float travel = smoothstep(.27, .98, time);
    float span = .90 * travel * travel + .21 * travel;
    float fall = 1.18 * travel * travel - .075 * travel;
    float turn = side * (.36 + .2 * backgroundHash(vec2(side + 1., 7.), seed)) * travel;
    vec2 position = vec2(side * span * strength, fall * strength);
    vec2 pivot = vec2(side * .23, -.07);
    vec2 local = pivot + fxRotate(point - position - pivot, -turn);

    float xEdge = tornEdge(local.y, seed);
    float range = min(1.8, res.y / unit + .17);
    float front = smoothstep(.02, .39, time) * range;
    float crack = 1. - smoothstep(front - .05, front + .01, abs(local.y));
    crack *= smoothstep(.01, .10, time);

    // The loose edge curls back slightly as each sheet pulls away.
    float signedDistance = side * (local.x - xEdge);
    float roll = (1. - smoothstep(0., .23, signedDistance))
        * (.7 + .3 * sin(local.y * 12. + side * 1.4 + travel * 4.));
    local.x += side * roll * (.097 * travel);
    xEdge = tornEdge(local.y, seed);

    vec4 sampleColor = fxRead(center + local * unit / res);
    if (sampleColor.a <= 0.)
        return vec4(0.);

    float pixel = 1. / unit;
    signedDistance = side * (local.x - xEdge);
    float nick = backgroundNoise(vec2(local.y * 96., side * 5.), seed);
    float slit = (.0018 + .0028 * nick) * crack;
    float mask = mix(step(0., signedDistance),
                     smoothstep(slit - .65 * pixel, slit + .65 * pixel, signedDistance), crack);
    float fiberWidth = pixel * mix(2.0, 5.8, nick);
    float fibers = (1. - smoothstep(slit, slit + fiberWidth, signedDistance)) * crack;
    float shadow = (1. - smoothstep(slit, slit + .043, signedDistance)) * travel * roll;
    vec3 edgeHue = mix(ubuf.color, ubuf.accent, nick * .8 + .2);
    vec3 color = mix(fxStraight(sampleColor) * (1. - .44 * shadow), edgeHue, fibers * .86);
    float fade = 1. - smoothstep(.75, .986, time);
    return fxPaint(color, sampleColor.a * mask * fade);
}

void main() {
    vec4 original = texture(source, v_uv);
    float t = clamp(ubuf.progress, 0., 1.);
    if (ubuf.amount <= 0. || t <= 0.) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }
    if (t >= 1.) {
        fragColor = fxFinish(original, vec4(0.));
        return;
    }

    vec2 res = fxResolution();
    vec2 center = clamp(vec2(ubuf.center_x, ubuf.center_y), 0., 1.);
    float unit = min(res.x, res.y);
    float strength = clamp(ubuf.scale, .35, 2.2);
    float seed = clamp(ubuf.seed, 0., 65535.);
    vec2 point = (v_uv - center) * res / unit;
    vec4 back = sheet(point, -1., res, center, unit, t, strength, seed);
    vec4 front = sheet(point, 1., res, center, unit, t, strength, seed);
    fragColor = fxFinish(original, front + back * (1. - front.a));
}
