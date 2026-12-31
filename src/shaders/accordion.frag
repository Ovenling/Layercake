#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float folds;
    float compression;
    float perspective;
    float shading;
    float speed;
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
    float t = 2. * fxPi * fract(fxClock());
    float compression = clamp(ubuf.compression, 0., .9) * (.55 + .45 * sin(t));
    float x = (v_uv.x - .5) / (1. - compression) + .5;
    float count = clamp(floor(ubuf.folds + .5), 1., 48.);
    float q = fract(x * count);
    float valley = 1. - abs(2. * q - 1.);
    float slope = sqrt(compression * (2. - compression));
    float depth = clamp(ubuf.perspective, 0., .65) * slope;

    // Project the two faces of each pleat toward their common recessed seam.
    float height = 1. - depth * valley;
    vec2 uv = vec2(x, (v_uv.y - .5) / height + .5);
    vec4 pixel = fxRead(clamp(uv, vec2(0.), vec2(1.)));
    vec2 res = fxResolution();
    float widthPx = (1. - compression) * res.x;
    float xEdge = min(x, 1. - x) * widthPx;
    float yEdge = (height * .5 - abs(v_uv.y - .5)) * res.y;
    float edgeSlope = depth * count * res.y / widthPx;
    float distancePx = min(xEdge, yEdge / length(vec2(1., edgeSlope)));
    float coverage = smoothstep(-.5, .5, distancePx);
    float aa = min(.24, count / widthPx);
    float face = smoothstep(-aa, aa, .25 - abs(fract(q + .25) - .5));
    float light = clamp(ubuf.shading, 0., 1.) * slope;
    float shade = 1. - light * (.52 * (1. - face) + .32 * valley);
    vec3 color = fxStraight(pixel) * shade + .12 * light * face * (1. - valley);
    fragColor = fxFinish(original, fxPaint(color, pixel.a * coverage));
}
