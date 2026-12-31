#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float bevel;
    float relief;
    float variation;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "workshop_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,8.,96.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*res/size,cell=floor(p),q=fract(p);
    bool mirror=backgroundHash(cell,seed)>.5;
    if(mirror)q.x=1.-q.x;
    bool lower=q.x+q.y<1.;
    vec2 center=vec2(lower?1./3.:2./3.);
    float edge=lower?min(min(q.x,q.y),(1.-q.x-q.y)*.7071068):
        min(min(1.-q.x,1.-q.y),(q.x+q.y-1.)*.7071068);
    vec2 slope=lower?vec2(-.7,-.4):vec2(.5,.8);
    if(mirror) {center.x=1.-center.x;slope.x=-slope.x;}
    float bevel=clamp(ubuf.bevel,.015,.3),relief=clamp(ubuf.relief,0.,1.5);
    float ridge=smoothstep(0.,bevel,edge);
    vec3 normal=normalize(vec3(slope*relief,1.)),light=atelierLight(fxClock());
    vec4 sampled=atelierCell((cell+center)*size/res,vec2(size*.5)/res);
    float variation=backgroundHash(cell+vec2(lower?7.:19.),seed)-.5;
    float shade=(.5+.5*max(dot(normal,light),0.))*(.55+.45*ridge);
    shade*=1.+variation*clamp(ubuf.variation,0.,.6);
    float mask=smoothstep(0.,1./size,edge);
    fragColor=fxFinish(original,fxPaint(fxStraight(sampled)*shade,sampled.a*mask));
}
