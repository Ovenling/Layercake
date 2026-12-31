#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float jitter;
    float tracking;
    float chroma;
    float scanlines;
    float grain;
    float line_height;
    float phase;
    float speed;
    float time_offset;
    float seed;
} ubuf;
#include "craft_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float seed=clamp(ubuf.seed,0.,65535.),t=fxClock();
    float row=floor(v_uv.y*res.y/clamp(ubuf.line_height,1.,24.));
    float jitter=(backgroundNoise(vec2(row,t*12.),seed)-.5)*clamp(ubuf.jitter,0.,24.);
    float distance=abs(fract(v_uv.y-t*.3)-.5);
    float tracking=(1.-smoothstep(.025,.09,distance))*clamp(ubuf.tracking,0.,80.);
    float shift=jitter+tracking*sin(row*.7+t*8.);
    vec2 uv=v_uv+vec2(shift/res.x,0);
    vec4 middle=fxRead(uv);
    vec2 split=vec2(clamp(ubuf.chroma,0.,12.)/res.x,0);
    vec3 color=fxStraight(middle);
    color.r=craftColor(uv+split,color).r;color.b=craftColor(uv-split,color).b;
    float scan=.5+.5*sin(v_uv.y*res.y*fxPi+t*9.);
    float grain=backgroundHash(floor(v_uv*res)+vec2(floor(t*24.),0),seed+2.)-.5;
    color=color*(1.-scan*clamp(ubuf.scanlines,0.,.6))+grain*clamp(ubuf.grain,0.,.4);
    fragColor=fxFinish(original,fxPaint(color,middle.a));
}
