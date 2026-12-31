#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float curvature;
    float pitch;
    float scanlines;
    float mask;
    float roll;
    float brightness;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "kinetic_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 p=v_uv*2.-1.;float curvature=clamp(ubuf.curvature,0.,.5);
    vec2 uv=(p*(1.+curvature*dot(p,p)) +1.)*.5;
    vec4 sampled=fxRead(uv);vec2 pixel=v_uv*fxResolution();float pitch=clamp(ubuf.pitch,2.,12.);
    int channel=int(mod(floor(pixel.x/pitch*3.),3.));
    vec3 mask=vec3(1.-clamp(ubuf.mask,0.,.9));mask[channel]=1.;
    float scan=1.-clamp(ubuf.scanlines,0.,.8)*(.5+.5*cos(pixel.y/pitch*2.*fxPi));
    float band=fract(v_uv.y-fxClock()+.5)-.5;
    float refresh=1.+clamp(ubuf.roll,0.,1.)*exp(-band*band/ .004);
    fragColor=fxFinish(original,fxPaint(fxStraight(sampled)*mask*scan*refresh*clamp(ubuf.brightness,0.,3.),sampled.a));
}
