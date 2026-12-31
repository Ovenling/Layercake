#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float thickness;
    float overlap;
    float shine;
    float tilt;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "atelier_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,8.,72.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*res/size,base=floor(p);vec4 result=vec4(0);
    float thickness=clamp(ubuf.thickness,.04,.24),radius=.38+.24*clamp(ubuf.overlap,0.,.5);
    for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x) {
        vec2 cell=base+vec2(x,y),center=cell+.5+vec2(mod(cell.y,2.)*.5,0);
        float phase=fxClock()*2.*fxPi+backgroundHash(cell,seed)*2.*fxPi;
        float squash=1.-clamp(ubuf.tilt,0.,.7)*(.5+.5*sin(phase));
        vec2 q=(p-center)/vec2(1,squash);float r=length(q);
        float mask=1.-smoothstep(thickness*.5-1./size,thickness*.5,abs(r-radius));
        vec2 direction=r>.00001?q/r:vec2(1,0);
        float facing=.5+.5*dot(direction,vec2(cos(phase),sin(phase)));
        vec4 sampled=fxRead(center*size/res);
        vec3 color=fxStraight(sampled)*(.35+.65*facing)+pow(facing,12.)*clamp(ubuf.shine,0.,2.)*.5;
        result=kineticOver(fxPaint(color,sampled.a*mask),result);
    }
    fragColor=fxFinish(original,result);
}
