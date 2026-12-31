#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float stitch_size; float thread_width; float relief; float variation;
    float angle; float light_angle; float phase; float speed; float time_offset; float seed;
} ubuf;
#include "source_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float size=clamp(ubuf.stitch_size,4.,48.),angle=radians(clamp(ubuf.angle,-3600.,3600.));
    vec2 p=fxRotate(v_uv*fxResolution(),-angle)/size;
    float stagger=mod(floor(p.y),2.)*.5;p.x+=stagger;
    vec2 cell=floor(p),local=fract(p)-.5;
    float along=dot(local,vec2(.70710678)),across=dot(local,vec2(-.70710678,.70710678));
    float radius=clamp(ubuf.thread_width,.05,.38);
    float distance=length(vec2(max(abs(along)-.32,0.),across));
    float aa=.6/size,mask=1.-smoothstep(max(0.,radius-aa),radius+aa,distance);
    float seed=clamp(ubuf.seed,0.,65535.),random=backgroundHash(cell,seed);
    float twist=sin(along*50.+random*2.*fxPi)*.12;
    float side=clamp(across/radius,-1.,1.);
    float relief=clamp(ubuf.relief,0.,1.);
    vec3 normal=normalize(vec3(side*relief,twist*relief,sqrt(max(1.-side*side,.02))));
    float lightAngle=radians(clamp(ubuf.light_angle,-3600.,3600.))-angle+fxClock()*2.*fxPi;
    vec3 light=normalize(vec3(cos(lightAngle),sin(lightAngle),1.));
    vec4 sampled=fxRead(fxRotate((cell+vec2(.5-stagger,.5))*size,angle)/fxResolution());
    vec3 sourceColor=fxStraight(original),threadColor=sampled.a>.000001?fxStraight(sampled):sourceColor;
    threadColor*=1.+(random-.5)*clamp(ubuf.variation,0.,1.);
    float spec=pow(max(dot(normal,normalize(light+vec3(0,0,1))),0.),18.);
    threadColor=threadColor*(.45+.65*max(dot(normal,light),0.))+vec3(spec*.3*relief);
    vec3 color=mix(sourceColor*(1.-relief*.4),threadColor,mask);
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
