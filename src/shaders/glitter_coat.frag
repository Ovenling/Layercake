#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float density;
    float intensity;
    float sharpness;
    vec3 tint;
    float phase;
    float speed;
    float time_offset;
    float seed;
} ubuf;
#include "craft_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0. || ubuf.intensity<=0. || ubuf.density<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float size=clamp(ubuf.size,3.,32.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*fxResolution()/size,cell=floor(p);
    float random=backgroundHash(cell,seed);
    if(random>=clamp(ubuf.density,0.,1.)) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 center=.5+.4*(vec2(backgroundHash(cell,seed+1.),backgroundHash(cell,seed+2.))-.5);
    vec2 d=abs(fract(p)-center);
    float sharpness=clamp(ubuf.sharpness,0.,1.);
    float star=max(exp(-d.x*80.-d.y*10.),exp(-d.y*80.-d.x*10.));
    star+=exp(-dot(d,d)*180.)*.4;
    // Coverage, position and timing use independent hashes. Increasing density
    // must not select only grains in the same dark part of their sparkle cycle.
    float timing=backgroundHash(cell,seed+3.),rate=backgroundHash(cell,seed+4.);
    float twinkle=pow(.5+.5*sin(fxClock()*2.*fxPi*(.8+rate*.7)+timing*2.*fxPi),mix(2.,16.,sharpness));
    float energy=star*twinkle*clamp(ubuf.intensity,0.,3.)*(.25+.75*fxLuma(original));
    vec3 color=fxStraight(original)+clamp(ubuf.tint,0.,1.)*energy;
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
