#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float turns;
    float radius;
    float falloff;
    float center_x;
    float center_y;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "atelier_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),center=clamp(vec2(ubuf.center_x,ubuf.center_y),vec2(0),vec2(1));
    vec2 p=(v_uv-center)*res;float radius=clamp(ubuf.radius,.1,1.8)*min(res.x,res.y);
    float falloff=pow(clamp(1.-length(p)/radius,0.,1.),clamp(ubuf.falloff,.5,5.));
    float twist=clamp(ubuf.turns,-2.,2.)*2.*fxPi*sin(fxClock()*2.*fxPi)*falloff;
    fragColor=fxFinish(original,fxRead(center+fxRotate(p,twist)/res));
}
