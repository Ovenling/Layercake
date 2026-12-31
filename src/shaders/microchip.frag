#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float pins;
    float etch;
    float shine;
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
    float size=clamp(ubuf.size,20.,96.),seed=clamp(ubuf.seed,0.,65535.),pins=floor(clamp(ubuf.pins,3.,12.)+.5);
    vec2 p=v_uv*res/size,cell=floor(p),q=fract(p)-.5;
    vec4 sampled=atelierCell((cell+.5)*size/res,vec2(size*.8)/res);
    float h=backgroundHash(cell,seed),edge=max(abs(q.x),abs(q.y));
    float body=worldsStroke(edge,.33,.8/size);
    float tangent=abs(q.x)>abs(q.y)?q.y:q.x;
    float pinDistance=abs(fract((tangent+.33)/.66*pins)-.5)*.66/pins;
    float pin=worldsStroke(pinDistance,.018,.6/size);
    pin*=step(.3,edge)*step(edge,.46)*step(abs(tangent),.33);
    vec2 die=abs(q+vec2(.05*sin(h*6.283),0));
    float nested=worldsStroke(abs(fract(max(die.x,die.y)*24.+h)-.5)/24.,.008,.5/size);
    float rows=worldsStroke(abs(fract(q.y*18.)-.5)/18.,.006,.5/size)*step(q.x,0.);
    float scan=pow(.5+.5*cos((q.x+q.y)*7.-clock*6.283+h*6.283),5.);
    vec3 color=fxStraight(sampled)*(.3+.5*scan*clamp(ubuf.shine,0.,1.));
    color+=(nested+rows)*clamp(ubuf.etch,0.,1.)*(.12+.3*scan)*vec3(.5,.8,1.);
    color=mix(color,vec3(.65,.67,.62),pin);
    fragColor=fxFinish(original,fxPaint(color,sampled.a*max(body,pin)));
}
