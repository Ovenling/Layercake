#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float scale;
    float distortion;
    float complexity;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "kinetic_filter.glsl"
float kineticPotential(vec2 p,float seed,float detail) {return mix(backgroundNoise(p,seed),backgroundFbm(p,seed),detail);}
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float scale=clamp(ubuf.scale,12.,256.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*res/scale+vec2(fxClock()*.7,-fxClock()*.45);
    float detail=clamp(ubuf.complexity,0.,1.);
    vec2 curl=vec2(kineticPotential(p+vec2(0,.02),seed,detail)-kineticPotential(p-vec2(0,.02),seed,detail),
        kineticPotential(p-vec2(.02,0),seed,detail)-kineticPotential(p+vec2(.02,0),seed,detail))/.04;
    curl=clamp(curl,vec2(-2),vec2(2));
    fragColor=fxFinish(original,fxRead(v_uv+curl*clamp(ubuf.distortion,0.,64.)/res));
}
