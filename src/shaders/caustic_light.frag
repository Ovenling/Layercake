#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float scale; float intensity; float sharpness; float distortion;
    vec3 color; float phase; float speed; float time_offset; float seed;
} ubuf;
#include "source_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float t=fxClock(),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*fxResolution()/clamp(ubuf.scale,8.,256.)-vec2(t*.5,t*.3);
    p+=(vec2(backgroundNoise(p*.7+vec2(t,0),seed),backgroundNoise(p*.7+vec2(13,-t),seed+1.))-.5)*clamp(ubuf.distortion,0.,1.)*2.;
    vec2 cell=floor(p);float first=100.,second=100.;
    for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x) {
        vec2 id=cell+vec2(x,y);
        vec2 phase=vec2(backgroundHash(id,seed),backgroundHash(id,seed+2.))*2.*fxPi;
        vec2 center=id+.5+.35*sin(phase+t*2.*fxPi);
        float distance=length(p-center);
        if(distance<first) {second=first;first=distance;}
        else second=min(second,distance);
    }
    float line=exp(-(second-first)*mix(8.,50.,clamp(ubuf.sharpness,0.,1.)));
    float energy=line*clamp(ubuf.intensity,0.,2.);
    vec3 color=fxStraight(original)*(1.+energy*.5)+clamp(ubuf.color,0.,1.)*energy*.65;
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
