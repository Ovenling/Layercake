#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float pitch;
    float radius;
    float orbit;
    float gloss;
    float scatter;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "kinetic_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float pitch=clamp(ubuf.pitch,6.,64.),radius=clamp(ubuf.radius,.08,.45);
    float orbit=clamp(ubuf.orbit,0.,.45),seed=clamp(ubuf.seed,0.,65535.),scatter=clamp(ubuf.scatter,0.,1.);
    vec2 p=v_uv*res/pitch,cell=floor(p);vec4 result=vec4(0);
    for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x) {
        vec2 id=cell+vec2(x,y);
        float phase=(fxClock()+backgroundHash(id,seed)*scatter)*2.*fxPi;
        vec2 center=id+.5+vec2(cos(phase),sin(phase))*orbit;
        vec2 local=(p-center)/radius;float distance=length(local);
        float mask=1.-smoothstep(1.-1./(pitch*radius),1.,distance);
        vec4 sampled=fxRead((id+.5)*pitch/res);
        vec3 normal=vec3(local,sqrt(max(1.-dot(local,local),0.)));
        float light=max(dot(normal,normalize(vec3(-.5,-.6,1.))),0.);
        vec3 color=fxStraight(sampled)*(.6+.4*light)+pow(light,16.)*clamp(ubuf.gloss,0.,1.)*.7;
        result=kineticOver(fxPaint(color,sampled.a*mask),result);
    }
    fragColor=fxFinish(original,result);
}
