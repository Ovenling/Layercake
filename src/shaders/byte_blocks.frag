#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float gap;
    float packing;
    float pulse;
    float brightness;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "themed_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,10.,64.);
    vec2 cellSize=vec2(size*.75,size),p=v_uv*res/cellSize,cell=floor(p),q=fract(p);
    vec4 sampled=atelierCell((cell+.5)*cellSize/res,cellSize/res);
    uint value=uint(clamp(floor(fxLuma(sampled)*255.+.5),0.,255.));
    vec2 local=(q-.5)/clamp(ubuf.packing,.4,1.)+.5;
    ivec2 bitPos=ivec2(floor(local*vec2(2,4)));float mask=0.;
    if(all(greaterThanEqual(bitPos,ivec2(0))) && all(lessThan(bitPos,ivec2(2,4)))) {
        uint bit=uint(bitPos.y*2+bitPos.x);
        vec2 f=fract(local*vec2(2,4));float gap=clamp(ubuf.gap,.02,.4);
        mask=float((value>>bit)&1u)*step(gap,f.x)*step(f.x,1.-gap)*step(gap,f.y)*step(f.y,1.-gap);
    }
    float pulse=1.-clamp(ubuf.pulse,0.,1.)*(.5+.5*sin(fxClock()*2.*fxPi+cell.y*.4))*.65;
    vec3 color=fxStraight(sampled)*clamp(ubuf.brightness,.2,3.)*pulse;
    fragColor=fxFinish(original,fxPaint(color,sampled.a*mask));
}
