#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float radius;
    float rotation;
    float tilt;
    float shading;
    float gloss;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "studio_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float radius=clamp(ubuf.radius,.1,.7);
    vec2 p=fxRotate((v_uv-.5)*res,-radians(clamp(ubuf.tilt,-80.,80.)));
    float x=p.x/(radius*res.x),z=sqrt(max(1.-x*x,0.));
    float rotation=clamp(ubuf.rotation,-3600.,3600.)/360.+fxClock();
    vec2 uv=vec2(fract(asin(clamp(x,-1.,1.))/fxPi+.5+rotation),p.y/res.y+.5);
    vec4 sampled=fxRead(uv);float light=max(dot(vec3(x,0,z),normalize(vec3(-.4,0,1.))),0.);
    vec3 color=fxStraight(sampled)*mix(1.,.3+.7*light,clamp(ubuf.shading,0.,1.));
    color+=pow(light,24.)*clamp(ubuf.gloss,0.,1.);
    float coverage=1.-smoothstep(1.-1./(radius*res.x),1.,abs(x));
    fragColor=fxFinish(original,fxPaint(color,sampled.a*coverage));
}
