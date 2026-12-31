#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float sectors;
    float zoom;
    float angle;
    float center_x;
    float center_y;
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
    vec2 res = fxResolution();
    vec2 center = clamp(vec2(ubuf.center_x, ubuf.center_y), vec2(0.), vec2(1.));
    vec2 p = (v_uv - center) * res;
    float radius = length(p);
    float theta = radius > .0001 ? atan(p.y, p.x) : 0.;
    float count = clamp(floor(ubuf.sectors + .5), 2., 32.);
    float span = 2. * fxPi / count;
    float clock = 2. * fxPi * fract(fxClock());

    // Each period contains a wedge and its reflection. Keep its two seams
    // continuous while the mirrors and the artwork turn at different rates.
    float wedge = abs(mod(theta - .35 * sin(clock) + span * .5, span) - span * .5);
    float angle = radians(clamp(ubuf.angle, -3600., 3600.)) + clock + wedge - span * .25;
    vec2 ray = vec2(cos(angle), sin(angle));
    vec2 uv = center + ray * (radius / clamp(ubuf.zoom, .25, 5.)) / res;

    // Reflect the capture at its edges to fill even very wide compositions.
    uv = 1. - abs(mod(uv, 2.) - 1.);
    fragColor = fxFinish(original, fxRead(uv));
}
