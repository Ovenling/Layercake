#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float distortion; float scale; float turbulence; float falloff; float angle;
    float phase; float speed; float time_offset; float seed;
} ubuf;
#include "source_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),direction=vec2(cos(radians(ubuf.angle)),sin(radians(ubuf.angle)));
    vec2 p=v_uv*res/clamp(ubuf.scale,4.,512.)-direction*fxClock()*2.;
    float seed=clamp(ubuf.seed,0.,65535.),turbulence=clamp(ubuf.turbulence,0.,1.);
    vec2 n=vec2(backgroundFbm(p,seed),backgroundFbm(p+29.3,seed+1.))-.5;
    p+=n*turbulence*3.;
    n=mix(n,vec2(backgroundFbm(p,seed+2.),backgroundFbm(p+13.7,seed+3.))-.5,turbulence);
    float radial=1.-smoothstep(.1,.7,length((v_uv-.5)*res/min(res.x,res.y)));
    float envelope=mix(1.,radial,clamp(ubuf.falloff,0.,1.));
    fragColor=fxFinish(original,fxRead(v_uv+n*clamp(ubuf.distortion,0.,80.)*envelope/res));
}
