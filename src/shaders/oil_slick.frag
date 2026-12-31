#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float thickness; float scale; float turbulence; float strength; float saturation;
    float light_angle; float phase; float speed; float time_offset; float seed;
} ubuf;
#include "source_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 p=v_uv*fxResolution()/clamp(ubuf.scale,8.,384.);
    float t=fxClock(),seed=clamp(ubuf.seed,0.,65535.);
    float warp=backgroundFbm(p+vec2(t*.4,-t*.3),seed);
    float angle=radians(clamp(ubuf.light_angle,-3600.,3600.));
    float film=clamp(ubuf.thickness,0.,2.)*3.+warp*clamp(ubuf.turbulence,0.,1.)*2.
        +dot(p,vec2(cos(angle),sin(angle)))*.16+fxLuma(original)*.45+t*.7;
    vec3 spectrum=.5+.5*cos(2.*fxPi*(film*vec3(1.,1.3,1.65)+vec3(0,.13,.25)));
    spectrum=mix(vec3(dot(spectrum,vec3(.2126,.7152,.0722))),spectrum,clamp(ubuf.saturation,0.,1.));
    vec3 color=fxStraight(original);
    color=mix(color,color*(.4+spectrum*.9)+spectrum*.18,clamp(ubuf.strength,0.,1.));
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
