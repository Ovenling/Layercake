#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float width;
    float trail;
    float rings;
    float detail;
    float base;
    vec3 color;
    float center_x;
    float center_y;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "studio_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),center=clamp(vec2(ubuf.center_x,ubuf.center_y),vec2(0),vec2(1));
    vec2 p=(v_uv-center)*res;float angle=dot(p,p)>.000001?atan(p.y,p.x)/(2.*fxPi):0.;
    float behind=fract(fxClock()-angle),width=clamp(ubuf.width,.01,.4),trail=clamp(ubuf.trail,.05,1.);
    float beam=exp(-behind/width)*(1.-smoothstep(trail*.7,trail,behind));
    float rings=.5+.5*cos(length(p)/24.*2.*fxPi-fxClock()*2.*fxPi);
    float edges=clamp(length(kineticGradient(v_uv,1.))*clamp(ubuf.detail,0.,5.),0.,1.);
    vec3 color=fxStraight(original)*clamp(ubuf.base,0.,1.);
    color+=clamp(ubuf.color,0.,1.)*(fxLuma(original)+edges)*beam*(1.+rings*clamp(ubuf.rings,0.,1.));
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
