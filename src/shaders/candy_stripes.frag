#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float width;
    float twist;
    float gloss;
    float contrast;
    float angle;
    vec3 tint;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "worlds_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),p=fxRotate((v_uv-.5)*res,radians(clamp(ubuf.angle,-180.,180.)));
    float width=clamp(ubuf.width,8.,64.),clock=fxClock()*2.*fxPi;
    float bend=sin(p.y/width*.45+clock)*width*.65*clamp(ubuf.twist,0.,1.);
    float band=(p.x+bend)/width-clock*.16;
    float stripe=smoothstep(-.1,.1,cos(band*fxPi));
    vec3 src=fxStraight(original),tint=clamp(ubuf.tint,0.,1.);
    vec3 palette=mix(vec3(1.,.94,.82),tint,stripe);
    vec3 coated=palette*(.45+.55*fxLuma(original))+src*.25;
    vec3 color=mix(src,coated,clamp(ubuf.contrast,0.,1.));
    float gloss=pow(max(0.,sin(band*fxPi+.7)),10.)*(.7+.3*cos(p.y/width*.6-clock));
    color+=vec3(1.,.94,.84)*gloss*clamp(ubuf.gloss,0.,1.)*.4;
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
