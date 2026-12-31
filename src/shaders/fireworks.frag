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
    float count;
    float shape_point_count;
    vec4 shape_points[36];
} ubuf;
#define LAYERCAKE_PROGRESS_ONLY
#include "source_filter.glsl"

vec2 burstShapePoint(int index) {
    vec4 pair = ubuf.shape_points[index / 2];
    return index % 2 == 0 ? pair.xy : pair.zw;
}

float segmentDistance(vec2 p, vec2 a, vec2 b) {
    vec2 travel = b - a;
    return length(p - a - travel * clamp(dot(p - a, travel) / max(dot(travel, travel), 1e-7), 0., 1.));
}

vec2 rocketPosition(float t) {
    return vec2(-.072 * (1. - t * t), .54 * (1. - t));
}

vec2 sparkPosition(vec2 direction, float velocity, float t) {
    return direction * velocity * (1. - exp(-2.55 * t)) + vec2(0., .16 * t * t);
}

vec2 shapedSparkPosition(vec2 target, float t) {
    return target * .84 * (1. - exp(-2.55 * t)) + vec2(0., .13 * t * t);
}

vec4 starburst(vec2 p, float progress, float size, float seed, float pixel,
               vec3 color, vec3 accent) {
    if (progress <= 0. || progress >= 1. || dot(p, p) > size * size * .49)
        return vec4(0.);
    float opacity = smoothstep(0., .04, progress) * (1. - smoothstep(.48, .98, progress));
    bool hasShape = ubuf.shape_point_count >= 72.;
    int count = hasShape ? 72 : 56;
    vec4 sparks = vec4(0.);
    for (int index = 0; index < count; ++index) {
        vec2 key = vec2(float(index), 1.);
        float angle = 2. * fxPi * (float(index) + .85 * backgroundHash(key, seed)) / float(count);
        vec2 direction = vec2(cos(angle), sin(angle));
        float vitality = backgroundHash(key, seed + 3.);
        float velocity = mix(.18, .49, vitality);
        // An outlined burst expands as a whole while each spark flickers independently.
        float life = hasShape ? progress : progress * mix(.82, 1.1, backgroundHash(key, seed + 5.));
        float tailTime = max(0., life - .09 - .08 * vitality);
        vec2 head, tail;
        if (hasShape) {
            vec2 target = burstShapePoint(index);
            head = size * shapedSparkPosition(target, life);
            tail = size * shapedSparkPosition(target, tailTime);
        } else {
            head = size * sparkPosition(direction, velocity, life);
            tail = size * sparkPosition(direction, velocity, tailTime);
        }
        float width = max(pixel, size * mix(.0017, .004, vitality));
        float distance = segmentDistance(p, tail, head);
        float core = 1. - smoothstep(width * .45, width + pixel, distance);
        float glow = exp(-distance / (width * 3.4)) * .68;
        float tip = exp(-length(p - head) / (width * 2.5));
        float twinkle = .65 + .35 * sin(15. * fxPi * life + vitality * 16.);
        float alpha = clamp((core * .78 + glow + tip * .55) * twinkle * opacity, 0., 1.);
        float warmth = mix(vitality, .83, smoothstep(.4, 1., life));
        vec3 tint = mix(color, accent, warmth);
        tint = mix(tint, vec3(1.), min(.85, core * .65 + tip * .2));
        vec4 spark = fxPaint(tint, alpha);
        sparks = spark + sparks * (1. - spark.a);
    }
    float flash = exp(-progress * 25.) * smoothstep(0., .015, progress);
    vec4 flare = fxPaint(mix(accent, vec3(1.), .64),
                        exp(-length(p) / (size * .031)) * flash * .9);
    return sparks + flare * (1. - sparks.a);
}

vec4 rocketBurst(vec2 p, float t, float pixel, float seed) {
    // One rocket leaves a fading arc before it bursts.
    float flight = min(t / .25, 1.);
    vec2 rocket = rocketPosition(flight);
    float reach = length(p - rocket);
    float head = exp(-reach * 165.) * (1. - smoothstep(.23, .275, t));
    float trail = 0.;
    for (int index = 1; index <= 7; ++index) {
        float age = float(index) / 8.;
        vec2 point = rocketPosition(max(0., flight - age * .29));
        float grain = backgroundHash(vec2(float(index), floor(flight * 13.)), seed);
        point.x += (grain - .5) * age * .019;
        trail += exp(-length(p - point) * 190.) * (1. - age) * .45;
    }
    float ignite = smoothstep(0., .018, t);
    vec4 overlay = fxPaint(mix(ubuf.accent, vec3(1.), .8 * head), clamp(
        (head + trail * (1. - smoothstep(.25, .39, t))) * ignite, 0., 1.));

    vec4 burst = starburst(p, (t - .25) / .73, 1.10, seed, pixel, ubuf.color, ubuf.accent);
    return burst + overlay * (1. - burst.a);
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
    float seed = clamp(ubuf.seed, 0., 65535.);
    int rocketCount = int(floor(clamp(ubuf.count, 1., 8.) + .5));

    vec4 overlay = vec4(0.);
    if (rocketCount == 1) {
        overlay = rocketBurst((v_uv - center) * res / unit, t, 1. / unit, seed);
    } else {
        // Keep the row together near the capture edges and fit each burst to its slot.
        float spacing = min(res.x / float(rocketCount), unit * 1.17);
        float halfRow = min(res.x * .5, spacing * float(rocketCount) * .5);
        float rowCenter = clamp(center.x * res.x, halfRow, res.x - halfRow);
        float rocketUnit = min(unit, spacing * .86);
        float first = rowCenter - spacing * float(rocketCount - 1) * .5;
        for (int index = 0; index < rocketCount; ++index) {
            vec2 origin = vec2(first + spacing * float(index), center.y * res.y);
            vec2 p = (v_uv * res - origin) / rocketUnit;
            if (any(greaterThan(abs(p), vec2(.77)))) continue;
            vec4 rocket = rocketBurst(p, t, 1. / rocketUnit, seed + float(index) * 137.);
            overlay = rocket + overlay * (1. - rocket.a);
        }
    }
    fragColor = fxFinish(original, overlay + original * (1. - overlay.a));
}
