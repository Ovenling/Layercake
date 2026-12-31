#version 440
#extension GL_GOOGLE_include_directive : require
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float petals;
    float lead;
    float glow;
    float grain;
    float speed;
    float time_offset;
    float seed;
    vec3 frame;
    vec3 cobalt;
    vec3 ruby;
    vec3 amber;
} ubuf;
#include "graphic_background.glsl"

void main() {
    float t = bgTime();
    vec2 p = bgPosition();
    float r = length(p);
    float petals = clamp(round(ubuf.petals), 5.0, 24.0);
    float stepAngle = 6.283185 / petals;
    float angle = atan(p.y, p.x + 0.00001);
    float pane = floor(angle / stepAngle + 0.5);
    float local = angle - stepAngle * pane;
    float cell = mod(pane, petals);
    float h = backgroundHash(vec2(cell, 0), ubuf.seed);

    // Fold the rosette into sectors. Pointed lancets alternate with round
    // jewels and share three circular lead bands.
    float side = abs(sin(local)) * r;
    float ray = sin(stepAngle * 0.5 - abs(local)) * r;
    float leaf = side - 0.079 * (12.0 / petals) * (1.0 - abs(r - 0.247) / 0.118);
    float gem = length(vec2(side, r * cos(local) - 0.365)) - min(0.043, 0.59 / petals);
    float borders = min(abs(r - 0.108), min(abs(r - 0.44), abs(r - 0.47)));
    // End each lancet under the jewel, keeping its amber center unbroken.
    float d = min(borders, abs(gem));
    if (gem > 0.0) d = min(d, abs(leaf));
    if (r > 0.108) d = min(d, ray);
    if (r > 0.47) d = min(d, abs(fract(r * 11.0) - 0.5) / 11.0);
    float heart = r - 0.075 + 0.018 * cos(petals * angle);
    if (r < 0.108) d = min(d, abs(heart));

    vec3 glass = mix(ubuf.cobalt, ubuf.ruby, 0.12 + 0.35 * h);
    if (leaf < 0.0) glass = mix(ubuf.ruby, ubuf.cobalt, mod(cell, 2.0));
    if (gem < 0.0 || (r > 0.44 && r < 0.47) || heart < 0.0) glass = ubuf.amber;
    if (r > 0.47) glass = mix(ubuf.cobalt, ubuf.ruby, h) * exp(-7.0 * (r - 0.47)) * 0.66;
    float grain = backgroundFbm(p * 28.0, ubuf.seed);
    float sweep = cos(6.0 * p.x + 2.0 * p.y - t + 1.7 * grain);
    float glow = clamp(ubuf.glow, 0.0, 2.0);
    vec3 color = glass * (0.50 + 0.44 * grain + glow * (0.27 + 0.28 * sweep));
    color += vec3(0.22, 0.12, 0.06) * glow * exp(-55.0 * d);
    float aa = max(0.65 / bgResolution().y, 0.5 * fwidth(d));
    float lead = clamp(ubuf.lead, 0.0, 0.025);
    float frame = (1.0 - smoothstep(lead - aa, lead + aa, d)) * min(1.0, lead / aa);
    fragColor = bgFinish(mix(ubuf.frame, color, (1.0 - frame) * clamp(1.45 - r, 0.0, 1.0)));
}
