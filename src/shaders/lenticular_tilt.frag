#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float pitch;
    float shift;
    float tilt;
    float ridge;
    float angle;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "kinetic_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float angle=radians(clamp(ubuf.angle,-3600.,3600.));
    vec2 p=fxRotate(v_uv*res,-angle);float pitch=clamp(ubuf.pitch,3.,80.);
    float rib=fract(p.x/pitch),clock=fxClock()*2.*fxPi;
    float view=sin(clock+floor(p.x/pitch)*.06)*clamp(ubuf.tilt,0.,1.);
    float displacement=(view+(rib-.5)*.35)*clamp(ubuf.shift,0.,64.);
    vec4 sampled=fxRead(v_uv+fxRotate(vec2(displacement,0),angle)/res);
    float shade=1.-clamp(ubuf.ridge,0.,1.)*(.5+.5*cos(rib*2.*fxPi+view*2.));
    fragColor=fxFinish(original,fxPaint(fxStraight(sampled)*shade,sampled.a));
}
