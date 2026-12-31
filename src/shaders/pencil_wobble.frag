#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float jitter;
    float scale;
    float width;
    float strength;
    float paper;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "kinetic_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float scale=clamp(ubuf.scale,4.,128.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*res/scale;
    vec2 jitter=vec2(backgroundNoise(p+vec2(fxClock(),0),seed),backgroundNoise(p+vec2(0,fxClock()),seed+1.))-.5;
    vec2 uv=v_uv+jitter*clamp(ubuf.jitter,0.,8.)/res;
    float edge=clamp(length(kineticGradient(uv,clamp(ubuf.width,.4,5.)))*3.,0.,1.);
    vec3 color=mix(fxStraight(original),vec3(1.,.98,.93),clamp(ubuf.paper,0.,.8));
    color*=1.-edge*clamp(ubuf.strength,0.,1.);
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
