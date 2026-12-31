#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float radius;
    float magnify;
    float refraction;
    float gloss;
    float orbit;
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
    vec2 res=fxResolution();float side=min(res.x,res.y),time=fxClock()*2.*fxPi;
    vec2 center=clamp(vec2(ubuf.center_x,ubuf.center_y),vec2(0),vec2(1));
    center+=vec2(cos(time),sin(time))*clamp(ubuf.orbit,0.,.6)*side/res;
    float radius=clamp(ubuf.radius,.05,.8);vec2 p=(v_uv-center)*res/(side*radius);
    float r=length(p),z=sqrt(max(1.-dot(p,p),0.));
    vec2 offset=p*clamp(ubuf.refraction,0.,48.)*(1.-z)/res;
    vec2 uv=center+(v_uv-center)/clamp(ubuf.magnify,.5,4.)+offset;
    vec4 sampled=fxRead(uv);vec3 normal=vec3(p,z);
    vec2 lightDirection=fxRotate(vec2(-.45,-.55),time);
    float gloss=pow(max(dot(normal,normalize(vec3(lightDirection,1.))),0.),24.)*clamp(ubuf.gloss,0.,1.);
    float mask=1.-smoothstep(1.-1./(side*radius),1.,r);
    fragColor=fxFinish(original,mix(original,fxPaint(fxStraight(sampled)+gloss,sampled.a),mask));
}
