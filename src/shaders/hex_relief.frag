#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float depth;
    float rim;
    float gloss;
    float light_angle;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "workshop_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,8.,80.);
    vec2 p=v_uv*res/size,q=workshopHex(p),center=p-q;
    float edge=.8660254-max(abs(q.x),dot(abs(q),vec2(.5,.8660254)));
    float rim=clamp(ubuf.rim,.02,.35),slope=1.-smoothstep(0.,rim,edge);
    vec3 normal=normalize(vec3(q*clamp(ubuf.depth,0.,1.5)*(slope*4.+.1),1.));
    vec3 light=atelierLight(fxClock()+clamp(ubuf.light_angle,-3600.,3600.)/360.);
    float facing=max(dot(normal,light),0.);
    vec4 sampled=atelierCell(center*size/res,vec2(size*.8)/res);
    vec3 color=fxStraight(sampled)*(.5+.5*facing)+pow(facing,24.)*clamp(ubuf.gloss,0.,1.5)*.3;
    float mask=smoothstep(0.,1./size,edge);
    fragColor=fxFinish(original,fxPaint(color,sampled.a*mask));
}
