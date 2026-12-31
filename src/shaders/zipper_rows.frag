#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float opening;
    float tooth;
    float stagger;
    float shading;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "workshop_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,12.,96.);
    vec2 p=v_uv*res/size;float row=floor(p.y),q=fract(p.y);
    float tooth=clamp(ubuf.tooth,.04,.35),zig=1.-4.*abs(fract(p.x)-.5);
    float edge=q-.5-tooth*zig;
    float gap=clamp(ubuf.opening,0.,1.)*.24*(.5+.5*sin(fxClock()*2.*fxPi+row*clamp(ubuf.stagger,0.,2.)*2.*fxPi));
    float side=edge>=0.?1.:-1.;
    vec4 sampled=fxRead(v_uv-vec2(0,side*gap*size)/res);
    float mask=smoothstep(gap,gap+1./size,abs(edge));
    float ridge=exp(-abs(abs(edge)-gap)*size/3.);
    float shade=1.-clamp(ubuf.shading,0.,1.)*ridge*(side>0.?.55:.2);
    fragColor=fxFinish(original,fxPaint(fxStraight(sampled)*shade,sampled.a*mask));
}
