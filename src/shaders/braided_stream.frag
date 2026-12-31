#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float scale;
    float width;
    float meander;
    float refraction;
    float foam;
    float angle;
    vec3 tint;
    float seed;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "worlds_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();
    float angle=radians(clamp(ubuf.angle,-180.,180.));
    float scale=clamp(ubuf.scale,20.,180.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=fxRotate((v_uv-.5)*res,-angle)/scale;
    float clock=fxClock()*2.*fxPi,meander=clamp(ubuf.meander,0.,1.5);
    float bend=sin(p.y*1.18+clock*.23)*meander*.62;
    bend+=(backgroundNoise(vec2(p.y*.55,3.),seed)-.5)*meander*.7;
    float first=abs(fract(p.x-bend)-.5);
    float second=abs(fract(p.x+bend*.74+.22*sin(p.y*.47-clock*.12))-.5);
    float distanceToWater=min(first,second),width=clamp(ubuf.width,.08,.48)*.65;
    float channel=1.-smoothstep(width,width+1.2/scale,distanceToWater);
    float bank=worldsStroke(abs(distanceToWater-width)*scale,.65,1.4);
    float current=sin(p.y*4.6-clock*1.4+backgroundFbm(p*.8,seed+1.)*4.);
    vec2 offset=vec2(current,cos(p.y*3.1-clock)*.28);
    offset*=clamp(ubuf.refraction,0.,20.)*channel;
    vec4 sampled=fxRefract(fxRotate(offset,angle),.12);
    vec3 color=fxStraight(sampled),tint=clamp(ubuf.tint,0.,1.);
    color*=.86+channel*(.08+.08*current);
    color=mix(color,tint*(.35+.8*fxLuma(sampled)),channel*.18);
    float foam=bank*clamp(ubuf.foam,0.,1.)*(.5+.5*sin(p.y*11.-clock*2.));
    color+=mix(tint,vec3(1),.7)*foam*.65;
    fragColor=fxFinish(original,fxPaint(color,sampled.a));
}
