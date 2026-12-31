#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float blades;
    float opening;
    float spin;
    float shading;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "workshop_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,12.,96.);
    vec2 p=v_uv*res/size,cell=floor(p),q=fract(p)-.5;
    float blades=clamp(floor(ubuf.blades+.5),3.,10.),sector=2.*fxPi/blades;
    float angle=dot(q,q)>.000001?atan(q.y,q.x):0.;
    float a=angle+fxClock()*2.*fxPi*clamp(ubuf.spin,-2.,2.);
    float radial=length(q),local=mod(a+sector*.5,sector)-sector*.5;
    float open=clamp(ubuf.opening,.1,1.)*(.65+.35*sin(fxClock()*2.*fxPi+cell.x*.3+cell.y*.17));
    float hole=1.-smoothstep(open*.38-1./size,open*.38,radial*cos(local));
    vec4 sampled=atelierCell((cell+.5)*size/res,vec2(size)/res);
    float leaf=.28+.2*(.5+.5*cos(a*blades-fxClock()*2.*fxPi));
    vec3 plate=fxStraight(sampled)*mix(.6,leaf,clamp(ubuf.shading,0.,1.));
    plate+=(1.-smoothstep(0.,.025,abs(radial*cos(local)-open*.38)))*.2;
    float outer=1.-smoothstep(.47-1./size,.47,radial);
    vec4 result=mix(fxPaint(plate,sampled.a),original,hole);result*=outer;
    fragColor=fxFinish(original,result);
}
