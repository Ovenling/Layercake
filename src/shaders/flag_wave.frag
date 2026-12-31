#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float amplitude;
    float wavelength;
    float flutter;
    float shading;
    float angle;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "workshop_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float amplitude=clamp(ubuf.amplitude,0.,48.);
    if(amplitude<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),axis=craftDirection(ubuf.angle),perp=vec2(-axis.y,axis.x);
    vec2 p=v_uv*res;float along=dot(p,axis),across=dot(p,perp);
    float wave=along/clamp(ubuf.wavelength,12.,256.)*2.*fxPi-fxClock()*2.*fxPi;
    float flutter=clamp(ubuf.flutter,0.,1.),secondary=across/clamp(ubuf.wavelength,12.,256.)*3.+fxClock()*4.;
    float offset=amplitude*(sin(wave)+flutter*.35*sin(wave*1.7+secondary));
    vec4 sampled=fxRead(v_uv-perp*offset/res);
    float slope=amplitude/clamp(ubuf.wavelength,12.,256.)*2.*fxPi*(cos(wave)+flutter*.6*cos(wave*1.7+secondary));
    float light=.58+.42*max(dot(normalize(vec3(perp*slope,1.)),normalize(vec3(-.4,-.6,1.))),0.);
    fragColor=fxFinish(original,fxPaint(fxStraight(sampled)*mix(1.,light,clamp(ubuf.shading,0.,1.)),sampled.a));
}
