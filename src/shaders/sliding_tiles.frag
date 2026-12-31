#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float travel;
    float gap;
    float stagger;
    float angle;
    float phase;
    float speed;
    float time_offset;
    float seed;
} ubuf;
#include "craft_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float size=clamp(ubuf.size,8.,128.),angle=radians(clamp(ubuf.angle,-3600.,3600.)),seed=clamp(ubuf.seed,0.,65535.);
    vec2 res=fxResolution(),p=fxRotate((v_uv-.5)*res,-angle)/size,cell=floor(p);
    float t=fxClock()*2.*fxPi,travel=min(clamp(ubuf.travel,0.,48.)/size,.45);
    float gap=clamp(ubuf.gap,0.,.35)*.5,aa=.5/size;
    vec4 moved=vec4(0);float foremost=-1.;
    // Search neighboring pieces so their silhouettes move with their contents.
    // A seeded depth order makes overlaps deterministic in either seek order.
    for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x) {
        vec2 id=cell+vec2(x,y);
        float delay=backgroundHash(id,seed)*clamp(ubuf.stagger,0.,1.)*2.*fxPi;
        vec2 offset=vec2(sin(t+delay),cos(t*.83+delay))*travel;
        vec2 local=p-id-.5-offset;
        vec2 mask=1.-smoothstep(vec2(.5-gap-aa),vec2(.5-gap),abs(local));
        float coverage=mask.x*mask.y,order=backgroundHash(id,seed+1.);
        if(coverage<=0. || order<=foremost)continue;
        vec4 sampled=fxRead(fxRotate((id+.5+local)*size,angle)/res+.5)*coverage;
        if(sampled.a>.000001) {moved=sampled;foremost=order;}
    }
    fragColor=fxFinish(original,moved);
}
