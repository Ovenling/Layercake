#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float gap;
    float lift;
    float angle;
    float shading;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "themed_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),axis=craftDirection(ubuf.angle),perp=vec2(-axis.y,axis.x);
    float size=clamp(ubuf.size,8.,96.),p=dot(v_uv*res,axis)/size,strip=floor(p),q=fract(p);
    float h=backgroundHash(vec2(strip,0),clamp(ubuf.seed,0.,65535.)),cycle=fxClock()*2.*fxPi+h*6.28;
    float lift=clamp(ubuf.lift,0.,32.)*sin(cycle);
    vec4 sampled=fxRead(v_uv-perp*lift/res);
    float gap=clamp(ubuf.gap,0.,.3),edge=min(q,1.-q);
    float mask=smoothstep(gap*.5,gap*.5+1./size,edge);
    float shade=1.-clamp(ubuf.shading,0.,1.)*(.15+.25*(1.-cos(cycle))+.2*exp(-edge*size/2.));
    fragColor=fxFinish(original,fxPaint(fxStraight(sampled)*shade,sampled.a*mask));
}
