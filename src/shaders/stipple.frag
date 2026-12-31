#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float contrast;
    float coverage;
    float jitter;
    float animate;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "atelier_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,4.,32.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*res/size,cell=floor(p),q=fract(p)-.5;
    vec2 offset=vec2(backgroundHash(cell,seed),backgroundHash(cell,seed+1.))-.5;
    float phase=fxClock()*2.*fxPi+backgroundHash(cell,seed+2.)*2.*fxPi;
    offset*=clamp(ubuf.jitter,0.,1.)*.4;
    offset+=vec2(cos(phase),sin(phase))*clamp(ubuf.animate,0.,1.)*.15;
    vec4 sampled=atelierCell((cell+.5)*size/res,vec2(size)/res);
    float tone=clamp((fxLuma(sampled)-.5)*clamp(ubuf.contrast,.2,3.)+.5,0.,1.);
    float radius=sqrt(1.-tone)*clamp(ubuf.coverage,.2,1.5)*.5;
    float ink=1.-smoothstep(max(0.,radius-.6/size),radius+.6/size,length(q-offset));
    fragColor=fxFinish(original,fxPaint(vec3(1.-ink),original.a));
}
