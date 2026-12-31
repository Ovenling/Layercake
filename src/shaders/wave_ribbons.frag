#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float band_height;
    float amplitude;
    float twist;
    float frequency;
    float angle;
    float phase;
    float speed;
    float time_offset;
} ubuf;
#include "craft_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float height=clamp(ubuf.band_height,6.,128.),angle=radians(clamp(ubuf.angle,-3600.,3600.));
    vec2 p=fxRotate((v_uv-.5)*res,-angle);
    float row=floor(p.y/height),local=fract(p.y/height)-.5;
    float wave=sin(row*clamp(ubuf.frequency,.05,3.)-fxClock()*2.*fxPi);
    float face=1.-clamp(ubuf.twist,0.,.95)*(.5+.5*wave);
    vec2 q=vec2(p.x+wave*clamp(ubuf.amplitude,0.,64.),(row+.5+local/face)*height);
    vec4 sampled=fxRead(fxRotate(q,angle)/res+.5);
    float mask=1.-smoothstep(face*.5-.5/height,face*.5,abs(local));
    vec3 color=fxStraight(sampled)*(.65+.35*face);
    fragColor=fxFinish(original,fxPaint(color,sampled.a*mask));
}
