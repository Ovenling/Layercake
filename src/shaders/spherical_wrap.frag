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
    vec2 res=fxResolution();float radius=clamp(ubuf.radius,.1,.8);
    vec2 p=(v_uv-.5)*res/(min(res.x,res.y)*radius);float r=length(p);
    vec3 normal=vec3(p,sqrt(max(1.-dot(p,p),0.)));
    vec3 mapped=normal;float tilt=radians(clamp(ubuf.tilt,-80.,80.));
    mapped.yz=fxRotate(mapped.yz,tilt);
    mapped.xz=fxRotate(mapped.xz,radians(clamp(ubuf.rotation,-3600.,3600.))+fxClock()*2.*fxPi);
    float longitude=dot(mapped.xz,mapped.xz)>.000001?atan(mapped.x,mapped.z):0.;
    vec2 uv=vec2(fract(longitude/(2.*fxPi)+.5),asin(clamp(mapped.y,-1.,1.))/fxPi+.5);
    vec4 sampled=fxRead(uv);float light=max(dot(normal,normalize(vec3(-.4,-.5,1.))),0.);
    vec3 color=fxStraight(sampled)*mix(1.,.35+.65*light,clamp(ubuf.shading,0.,1.));
    color+=pow(light,24.)*clamp(ubuf.gloss,0.,1.);
    float coverage=1.-smoothstep(1.-1./(radius*min(res.x,res.y)),1.,r);
    fragColor=fxFinish(original,fxPaint(color,sampled.a*coverage));
}
