#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float shift;
    float density;
    float chroma;
    float hold;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "studio_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float size=clamp(ubuf.size,4.,128.),seed=clamp(ubuf.seed,0.,65535.);
    float epoch=floor(fxClock()*clamp(ubuf.hold,1.,16.));
    vec2 cell=floor(v_uv*fxResolution()/size),key=cell+vec2(epoch*7.,epoch*13.);
    float selected=ubuf.density<=0.?0.:step(backgroundHash(key,seed),clamp(ubuf.density,0.,1.));
    float shift=(backgroundHash(key,seed+1.)*2.-1.)*clamp(ubuf.shift,0.,96.)*selected;
    vec2 uv=v_uv+vec2(shift,0)/fxResolution();vec4 sampled=fxRead(uv);
    vec2 split=vec2(clamp(ubuf.chroma,0.,12.)*selected,0)/fxResolution();
    vec3 color=fxStraight(sampled);color.r=craftColor(uv+split,color).r;color.b=craftColor(uv-split,color).b;
    fragColor=fxFinish(original,fxPaint(color,sampled.a));
}
