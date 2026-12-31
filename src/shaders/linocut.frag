#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float spacing; float angle; float warp; float contrast;
    vec3 ink_color; vec3 paper_color;
    float speed; float seed; float phase; float time_offset;
} ubuf;
#include "kinetic_filter.glsl"

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float spacing=clamp(ubuf.spacing,4.,56.);
    float seed=clamp(ubuf.seed,0.,65535.);
    float angle=radians(clamp(ubuf.angle,-3600.,3600.));
    vec2 p=fxRotate(v_uv*fxResolution(),-angle)/spacing;
    float t=fxClock()*2.*fxPi;
    float curl=backgroundNoise(p*vec2(.23,.39),seed)-.5;
    float nick=backgroundNoise(p*vec2(.8,2.),seed+1.)-.5;
    float warp=clamp(ubuf.warp,0.,1.5);
    float line=p.y+warp*(1.6*curl+.48*sin(p.x*.4+t)+nick*.24);
    float aa=clamp(fwidth(line)*.6,.005,.25);

    // Widen each cut toward the highlights, leaving ink along source edges.
    float edge=length(kineticGradient(v_uv,1.));
    float tone=(fxLuma(original)-.5)*clamp(ubuf.contrast,.2,3.)+.5;
    float width=clamp(tone+.2*nick-.54*edge,0.,1.)*.5;
    float cut=1.-smoothstep(width-aa,width+aa,abs(fract(line)-.5));
    float grain=backgroundHash(v_uv*fxResolution(),seed+2.)-.5;
    vec3 paper=clamp(ubuf.paper_color,0.,1.);
    vec3 ink=clamp(ubuf.ink_color,0.,1.);
    vec3 color=mix(ink,paper,cut)+grain*.055;
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
