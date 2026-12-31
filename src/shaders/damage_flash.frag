#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float force;
    float width;
    float shake;
    vec3 tint;
    float scanlines;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "themed_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float force=clamp(ubuf.force,0.,1.5);
    if(force<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float clock=fxClock()*2.*fxPi,impact=pow(.5+.5*sin(clock),6.);
    vec2 offset=vec2(sin(clock*7.),cos(clock*5.))*clamp(ubuf.shake,0.,24.)*force*impact;
    vec4 sampled=fxRead(v_uv+offset/res);
    float edge=min(min(v_uv.x,1.-v_uv.x),min(v_uv.y,1.-v_uv.y));
    float border=1.-smoothstep(0.,clamp(ubuf.width,.02,.4),edge);
    vec3 color=mix(fxStraight(sampled),clamp(ubuf.tint,0.,1.),clamp(force*impact*(.15+border*.7),0.,1.));
    float scan=.5+.5*sin(v_uv.y*res.y*fxPi*.5);
    color*=1.-scan*clamp(ubuf.scanlines,0.,.8)*impact*force*.5;
    fragColor=fxFinish(original,fxPaint(color,sampled.a));
}
