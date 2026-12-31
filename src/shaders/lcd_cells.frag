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
    float grid;
    float response;
    float brightness;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "workshop_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,6.,40.);
    vec2 p=v_uv*res/vec2(size,size*1.25),cell=floor(p),q=fract(p);
    vec4 sampled=atelierCell((cell+.5)*vec2(size,size*1.25)/res,vec2(size,size*1.25)/res);
    int channel=int(min(2.,floor(q.x*3.)));float sub=fract(q.x*3.),gap=clamp(ubuf.gap,.02,.4);
    float mask=smoothstep(gap,gap+.1,sub)*(1.-smoothstep(1.-gap-.1,1.-gap,sub));
    mask*=smoothstep(gap,gap+.1,q.y)*(1.-smoothstep(1.-gap-.1,1.-gap,q.y));
    float scan=.65+.35*sin(fxClock()*2.*fxPi+cell.y*.5);
    vec3 color=vec3(0);color[channel]=fxStraight(sampled)[channel];
    float gain=clamp(ubuf.brightness,.2,3.)*(1.-clamp(ubuf.response,0.,1.)*scan*.45);
    vec3 ground=fxStraight(sampled)*clamp(ubuf.grid,0.,1.)*.18;
    fragColor=fxFinish(original,fxPaint(mix(ground,color*gain*2.,mask),sampled.a));
}
