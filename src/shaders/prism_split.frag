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

vec4 tintedPane(vec2 point, vec2 origin, vec2 shift, float angle, float opening,
                float unit, vec2 resolution, vec3 tint) {
    vec2 local = fxRotate(point - shift, -angle);
    vec4 sampleColor = fxRead((origin + local) / resolution);
    vec3 sourceColor = fxStraight(sampleColor);
    float tone = dot(sourceColor, vec3(.2126, .7152, .0722));
    vec3 filtered = mix(sourceColor, tint * (.36 + .51 * tone), .77);
    // A narrow reflection stays inside the pane's own silhouette.
    float reflection = abs(dot(local / unit, vec2(.79, .61)) + .28 - .52 * opening);
    float gleam = (1. - smoothstep(.014, .082, reflection)) * opening;
    filtered = mix(filtered, vec3(.98, .99, 1.), .24 * gleam);
    return fxPaint(filtered, sampleColor.a * .85 * opening);
}

void main() {
    vec4 original = texture(source, v_uv);
    float progress = ubuf.progress;
    if (ubuf.amount <= 0. || progress <= 0. || progress >= 1.) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }

    float opening = smoothstep(0., .30, progress) * (1. - smoothstep(.43, .94, progress));
    if (opening <= 0.) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }
    vec2 res = fxResolution();
    vec2 origin = clamp(vec2(ubuf.center_x, ubuf.center_y), 0., 1.) * res;
    vec2 point = v_uv * res - origin;
    float unit = min(res.x, res.y) * clamp(ubuf.scale, .15, 4.);
    float seed = clamp(ubuf.seed, 0., 65535.);
    float lean = mix(-.23, -.09, backgroundHash(vec2(11., 3.), seed));
    vec2 axis = vec2(cos(lean), sin(lean));
    vec2 separation = axis * .255 * unit * opening;
    float rotation = .16 * opening;
    vec4 left = tintedPane(point, origin, -separation, -rotation, opening, unit, res, ubuf.color);
    vec4 right = tintedPane(point, origin, separation, rotation, opening, unit, res, ubuf.accent);
    vec4 fan = right + left * (1. - right.a);
    // The neutral front pane retains the image and lets the overlap show through.
    vec4 front = fxRead(v_uv + vec2(0., .028 * unit * opening / res.y)) * (1. - .21 * opening);
    fragColor = fxFinish(original, front + fan * (1. - front.a));
}
