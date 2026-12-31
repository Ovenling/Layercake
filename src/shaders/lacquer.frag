#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float gloss;
    float width;
    float curvature;
    float roughness;
    float light_angle;
    vec3 tint;
    float phase;
    float speed;
    float time_offset;
    float seed;
} ubuf;
#include "craft_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0. || ubuf.gloss<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 p=v_uv-.5,direction=craftDirection(ubuf.light_angle);
    float t=fxClock()*2.*fxPi,width=clamp(ubuf.width,.03,.6),seed=clamp(ubuf.seed,0.,65535.);
    float peel=backgroundFbm(v_uv*fxResolution()/12.,seed)-.5;
    float curve=sin(dot(p,vec2(-direction.y,direction.x))*6.+t)*clamp(ubuf.curvature,0.,1.)*.18;
    float distance=dot(p,direction)-sin(t)*.65+curve+peel*clamp(ubuf.roughness,0.,1.)*.25;
    float reflection=exp(-pow(distance/width,2.));
    reflection+=.25*exp(-pow((distance-width*.8)/(width*.12),2.));
    float gloss=clamp(ubuf.gloss,0.,1.);
    vec3 color=fxStraight(original)*(1.+reflection*gloss*.08)+clamp(ubuf.tint,0.,1.)*reflection*gloss*.4;
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
