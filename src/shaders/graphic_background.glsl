#include "background_noise.glsl"

// Centered coordinates in units of canvas height keep circles round.
vec2 bgResolution() { return max(ubuf.layercake_resolution, vec2(1.0)); }
vec2 bgPosition() { return (v_uv - 0.5) * bgResolution() / bgResolution().y; }
float bgTime() { return ubuf.layercake_time * ubuf.speed + ubuf.time_offset; }

vec4 bgFinish(vec3 color) {
    float grain = backgroundHash(v_uv * bgResolution(), ubuf.seed) - 0.5;
    color += grain * clamp(ubuf.grain, 0.0, 0.25);
    return vec4(clamp(color, 0.0, 1.0), 1.0) * ubuf.layercake_opacity;
}
