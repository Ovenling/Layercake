#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float sectors;
    float twist;
    float gap;
    float center_x;
    float center_y;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "kinetic_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),center=clamp(vec2(ubuf.center_x,ubuf.center_y),vec2(0),vec2(1));
    vec2 p=(v_uv-center)*res;float count=clamp(floor(ubuf.sectors+.5),3.,48.);
    float sectorAngle=2.*fxPi/count,theta=atan(p.y,p.x);
    float sector=floor((theta+fxPi)/sectorAngle),local=fract((theta+fxPi)/sectorAngle);
    float twist=clamp(ubuf.twist,0.,1.)*sectorAngle*sin(fxClock()*2.*fxPi+sector*.55);
    vec4 sampled=fxRead(center+fxRotate(p,-twist)/res);
    float gap=clamp(ubuf.gap,0.,.3),edge=min(local,1.-local);
    float aa=min(.1,1./max(length(p)*sectorAngle,1.));
    float coverage=smoothstep(gap,gap+aa,edge);
    fragColor=fxFinish(original,sampled*coverage);
}
