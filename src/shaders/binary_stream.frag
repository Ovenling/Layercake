#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float flow;
    float density;
    float contrast;
    float brightness;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "themed_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,8.,48.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 cellSize=vec2(size*.75,size),p=v_uv*res/cellSize;
    float column=backgroundHash(vec2(floor(p.x),0),seed),shift=fxClock()*clamp(ubuf.flow,0.,2.)*(1.+column);
    p.y-=shift;vec2 cell=floor(p),q=fract(p);
    vec4 sampled=atelierCell((cell+.5+vec2(0,shift))*cellSize/res,cellSize/res);
    float h=backgroundHash(cell,seed),tone=pow(clamp(fxLuma(sampled),0.,1.),clamp(ubuf.contrast,.2,3.));
    int glyph=tone>.35+h*.3?1:0;
    float ink=themedGlyph(glyph,q)*float(h<clamp(ubuf.density,0.,1.));
    vec3 color=fxStraight(sampled)*clamp(ubuf.brightness,.2,3.)*(.65+.35*sin(fxClock()*2.*fxPi+column*6.28));
    fragColor=fxFinish(original,fxPaint(color,sampled.a*ink));
}
