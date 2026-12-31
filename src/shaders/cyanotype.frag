#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float exposure;
    float contrast;
    float grain;
    float develop;
    vec3 tint;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "studio_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float seed=clamp(ubuf.seed,0.,65535.);
    float development=1.+clamp(ubuf.develop,0.,.8)*sin((v_uv.x+v_uv.y)*fxPi-fxClock()*2.*fxPi);
    float exposed=clamp(fxLuma(original)*clamp(ubuf.exposure,.2,3.)*development,0.,1.);
    float density=pow(1.-exposed,clamp(ubuf.contrast,.3,3.));
    density+=(backgroundHash(v_uv*fxResolution(),seed)-.5)*clamp(ubuf.grain,0.,.6);
    vec3 color=mix(vec3(1.,.98,.91),clamp(ubuf.tint,0.,1.),clamp(density,0.,1.));
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
