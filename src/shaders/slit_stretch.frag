#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float width;
    float travel;
    float angle;
    float softness;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "kinetic_filter.glsl"

// Integral of a linear ramp from zero slope to unit slope.
float softHinge(float x, float feather) {
    if (feather <= 0.) return max(x, 0.);
    float t = clamp(x + feather, 0., 2. * feather);
    return t * t / (4. * feather) + max(0., x - feather);
}

void main() {
    vec4 original = texture(source, v_uv);
    if (ubuf.amount <= 0.) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }
    vec2 res = fxResolution();
    vec2 axis = craftDirection(ubuf.angle);
    float span = dot(abs(axis), res);
    float x = .5 + dot((v_uv - .5) * res, axis) / span;
    float cut = .5 + clamp(ubuf.travel, 0., .49) * sin(2. * fxPi * fract(fxClock()));
    float width = clamp(ubuf.width, 0., .92);
    float left = cut * (1. - width);
    float right = left + width;

    // Replace one cross-section with a plateau. Both outer regions shrink
    // by the same factor, keeping the endpoints of the projected span fixed.
    float feather = min(clamp(ubuf.softness, 0., .5), min(.5 * width, min(left, 1. - right)));
    float u = (x - softHinge(x - left, feather) + softHinge(x - right, feather)) / (1. - width);
    vec2 uv = v_uv + axis * ((u - x) * span) / res;
    fragColor = fxFinish(original, fxRead(uv));
}
