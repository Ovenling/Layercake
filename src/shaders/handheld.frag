#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float contrast;
    float dither;
    float response;
    vec3 tint;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "themed_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,2.,16.);
    vec2 p=v_uv*res/size,cell=floor(p);
    vec4 sampled=atelierCell((cell+.5)*size/res,vec2(size)/res);
    float tone=clamp((fxLuma(sampled)-.5)*clamp(ubuf.contrast,.2,3.)+.5,0.,1.);
    tone+=(themedBayer(cell)-.5)*clamp(ubuf.dither,0.,1.)/3.;
    tone+=sin(fxClock()*2.*fxPi+cell.y*.2)*clamp(ubuf.response,0.,1.)*.12;
    float level=clamp(floor(tone*3.+.5),0.,3.)/3.;
    vec3 color=clamp(ubuf.tint,0.,1.)*(.1+.9*level);
    fragColor=fxFinish(original,fxPaint(color,sampled.a));
}
