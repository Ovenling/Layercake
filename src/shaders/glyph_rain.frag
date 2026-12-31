#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float trail;
    float density;
    float brightness;
    float background;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "studio_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,8.,48.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 cellSize=vec2(size*.75,size),p=v_uv*res/cellSize,cell=floor(p),local=fract(p);
    vec4 sampled=fxRead((cell+.5)*cellSize/res);
    float columnEnabled=ubuf.density<=0.?0.:step(backgroundHash(vec2(cell.x,0),seed),clamp(ubuf.density,0.,1.));
    float head=fract(fxClock()+backgroundHash(vec2(cell.x,0),seed+1.));
    float behind=fract(head-v_uv.y),trail=clamp(ubuf.trail,.08,.9);
    float intensity=(1.-smoothstep(0.,trail,behind))*columnEnabled;
    int glyph=int(mod(floor(fxLuma(sampled)*7.)+floor(cell.y-fxClock()*10.)+floor(backgroundHash(cell,seed+2.)*8.),8.));
    float ink=studioGlyph((local-.1)/.8,glyph);
    float coverage=clamp(ubuf.background,0.,.5)+ink*intensity*(1.-clamp(ubuf.background,0.,.5));
    fragColor=fxFinish(original,fxPaint(fxStraight(sampled)*clamp(ubuf.brightness,.2,3.),sampled.a*coverage));
}
