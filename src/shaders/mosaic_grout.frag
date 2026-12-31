#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float grout;
    float bevel;
    float relief;
    float variation;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "atelier_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,6.,96.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*res/size,cell=floor(p),q=fract(p)-.5;
    float extent=.5*(1.-clamp(ubuf.grout,0.,.3)),edge=max(abs(q.x),abs(q.y));
    float bevel=clamp(ubuf.bevel,.02,.4),rim=smoothstep(max(0.,extent-bevel),extent,edge);
    vec3 normal=normalize(vec3(q*rim*clamp(ubuf.relief,0.,1.)*6.,1.));
    float light=.35+.65*max(dot(normal,atelierLight(fxClock())),0.);
    vec4 sampled=atelierCell((cell+.5)*size/res,vec2(size)/res);
    float variation=1.+(backgroundHash(cell,seed)-.5)*clamp(ubuf.variation,0.,.5);
    float mask=1.-smoothstep(extent-1./size,extent,edge);
    fragColor=fxFinish(original,fxPaint(fxStraight(sampled)*light*variation,sampled.a*mask));
}
