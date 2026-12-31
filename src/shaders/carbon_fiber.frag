#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float angle;
    float depth;
    float shine;
    vec3 tint;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "atelier_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 p=fxRotate(v_uv*fxResolution(),-radians(clamp(ubuf.angle,-3600.,3600.)))/clamp(ubuf.size,4.,48.);
    vec2 cell=floor(p),q=fract(p);float vertical=mod(cell.x+cell.y,2.);
    float along=mix(q.x,q.y,vertical),across=mix(q.y,q.x,vertical);
    float arch=sin(across*fxPi),threads=.5+.5*cos(across*fxPi*14.);
    vec2 gradient=mix(vec2(0,cos(across*fxPi)),vec2(cos(across*fxPi),0),vertical)*clamp(ubuf.depth,0.,1.);
    vec3 normal=normalize(vec3(gradient*2.,1.));float light=max(dot(normal,atelierLight(fxClock())),0.);
    vec3 color=fxStraight(original)*(.45+.3*arch)+clamp(ubuf.tint,0.,1.)*.35;
    color*=.75+.25*threads;
    color+=pow(light,20.)*clamp(ubuf.shine,0.,2.)*(.2+.2*sin(along*fxPi));
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
