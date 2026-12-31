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

struct FireVolume {
    vec3 light;
    float weight;
    float density;
};

void addBillow(inout FireVolume volume, vec2 point, vec2 center, float radius,
               float depth, float heat, float seed) {
    vec2 local = (point - center) / radius;
    if (dot(local, local) > 1.35) return;

    // A little low-frequency displacement breaks the silhouette. The shading
    // comes from the curved billow surface so the lobes stay readable.
    float variation = backgroundNoise(local * 4.8 + 6., seed);
    float fine = backgroundNoise(local * 10.5 - 8., seed + 13.);
    float distance = length(local) + .14 * (variation - .5) + .045 * (fine - .5);
    float coverage = 1. - smoothstep(.87, 1.055, distance);
    if (coverage <= 0.) return;

    float surface = sqrt(max(0., 1. - distance * distance));
    vec3 normal = normalize(vec3(local, max(.02, surface)));
    vec3 lamp = normalize(vec3(-.45, -.57, .70));
    float light = .15 + .85 * max(0., dot(normal, lamp));
    float rim = pow(1. - surface, 2.) * light;
    vec3 soot = mix(vec3(.095, .068, .081), vec3(.51, .43, .40), light);
    soot = mix(soot, ubuf.color, heat * (.16 + .19 * rim));
    float temperature = clamp(heat * (.46 + .53 * surface + .20 * light)
                                  + (variation - .5) * .15, 0., 1.);
    vec3 flame = mix(ubuf.color * .42, ubuf.color, .23 + .67 * light);
    flame = mix(flame, ubuf.accent, smoothstep(.24, .92, temperature));
    flame = mix(flame, vec3(1., .982, .923), smoothstep(.77, 1., temperature) * .88);
    vec3 lit = mix(soot, flame, smoothstep(.12, .79, temperature));

    // Depth-weighted shading gives overlap without hard seams where two
    // billows exchange which surface is nearer.
    float weight = coverage * exp2(4.2 * (depth + surface * .38 - 1.));
    volume.light += lit * weight;
    volume.weight += weight;
    volume.density += coverage * mix(.56, 1.07, heat);
}

vec4 fireball(vec2 point, float progress, float seed) {
    float expansion = 1. - exp(-8.2 * progress);
    float radius = mix(.037, .34, expansion);
    vec2 lift = vec2(0., -.16 * progress);
    vec2 field = (point - lift) / radius;
    if (dot(field, field) > 3.65) return vec4(0.);

    float heat = 1. - smoothstep(.14, .67, progress);
    FireVolume volume = FireVolume(vec3(0.), 0., 0.);
    addBillow(volume, field, vec2(0., .02), .63, .67, heat, seed + 29.);
    for (int index = 0; index < 12; ++index) {
        vec2 key = vec2(float(index), 17.);
        float shape = backgroundHash(key, seed + 4.);
        float depth = backgroundHash(key, seed + 8.);
        float angle = 2. * fxPi * (float(index) + shape * .66) / 12.;
        vec2 direction = vec2(cos(angle), sin(angle));
        float radiusAtTime = mix(.27, .71, depth) * expansion;
        vec2 center = direction * radiusAtTime + vec2(0., -.15 * progress * shape);
        float extent = mix(.32, .57, shape) * mix(.73, 1., expansion);
        float temperature = heat * mix(.52, .96, 1. - depth);
        addBillow(volume, field, center, extent, .23 + .50 * depth, temperature,
                  seed + float(index) * 11.);
    }
    if (volume.weight <= 1e-6) return vec4(0.);
    vec3 color = volume.light / volume.weight;
    float opacity = (1. - exp(-volume.density * 2.5))
        * smoothstep(0., .030, progress) * (1. - smoothstep(.54, 1., progress));
    return fxPaint(color, opacity);
}

void main() {
    vec4 original = texture(source, v_uv);
    float progress = ubuf.progress;
    if (ubuf.amount <= 0. || progress <= 0. || progress >= 1.) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }
    vec2 resolution = fxResolution();
    vec2 center = clamp(vec2(ubuf.center_x, ubuf.center_y), 0., 1.);
    float unit = min(resolution.x, resolution.y) * clamp(ubuf.scale, .15, 4.);
    vec2 point = (v_uv - center) * resolution / unit;
    float seed = clamp(ubuf.seed, 0., 65535.);

    float ignition = smoothstep(0., .018, progress) * exp(-15. * progress);
    vec4 flash = fxPaint(mix(ubuf.accent, vec3(1.), .53),
                         exp(-length(point) * 11.) * ignition * .73);
    vec4 body = fireball(point, progress, seed);
    vec4 overlay = body + flash * (1. - body.a);
    fragColor = fxFinish(original, overlay + original * (1. - overlay.a));
}
