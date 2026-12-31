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
    float contrast;
    float colorize;
    float angle;
    vec3 first_color;
    vec3 second_color;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "aicolor_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 p=fxRotate((v_uv-.5)*fxResolution(),
        radians(clamp(ubuf.angle,-3600.,3600.)))/clamp(ubuf.size,12.,160.);
    float clock=fxClock(),bend=clamp(ubuf.bend,0.,1.);
    vec2 q=p+bend*vec2(.65*sin(p.y*2.4+clock*2.*fxPi),
        .48*sin(p.x*2.1-clock*1.7*fxPi));
    float field=sin(q.x*fxPi+clock)*sin(q.y*fxPi-clock*.7);
    float aa=max(fwidth(field),.005);
    float checker=smoothstep(-aa,aa,field);
    vec3 sourceColor=fxStraight(original);
    float tone=clamp((fxLuma(original)-.5)*(1.+clamp(ubuf.contrast,0.,1.)*1.8)+.5,0.,1.);
    vec3 first=clamp(ubuf.first_color,vec3(0),vec3(1))*(.14+.86*tone);
    vec3 second=clamp(ubuf.second_color,vec3(0),vec3(1))*(1.-.78*tone);
    vec3 color=mix(sourceColor,mix(first,second,checker),clamp(ubuf.colorize,0.,1.));
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
