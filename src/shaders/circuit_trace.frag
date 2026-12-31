#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float width;
    float nodes;
    float glow;
    float base;
    vec3 color;
    float phase;
    float speed;
    float time_offset;
    float seed;
} ubuf;
#include "craft_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float size=clamp(ubuf.size,8.,96.),seed=clamp(ubuf.seed,0.,65535.),width=clamp(ubuf.width,.4,4.);
    vec2 p=v_uv*fxResolution()/size,cell=floor(p),local=fract(p)-.5;
    float node=1.-step(clamp(ubuf.nodes,0.,1.),backgroundHash(cell,seed));
    float radius=length(local),distance=min(abs(local.x),abs(local.y))*size;
    float trace=(1.-smoothstep(width*.5,width*.5+.7,distance))*mix(1.,smoothstep(.13,.19,radius),node);
    float ring=(1.-smoothstep(width*.5,width*.5+.7,abs(radius-.18)*size))*node;
    float mask=max(trace,ring);
    float pulse=pow(.5+.5*sin((p.x+p.y)*1.7-fxClock()*2.*fxPi+backgroundHash(cell,seed+2.)*3.),10.);
    float base=clamp(ubuf.base,0.,1.),glow=clamp(ubuf.glow,0.,2.);
    vec3 color=fxStraight(original)*(1.-mask*base*.5)+clamp(ubuf.color,0.,1.)*mask*(base+glow*pulse);
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
