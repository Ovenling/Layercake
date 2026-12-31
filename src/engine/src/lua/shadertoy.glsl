#version 440
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 layercake_frag_color;
layout(std140, binding = 0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    float layercake_frame;
    float layercake_fps;
    vec2 layercake_resolution;
    vec4 shadertoy_mouse;
    vec4 shadertoy_date;
    mat4x3 shadertoy_channel_resolution;
// USER_UNIFORMS
} ubuf;
layout(binding = 1) uniform sampler2D iChannel0;
layout(binding = 2) uniform sampler2D iChannel1;
layout(binding = 3) uniform sampler2D iChannel2;
layout(binding = 4) uniform sampler2D iChannel3;
#define iResolution vec3(ubuf.layercake_resolution, 1.0)
#define iTime (ubuf.layercake_time)
#define iTimeDelta (1.0 / max(ubuf.layercake_fps, 1.0))
#define iFrameRate (ubuf.layercake_fps)
#define iFrame int(ubuf.layercake_frame)
#define iMouse (ubuf.shadertoy_mouse)
#define iDate (ubuf.shadertoy_date)
#define iChannelTime vec4(ubuf.layercake_time)
#define iChannelResolution (ubuf.shadertoy_channel_resolution)
#define iSampleRate 44100.0
#define iParams ubuf
#line 1
// USER_CODE
void main() {
    vec4 color = vec4(0.0);
    vec2 fragCoord = vec2(v_uv.x, 1.0 - v_uv.y) * ubuf.layercake_resolution;
    mainImage(color, fragCoord);
    layercake_frag_color = vec4(color.rgb * color.a, color.a) * ubuf.layercake_opacity;
}
