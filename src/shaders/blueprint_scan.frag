#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float scale;
    float width;
    float grid;
    float ink;
    vec3 color;
    float base;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "studio_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 pixel=v_uv*fxResolution();float scale=clamp(ubuf.scale,6.,128.);
    vec2 local=abs(fract((pixel+fxClock()*vec2(8,4))/scale)-.5)*scale;
    float grid=1.-smoothstep(.5,1.5,min(local.x,local.y));
    float edge=smoothstep(.04,.3,length(kineticGradient(v_uv,clamp(ubuf.width,.4,5.))));
    float pulse=.65+.35*sin((v_uv.x+v_uv.y-fxClock())*2.*fxPi);
    vec3 color=clamp(ubuf.color,0.,1.)*(.08+grid*clamp(ubuf.grid,0.,1.)*.45+edge*clamp(ubuf.ink,0.,1.)*pulse);
    color=mix(color,fxStraight(original),clamp(ubuf.base,0.,1.));
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
