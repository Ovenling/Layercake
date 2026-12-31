#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float radius;
    float links;
    float drift;
    float brightness;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "workshop_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,12.,80.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*res/size,base=floor(p);float clock=fxClock(),drift=clamp(ubuf.drift,0.,.6);
    float radius=clamp(ubuf.radius,.5,6.),brightness=clamp(ubuf.brightness,.2,3.);
    vec4 result=vec4(0);
    for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x) {
        vec2 id=base+vec2(x,y),a=workshopStar(id,seed,clock,drift);
        vec4 sampled=fxRead((id+.5)*size/res);
        float dotMask=1.-smoothstep(radius,radius+.8,length(p-a)*size);
        result=kineticOver(fxPaint(fxStraight(sampled)*brightness,sampled.a*dotMask),result);
        for(int edge=0;edge<2;++edge) {
            vec2 other=id+(edge==0?vec2(1,0):vec2(0,1));
            if(backgroundHash(id+float(edge)*61.,seed+3.)<clamp(ubuf.links,0.,1.)) {
                vec2 end=workshopStar(other,seed,clock,drift);
                vec4 neighbor=fxRead((other+.5)*size/res);
                float line=1.-smoothstep(.35,1.1,atelierSegment(p,a,end)*size);
                float alpha=min(sampled.a,neighbor.a)*line*.65;
                vec3 color=(fxStraight(sampled)+fxStraight(neighbor))*.5*brightness;
                result=kineticOver(fxPaint(color,alpha),result);
            }
        }
    }
    fragColor=fxFinish(original,result);
}
