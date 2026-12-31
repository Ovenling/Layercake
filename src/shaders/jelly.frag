#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float stretch; float wobble; float frequency; float damping;
    float phase; float speed; float time_offset;
} ubuf;
#include "source_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),aspect=res/min(res.x,res.y);
    float t=fxClock(),wave=t*2.*fxPi;
    float decay=exp(-clamp(ubuf.damping,0.,10.)*max(t,0.));
    float stretch=1.+clamp(ubuf.stretch,0.,.5)*decay*sin(wave);
    vec2 p=(v_uv-.5)*aspect;
    p*=vec2(1./stretch,stretch);
    float f=clamp(ubuf.frequency,.1,20.)*2.*fxPi;
    vec2 ripple=vec2(sin(p.y*f-wave),sin(p.x*f*.73+wave*1.13));
    p+=ripple*clamp(ubuf.wobble,0.,.2)*decay;
    fragColor=fxFinish(original,fxRead(p/aspect+.5));
}
