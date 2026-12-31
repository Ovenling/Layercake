#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float weight;
    float activity;
    float brightness;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "worlds_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float clock=fxClock();
    float size=clamp(ubuf.size,16.,80.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*res/size,cell=floor(p),q=fract(p)-.5;
    vec4 sampled=atelierCell((cell+.5)*size/res,vec2(size*.85)/res);
    float h=backgroundHash(cell,seed),kind=floor(h*3.),d=1.;
    if(kind<.5) {
        d=min(atelierSegment(q,vec2(-.22,-.23),vec2(-.22,.23)),
            min(atelierSegment(q,vec2(-.22,-.23),vec2(0,-.23)),atelierSegment(q,vec2(-.22,.23),vec2(0,.23))));
        if(q.x>=0.)d=min(d,abs(length(q)-.23));
    } else if(kind<1.5) {
        d=min(workshopCurve(q,vec2(-.25,-.24),vec2(.15,-.24),vec2(.3,0)),
              workshopCurve(q,vec2(-.25,.24),vec2(.15,.24),vec2(.3,0)));
        d=min(d,workshopCurve(q,vec2(-.25,-.24),vec2(-.08,0),vec2(-.25,.24)));
    } else {
        d=min(atelierSegment(q,vec2(-.2,-.24),vec2(.22,0)),atelierSegment(q,vec2(.22,0),vec2(-.2,.24)));
        d=min(d,atelierSegment(q,vec2(-.2,-.24),vec2(-.2,.24)));
        d=min(d,abs(length(q-vec2(.265,0))-.045));
    }
    float outputStart=kind<.5?.23:kind<1.5?.3:.31;
    d=min(d,atelierSegment(q,vec2(outputStart,0),vec2(.46,0)));
    if(kind<1.5) {
        float inputEnd=kind<.5?-.22:-.18625;
        d=min(d,atelierSegment(q,vec2(-.46,-.12),vec2(inputEnd,-.12)));
        d=min(d,atelierSegment(q,vec2(-.46,.12),vec2(inputEnd,.12)));
    } else d=min(d,atelierSegment(q,vec2(-.46,0),vec2(-.2,0)));
    float signalLevel=.5+.5*sin(clock*6.283+h*6.283+fxLuma(sampled)*3.);
    float line=worldsStroke(d*size,clamp(ubuf.weight,.4,4.)*.5,.65);
    vec3 color=fxStraight(sampled)*clamp(ubuf.brightness,.2,3.)*(1.-clamp(ubuf.activity,0.,1.)*.6*(1.-signalLevel));
    color+=vec3(.1,.35,.2)*signalLevel*clamp(ubuf.activity,0.,1.);
    fragColor=fxFinish(original,fxPaint(color,sampled.a*line));
}
