#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float separation;
    float radius;
    float center_x;
    float center_y;
    float twist;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "studio_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),center=clamp(vec2(ubuf.center_x,ubuf.center_y),vec2(0),vec2(1));
    vec2 p=(v_uv-center)*res;float time=fxClock()*2.*fxPi;
    float radial=smoothstep(0.,clamp(ubuf.radius,.05,1.5)*min(res.x,res.y),length(p));
    vec2 direction=length(p)>.0001?normalize(p):vec2(1,0);
    direction=fxRotate(direction,clamp(ubuf.twist,-1.,1.)*sin(time)*fxPi);
    vec2 offset=direction*clamp(ubuf.separation,0.,48.)*(.5+.5*sin(time))*radial/res;
    vec4 red=fxRead(v_uv+offset),blue=fxRead(v_uv-offset);
    float alpha=max(original.a,max(red.a,blue.a));
    fragColor=fxFinish(original,vec4(red.r,original.g,blue.b,alpha));
}
