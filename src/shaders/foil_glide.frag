#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float position;
    float angle;
    float width;
    float softness;
    float intensity;
    float bands;
    float ripple;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 pearl;
    vec3 gold;
    vec3 violet;
    vec3 cyan;
} ubuf;

#include "background_noise.glsl"

vec3 spectrum(float u) {
    vec3 color = mix(ubuf.gold, ubuf.violet, smoothstep(0.20, 0.55, u));
    color = mix(color, ubuf.cyan, smoothstep(0.52, 0.76, u));
    return mix(color, ubuf.pearl, smoothstep(0.76, 0.98, u));
}

void main() {
    vec4 original = texture(source, v_uv);
    // No generated pixels, including in counters and partially transparent edges.
    if (ubuf.intensity <= 0.0 || ubuf.width <= 0.0) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }
    vec2 resolution = max(ubuf.layercake_resolution, vec2(1.0));
    vec2 extent = vec2(resolution.x / resolution.y, 1.0);
    vec2 p = (v_uv - 0.5) * extent;
    float a = radians(ubuf.angle);
    vec2 normal = vec2(-sin(a), cos(a));
    float projection = max(dot(abs(normal), extent), 0.0001);
    float coordinate = dot(p, normal) / projection + 0.5;
    float t = (ubuf.layercake_time + ubuf.time_offset) * ubuf.speed;
    float surface = backgroundFbm(p * 5.0 + vec2(t * 0.07, -t * 0.09), ubuf.seed);
    float phase = coordinate * clamp(ubuf.bands, 1.0, 16.0) - ubuf.position - t;
    phase += (surface - 0.5) * clamp(ubuf.ripple, 0.0, 1.0) * 0.45;
    // Periodic phase gives seamless travel and direct, history-free seeking.
    float distance = fract(phase + 0.5) - 0.5;
    float halfWidth = clamp(ubuf.width, 0.0001, 0.49);
    float footprint = max(fwidth(phase), 0.00001);
    float feather = max(halfWidth * clamp(ubuf.softness, 0.0, 1.0), footprint);
    float envelope = 1.0 - smoothstep(max(halfWidth - feather, 0.0),
                                      halfWidth + footprint, abs(distance));
    // Suppress under-resolved stripes instead of flickering at small node sizes.
    envelope = mix(envelope, halfWidth * 2.0, smoothstep(0.25, 0.75, footprint));
    float u = clamp(distance / (halfWidth * 2.0) + 0.5, 0.0, 1.0);
    vec3 base = original.rgb / max(original.a, 0.000001);
    float luminance = dot(base, vec3(0.2126, 0.7152, 0.0722));
    float glintPosition = 0.32 + (surface - 0.5) * 0.18;
    float glint = exp(-pow((u - glintPosition) / 0.055, 2.0));
    float textureLight = 0.85 + surface * 0.30
                       + (backgroundNoise(p * 120.0, ubuf.seed) - 0.5)
                         * clamp(ubuf.grain, 0.0, 1.0);
    float reflectionShadow = exp(-pow((u - 0.54) / 0.13, 2.0));
    vec3 foil = spectrum(u) * (0.55 + luminance * 0.45)
              * (1.0 - reflectionShadow * 0.30) + base * 0.08;
    foil = clamp(foil * textureLight + ubuf.pearl * glint * 0.65, 0.0, 1.0);
    float amount = clamp(ubuf.intensity, 0.0, 1.0) * envelope;
    fragColor = vec4(mix(original.rgb, foil * original.a, amount), original.a)
              * ubuf.layercake_opacity;
}
