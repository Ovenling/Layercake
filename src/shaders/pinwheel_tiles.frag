#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float blades;
    float twist;
    float gap;
    float shine;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "workshop_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,10.,80.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*res/size,cell=floor(p),q=fract(p)-.5;
    float h=backgroundHash(cell,seed),blades=clamp(floor(ubuf.blades+.5),3.,9.);
    float angle=dot(q,q)>.000001?atan(q.y,q.x):0.;
    float wedge=2.*fxPi/blades,a=angle+fxClock()*2.*fxPi+h*6.283185;
    float local=mod(a,wedge)/wedge,radial=length(q),gap=clamp(ubuf.gap,0.,.4);
    float radius=.46*(1.-clamp(ubuf.twist,0.,1.)*.65*local);
    float edge=1.-smoothstep(radius-1./size,radius,radial);
    edge*=smoothstep(gap*.5,gap*.5+1./size,local)*(1.-smoothstep(1.-gap*.5-1./size,1.-gap*.5,local));
    edge=max(edge,1.-smoothstep(.055,.08,radial));
    vec4 sampled=atelierCell((cell+.5)*size/res,vec2(size)/res);
    float shine=pow(max(cos(a*blades-fxClock()*2.*fxPi),0.),8.)*clamp(ubuf.shine,0.,1.5);
    fragColor=fxFinish(original,fxPaint(fxStraight(sampled)*(.75+.25*local)+shine*.35,sampled.a*edge));
}
