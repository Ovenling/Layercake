#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float gap;
    float morph;
    float spin;
    float brightness;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "studio_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,8.,64.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*res/size,cell=floor(p),local=fract(p)-.5;
    float phase=fxClock()+backgroundHash(cell,seed),morph=clamp(ubuf.morph,0.,1.);
    local=fxRotate(local,-phase*2.*fxPi*clamp(ubuf.spin,-2.,2.));
    float radius=.5*(1.-clamp(ubuf.gap,0.,.6));
    float circle=length(local)-radius,square=max(abs(local.x),abs(local.y))-radius*.75;
    float triangle=max(dot(local,vec2(0,-1)),max(dot(local,vec2(.8660254,.5)),dot(local,vec2(-.8660254,.5))))-radius*.5;
    float cycle=fract(phase)*3.,sd;
    if(cycle<1.)sd=mix(circle,square,cycle);else if(cycle<2.)sd=mix(square,triangle,cycle-1.);else sd=mix(triangle,circle,cycle-2.);
    sd=mix(circle,sd,morph);float coverage=1.-smoothstep(-1./size,0.,sd);
    vec4 sampled=fxRead((cell+.5)*size/res);
    fragColor=fxFinish(original,fxPaint(fxStraight(sampled)*clamp(ubuf.brightness,.2,3.),sampled.a*coverage));
}
