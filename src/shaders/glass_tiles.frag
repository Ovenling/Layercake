#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float size; float bevel; float refraction; float dispersion; float gloss;
    float angle; float phase; float speed; float time_offset; float seed;
} ubuf;
#include "source_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float size=clamp(ubuf.size,4.,128.),angle=radians(clamp(ubuf.angle,-3600.,3600.));
    vec2 p=fxRotate((v_uv-.5)*fxResolution(),-angle)/size,cell=floor(p),local=fract(p)-.5;
    float seed=clamp(ubuf.seed,0.,65535.),t=fxClock()*2.*fxPi;
    float phase=backgroundHash(cell,seed)*2.*fxPi;
    vec2 tilt=.4*vec2(sin(t+phase),cos(t*.83+phase));
    float bevel=clamp(ubuf.bevel,.02,.45);
    vec2 edge=smoothstep(vec2(.5-bevel),vec2(.5),abs(local));
    vec2 slope=sign(local)*edge+tilt;
    vec2 offset=fxRotate(slope,angle)*clamp(ubuf.refraction,0.,48.);
    vec4 refracted=fxRefract(offset,clamp(ubuf.dispersion,0.,1.));
    vec3 normal=normalize(vec3(-slope,1.));
    vec3 light=normalize(vec3(-.55,-.6,1.));
    float shine=pow(max(dot(normal,normalize(light+vec3(0,0,1))),0.),36.);
    vec3 color=fxStraight(refracted)*(.72+.35*dot(normal,light)-.18*max(edge.x,edge.y));
    color+=vec3(.8,.9,1)*shine*clamp(ubuf.gloss,0.,1.)*.55;
    fragColor=fxFinish(original,fxPaint(color,refracted.a));
}
