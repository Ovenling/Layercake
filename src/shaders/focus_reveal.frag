#version 440
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(binding = 1) uniform sampler2D source;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float progress;
    float angle;
    float softness;
    float blur;
    float edge_width;
    float glow;
    float trail;
    float turbulence;
    float detail;
    float speed;
    float time_offset;
    float seed;
    vec3 edge_color;
    vec3 haze_color;
} ubuf;

float hash(vec2 p) {
    p = fract((p + ubuf.seed * 0.73) * vec2(123.34, 345.45));
    p += dot(p, p + 34.345);
    return fract(p.x * p.y);
}
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
               mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
vec4 sampleSource(vec2 uv) {
    if (any(lessThan(uv, vec2(0))) || any(greaterThan(uv, vec2(1)))) return vec4(0);
    return texture(source, uv);
}
vec4 blurred(vec2 uv, vec2 radius) {
    vec4 col = sampleSource(uv);
    float total = 1.0;
    for (int i = 0; i < 24; ++i) {
        float a = float(i) * 2.39996323;
        float r = sqrt((float(i) + 0.5) / 24.0) * 2.5;
        float weight = exp(-r * r * 0.5);
        col += sampleSource(uv + vec2(cos(a), sin(a)) * radius * r) * weight;
        total += weight;
    }
    return col / total;
}
void main() {
    // Endpoints are exact, including premultiplied alpha and the source colors.
    if (ubuf.progress <= 0.0) { fragColor = vec4(0); return; }
    vec4 original = sampleSource(v_uv);
    if (ubuf.progress >= 1.0) { fragColor = original * ubuf.layercake_opacity; return; }
    vec2 resolution = max(ubuf.layercake_resolution, vec2(1));
    float aspect = resolution.x / resolution.y;
    vec2 p = (v_uv - 0.5) * vec2(aspect, 1);
    float a = radians(ubuf.angle);
    vec2 direction = vec2(cos(a), sin(a));
    float extent = max(dot(abs(direction), vec2(aspect, 1)), 0.001);
    float coord = dot(p, direction) / extent + 0.5;
    float t = (ubuf.layercake_time + ubuf.time_offset) * ubuf.speed;
    float detail = max(ubuf.detail, 0.01);
    vec2 warp = vec2(noise(p * detail * 4.0 + vec2(t * 0.13, -t * 0.2)),
                     noise(p * detail * 4.0 + vec2(5.2 - t * 0.11, 1.7))) - 0.5;
    vec2 flowDomain = p * detail * vec2(8.0, 12.0) + warp * 2.4;
    float n = noise(flowDomain) * 0.6 + noise(flowDomain * 2.04 + 7.13) * 0.3
            + noise(flowDomain * 4.3 - 2.8) * 0.1;
    float fine = noise(flowDomain * 2.8 + vec2(-t * 0.1, t * 0.18));
    float soft = max(ubuf.softness, 0.0001);
    float margin = soft * (0.55 + abs(ubuf.turbulence) * 0.5);
    float boundary = mix(-margin, 1.0 + margin, ubuf.progress);
    float distance = coord - boundary + (n - 0.5) * ubuf.turbulence * soft;
    float mask = 1.0 - smoothstep(-soft * 0.45, soft * 0.55, distance);
    vec2 pixelRadius = vec2(clamp(ubuf.blur, 0.0, 96.0)) / resolution;
    vec2 flow = vec2(n - 0.5, fine - 0.5) * pixelRadius * ubuf.turbulence * 2.0;
    vec4 diffuse = blurred(v_uv + flow, pixelRadius);
    float trail = max(ubuf.trail, 0.0001);
    float ghost = exp(-max(distance, 0.0) / trail * 1.5) * (1.0 - mask) * 0.65;
    // Fade the entire boundary toward either endpoint, preventing endpoint pops.
    float endpoint = smoothstep(0.0, soft + trail, ubuf.progress)
                   * smoothstep(0.0, soft + trail, 1.0 - ubuf.progress);
    vec4 content = original * mask + diffuse * ghost * endpoint;
    float edge = exp(-abs(distance) / max(ubuf.edge_width, 0.0001));
    float wisps = pow(max(1.0 - abs(n * 2.0 - 1.0), 0.0), 14.0);
    float halo = blurred(v_uv + flow * 5.0, pixelRadius * 4.0).a;
    float aura = exp(-abs(distance) / max(ubuf.edge_width * 3.0, 0.0001));
    float light = (edge * diffuse.a * 1.8 + (aura + ghost * 0.10) * wisps * halo * 6.0)
                * max(ubuf.glow, 0.0) * endpoint;
    float lightAlpha = 1.0 - exp(-light * 2.0);
    vec3 hue = mix(ubuf.haze_color, ubuf.edge_color, 0.6 + n * 0.4);
    // Composite light behind the captured content, keeping RGB premultiplied.
    vec3 rgb = content.rgb + hue * lightAlpha * (1.0 - content.a);
    float alpha = content.a + lightAlpha * (1.0 - content.a);
    fragColor = vec4(rgb, alpha) * ubuf.layercake_opacity;
}
