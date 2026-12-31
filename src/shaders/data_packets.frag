#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float packet_length;
    float trail;
    float jitter;
    float brightness;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "themed_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,10.,64.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 cellSize=vec2(size*2.,size),p=v_uv*res/cellSize;
    float row=floor(p.y),h=backgroundHash(vec2(row,0),seed),direction=h>.5?1.:-1.;
    float shift=fxClock()*(.6+h)*direction;
    p.x-=shift;vec2 cell=floor(p),q=fract(p)-.5;
    float phase=backgroundHash(cell,seed);
    q.y-=sin(fxClock()*2.*fxPi+phase*6.28)*clamp(ubuf.jitter,0.,1.)*.15;
    float packet=clamp(ubuf.packet_length,.15,.8),shape=themedBox(q,vec2(packet*.5,.18),.035);
    float body=1.-smoothstep(-.015,.015,shape);
    float tailX=q.x*direction;
    float tail=(1.-smoothstep(.02,.06,abs(q.y)))*smoothstep(-.48,-packet*.5,tailX)*step(tailX,-packet*.5)*clamp(ubuf.trail,0.,1.);
    vec4 sampled=atelierCell((cell+.5+vec2(shift,0))*cellSize/res,cellSize/res);
    vec3 color=fxStraight(sampled)*clamp(ubuf.brightness,.2,3.);
    fragColor=fxFinish(original,fxPaint(color,sampled.a*max(body,tail*.65)));
}
