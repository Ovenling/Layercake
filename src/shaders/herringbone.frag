#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float angle;
    float grain;
    float bevel;
    float gloss;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "atelier_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,8.,96.);
    float angle=radians(clamp(ubuf.angle,-3600.,3600.)+45.);
    vec2 p=fxRotate(v_uv*res,-angle)/size,cell=floor(p);
    float band=mod(cell.x+cell.y,4.);bool horizontal=band<2.;
    // Pair neighboring unit cells into alternating 2x1 and 1x2 planks.
    if(horizontal && band>=1.)cell.x-=1.;
    if(!horizontal && band>=3.)cell.y-=1.;
    vec2 dimensions=horizontal?vec2(2,1):vec2(1,2);
    vec2 q=p-cell-dimensions*.5,extent=dimensions*.5-.02;
    vec2 grainPoint=horizontal?q:vec2(q.y,q.x);
    float seed=clamp(ubuf.seed,0.,65535.),grain=sin(grainPoint.y*size*1.6+backgroundHash(cell,seed)*12.+sin(grainPoint.x*8.));
    float bevel=clamp(ubuf.bevel,.02,.3);
    vec2 rim=smoothstep(extent-bevel,extent,abs(q));
    vec3 normal=normalize(vec3(sign(q)*rim*2.,1.)),light=atelierLight(fxClock());
    float facing=max(dot(normal,light),0.);
    vec2 center=(cell+dimensions*.5)*size;
    vec4 sampled=atelierCell(fxRotate(center,angle)/res,vec2(size*.6)/res);
    vec3 color=fxStraight(sampled)*(.65+.35*facing)*(1.+grain*clamp(ubuf.grain,0.,.7)*.3);
    color+=pow(facing,18.)*clamp(ubuf.gloss,0.,1.5)*.3;
    float edge=max(abs(q.x)-extent.x,abs(q.y)-extent.y);
    float mask=1.-smoothstep(-1./size,0.,edge);
    fragColor=fxFinish(original,fxPaint(color,sampled.a*mask));
}
