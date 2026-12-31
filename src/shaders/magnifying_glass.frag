#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float radius;
    float zoom;
    float orbit;
    float rim;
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
    float side = min(res.x, res.y);
    float radius = max(.5, side * clamp(ubuf.radius, .025, .8));
    float t = fract(fxClock()) * 2. * fxPi;
    vec2 center = clamp(vec2(ubuf.center_x, ubuf.center_y), vec2(0.), vec2(1.));
    center += vec2(cos(t), sin(t)) * clamp(ubuf.orbit, 0., 1.) * side / res;
    vec2 p = (v_uv - center) * res;
    float r = length(p);
    float edge = radius - r;
    float rim = clamp(ubuf.rim, 0., 1.);

    // A flat magnified view with a brushed rim, four alignment marks and
    // a soft contact shadow. All details follow the sampled artwork's alpha.
    vec2 uv = center + (v_uv - center) / clamp(ubuf.zoom, 1., 8.);
    vec4 pixel = fxRead(uv);
    float width = max(1., radius * .062);
    float bevel = smoothstep(-.5, .5, width - edge);
    float facing = dot(p / max(r, .001), vec2(-.6, -.8));
    float sheen = .45 + .4 * facing + .14 * cos(2. * fxPi * edge / width);
    vec3 metal = vec3(.84, .93, 1.) * max(sheen, 0.);
    float ticks = (1. - smoothstep(.25, 1.25, min(abs(p.x), abs(p.y))))
                * (1. - smoothstep(width * 2., width * 2. + 1., edge));
    vec3 color = mix(fxStraight(pixel), metal, bevel * rim);
    color = mix(color, vec3(1.), ticks * rim);
    float shadow = exp(-max(-edge, 0.) / width) * (.25 - .16 * facing);
    vec4 outside = original;
    outside.rgb *= 1. - rim * shadow;
    vec4 result = mix(outside, fxPaint(color, pixel.a), smoothstep(-.5, .5, edge));
    fragColor = fxFinish(original, result);
}
