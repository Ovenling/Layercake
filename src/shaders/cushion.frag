#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float inflation;
    float roundness;
    float shading;
    float zoom;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "workshop_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float zoom=clamp(ubuf.zoom,.4,1.2),roundness=clamp(ubuf.roundness,.5,4.);
    vec2 p=(v_uv-.5)*2./zoom;
    float base=max(0.,1.-p.x*p.x)*max(0.,1.-p.y*p.y),height=pow(base,roundness);
    float inflation=clamp(ubuf.inflation,0.,1.5)*(.65+.35*sin(fxClock()*2.*fxPi));
    vec4 sampled=fxRead(.5+p*.5/(1.+inflation*height*.4));
    float edge=step(abs(p.x),1.)*step(abs(p.y),1.);
    vec2 gradient=-2.*p*vec2(max(0.,1.-p.y*p.y),max(0.,1.-p.x*p.x))*roundness*pow(max(base,.0001),max(roundness-1.,0.));
    vec3 normal=normalize(vec3(-gradient*inflation,1.));
    float shade=.55+.45*max(dot(normal,atelierLight(fxClock()*.5)),0.);
    fragColor=fxFinish(original,fxPaint(fxStraight(sampled)*mix(1.,shade,clamp(ubuf.shading,0.,1.)),sampled.a*edge));
}
