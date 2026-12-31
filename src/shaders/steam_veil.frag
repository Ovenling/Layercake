#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float scale;
    float density;
    float drift;
    float refraction;
    float brightness;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "themed_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float density=clamp(ubuf.density,0.,1.);
    if(density<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float scale=clamp(ubuf.scale,12.,192.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*res/scale+vec2(sin(fxClock()*2.)*clamp(ubuf.drift,0.,1.),fxClock()*1.6);
    vec2 noisePoint=p*vec2(1.8,.65);
    float noise=backgroundFbm(noisePoint,seed);
    float wisps=smoothstep(.65-density*.4,.85-density*.25,noise);
    vec2 flow=vec2(backgroundFbm(noisePoint+vec2(.07,0),seed)-noise,backgroundFbm(noisePoint+vec2(0,.07),seed)-noise)*vec2(1.8,.65);
    vec4 sampled=fxRead(v_uv+flow*clamp(ubuf.refraction,0.,24.)*wisps*8./res);
    vec3 color=mix(fxStraight(sampled),vec3(.94,.97,1.),wisps*clamp(ubuf.brightness,0.,1.));
    fragColor=fxFinish(original,fxPaint(color,sampled.a));
}
