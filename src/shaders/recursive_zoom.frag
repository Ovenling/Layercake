#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float ratio;
    float rotation;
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
    float ratio=clamp(ubuf.ratio,.2,.85),time=fract(fxClock());
    vec2 center=clamp(vec2(ubuf.center_x,ubuf.center_y),vec2(.05),vec2(.95));
    vec2 p=fxRotate(v_uv-center,radians(clamp(ubuf.rotation,-3600.,3600.)))*pow(ratio,time);
    float radius=max(max(abs(p.x),abs(p.y)),.000001);
    float level=clamp(floor(log(radius/.5)/log(ratio)),-20.,20.);
    vec2 uv=p/pow(ratio,level)+.5;
    fragColor=fxFinish(original,fxRead(uv));
}
