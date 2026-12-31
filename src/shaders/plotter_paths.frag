#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float bend;
    float thickness;
    float follow;
    float trail;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "workshop_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,8.,64.);
    vec2 p=v_uv*res/size,cell=floor(p),center=(cell+.5)*size/res,q=fract(p)-.5;
    vec4 sampled=atelierCell(center,vec2(size)/res);
    vec2 gradient=kineticGradient(center,max(1.,size*.18));
    float angle=atan(gradient.y,gradient.x+.00001)*clamp(ubuf.follow,0.,1.);
    vec2 local=fxRotate(q,-angle);
    float bend=(fxLuma(sampled)-.5)*clamp(ubuf.bend,0.,1.5)*1.4;
    float d=workshopCurve(local,vec2(-.5,0),vec2(0,bend),vec2(.5,0))*size;
    float width=clamp(ubuf.thickness,.3,4.),mask=1.-smoothstep(width*.5,width*.5+.8,d);
    float pos=fract(local.x+.5-fxClock()),trail=clamp(ubuf.trail,.1,1.);
    float pen=1.-smoothstep(0.,trail,pos);
    vec3 color=fxStraight(sampled)*(.08+mask*(.4+pen*1.3));
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
