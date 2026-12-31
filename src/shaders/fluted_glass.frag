#version 440
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float rib_width;
    float angle;
    float refraction;
    float dispersion;
    float highlight;
    float amount;
    float phase;
    float speed;
    float time_offset;
} ubuf;

vec4 readSource(vec2 uv) {
    // Clamp to texel centers so the capture never samples neighboring layers.
    vec2 halfPixel = 0.5 / max(ubuf.layercake_resolution, vec2(1.0));
    return texture(source, clamp(uv, halfPixel, 1.0 - halfPixel));
}

void main() {
    vec4 original = texture(source, v_uv);
    float amount = clamp(ubuf.amount, 0.0, 1.0);
    if (amount == 0.0) {
        fragColor = original * ubuf.layercake_opacity;
        return;
    }
    vec2 resolution = max(ubuf.layercake_resolution, vec2(1.0));
    float width = max(ubuf.rib_width, 2.0);
    float angle = radians(ubuf.angle);
    vec2 normal = vec2(cos(angle), sin(angle));
    float coordinate = dot(v_uv * resolution, normal) / width
                     - ubuf.phase - (ubuf.layercake_time + ubuf.time_offset) * ubuf.speed;
    float footprint = max(fwidth(coordinate), 0.00001);
    // Fade unresolved ribs instead of creating moire at small render sizes.
    float resolved = 1.0 - smoothstep(0.25, 0.75, footprint);
    float cycle = fract(coordinate);
    float wave = sin(cycle * 6.28318530718);
    vec2 offset = normal * width * 0.24 * clamp(ubuf.refraction, 0.0, 1.0)
                * wave * resolved / resolution;
    vec4 center = readSource(v_uv + offset);
    float spread = clamp(ubuf.dispersion, 0.0, 1.0);
    vec4 red = readSource(v_uv + offset * (1.0 + spread));
    vec4 blue = readSource(v_uv + offset * (1.0 - spread));
    // Work in straight color, then restore the refracted sample's coverage.
    // Channel separation must not leak RGB into transparent pixels.
    vec3 color = vec3(red.r / max(red.a, 0.000001),
                      center.g / max(center.a, 0.000001),
                      blue.b / max(blue.a, 0.000001));
    float feather = max(0.025, footprint);
    float glint = exp(-pow((cycle - 0.08) / feather, 2.0))
                + 0.45 * exp(-pow((cycle - 0.92) / feather, 2.0));
    float light = clamp(ubuf.highlight, 0.0, 1.0) * resolved;
    color *= 1.0 - light * 0.22 * (0.5 - 0.5 * cos(cycle * 6.28318530718));
    color += vec3(0.82, 0.92, 1.0) * glint * light * 0.7;
    vec4 glass = vec4(clamp(color, 0.0, 1.0) * center.a, center.a);
    fragColor = mix(original, glass, amount) * ubuf.layercake_opacity;
}
