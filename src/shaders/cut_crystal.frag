#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float refraction;
    float dispersion;
    float gloss;
    float angle;
    float phase;
    float speed;
    float time_offset;
    float seed;
} ubuf;
#include "craft_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float size=clamp(ubuf.size,8.,128.),angle=radians(clamp(ubuf.angle,-3600.,3600.)),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=fxRotate((v_uv-.5)*fxResolution(),-angle)/size,cell=floor(p),local=fract(p);
    float side=step(1.,local.x+local.y),random=backgroundHash(cell*2.+vec2(side),seed);
    vec2 center=mix(vec2(1./3.),vec2(2./3.),side),delta=local-center;
    float t=fxClock()*2.*fxPi;
    vec2 tilt=vec2(cos(random*7.),sin(random*7.))*.7+vec2(sin(t+random),cos(t*.8+random))*.25+delta*.4;
    vec4 refracted=fxRefract(fxRotate(tilt,angle)*clamp(ubuf.refraction,0.,48.),clamp(ubuf.dispersion,0.,1.));
    vec3 normal=normalize(vec3(-tilt,1.)),light=normalize(vec3(-.5,-.65,1.));
    float shine=pow(max(dot(normal,normalize(light+vec3(0,0,1))),0.),30.);
    float distance=min(min(min(local.x,local.y),min(1.-local.x,1.-local.y)),abs(local.x+local.y-1.)*.7071)*size;
    float edge=1.-smoothstep(0.,1.2,distance);
    vec3 color=fxStraight(refracted)*(.7+.35*dot(normal,light))+vec3(.8,.92,1)*(shine*.45+edge*.2)*clamp(ubuf.gloss,0.,1.);
    fragColor=fxFinish(original,fxPaint(color,refracted.a));
}
