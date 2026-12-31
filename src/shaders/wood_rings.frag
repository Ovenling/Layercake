#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float scale;
    float warp;
    float grain;
    float warmth;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "workshop_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 pixel=v_uv*fxResolution(),p=pixel/clamp(ubuf.scale,12.,160.);
    float seed=clamp(ubuf.seed,0.,65535.),warp=clamp(ubuf.warp,0.,1.5);
    float noise=backgroundFbm(p*.7,seed);
    vec2 center=vec2(-1.,1.8)+.12*vec2(cos(fxClock()*2.*fxPi),sin(fxClock()*2.*fxPi));
    float ring=length((p-center)*vec2(.55,1.))+noise*warp*2.;
    float rings=sin(ring*2.*fxPi),fiber=backgroundNoise(vec2(p.x*2.,pixel.y*.7),seed+1.);
    float shade=.82+.16*rings+(fiber-.5)*clamp(ubuf.grain,0.,.8)*.4;
    vec3 warm=mix(vec3(.46,.23,.08),vec3(1.,.78,.43),clamp(fxLuma(original),0.,1.));
    vec3 color=mix(fxStraight(original),warm,clamp(ubuf.warmth,0.,1.))*shade;
    float glint=pow(.5+.5*cos(ring*2.*fxPi-fxClock()*2.*fxPi),10.);
    color+=glint*.12;
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
