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
    if (ubuf.amount <= 0. || progress >= 1.) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }
    if (progress <= 0.) {
        fragColor = fxFinish(original, vec4(0.));
        return;
    }

    vec2 res = fxResolution();
    vec2 point = v_uv * res;
    float pitch = max(2., round(min(res.x, res.y) * .137 * clamp(ubuf.scale, .35, 2.4)));
    vec2 cell = floor(point / pitch);
    vec2 corner = cell * pitch;
    vec2 size = min(vec2(pitch), res - corner);
    vec2 middle = corner + size * .5;
    vec2 origin = clamp(vec2(ubuf.center_x, ubuf.center_y), 0., 1.);
    float diagonal = clamp(.5 + dot(middle / res - origin, vec2(.61, .39)), 0., 1.);
    float jitter = backgroundHash(cell, clamp(ubuf.seed, 0., 65535.));
    float delay = diagonal * .54 + jitter * .047;
    float elapsed = clamp((progress - delay) / .365, 0., 1.);
    if (elapsed <= 0.) {
        fragColor = fxFinish(original, vec4(0.));
        return;
    }
    if (elapsed >= 1.) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }

    // Counter-rotation alternates by row. Only the thin backing is visible
    // before the tile rotates edge-on and its artwork turns toward the camera.
    float turn = (1. - smoothstep(0., 1., elapsed)) * 1.94;
    float face = cos(turn);
    float side = mod(cell.y, 2.) < 1. ? -1. : 1.;
    vec2 local = point - middle;
    float height = max(size.y * .5, .5);
    float taper = 1. - sin(turn) * (.075 - .075 * side * local.y / height);
    float projection = max(.008, abs(face) * taper);
    float bevel = sin(turn) * 1.15;
    float halfWidth = size.x * .5 * projection;
    float edge = halfWidth - abs(local.x);
    float silhouette = smoothstep(-.55, .55, edge - bevel);
    vec2 samplePoint = middle + vec2(local.x / projection, local.y);
    vec2 lower = corner + min(vec2(.5), size * .5);
    vec2 upper = corner + size - min(vec2(.5), size * .5);
    vec4 tile = fxRead(clamp(samplePoint, lower, upper) / res);
    float rim = 1. - smoothstep(bevel, bevel + 2.1, edge);
    float landing = smoothstep(.76, 1., elapsed);
    vec3 ink = fxStraight(tile);
    vec3 back = mix(ubuf.color, ubuf.accent, .25 + .28 * jitter);
    vec3 shade = face < 0. ? back : ink * mix(.64, 1., face);
    vec3 lit = mix(shade, ubuf.accent, rim * sin(turn) * .69);
    float fade = smoothstep(0., .14, elapsed);
    vec4 flipped = fxPaint(lit, tile.a * silhouette * fade);

    // Converge to the unfiltered sample independently as each tile settles.
    fragColor = fxFinish(original, mix(flipped, original, landing));
}
