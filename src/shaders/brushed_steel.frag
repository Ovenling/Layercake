#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float grain;
    float brush_scale;
    float angle;
    float metallic;
    float highlight;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "atelier_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),p=fxRotate(v_uv*res,-radians(clamp(ubuf.angle,-3600.,3600.)));
    float seed=clamp(ubuf.seed,0.,65535.),scale=clamp(ubuf.brush_scale,.5,12.);
    float grain=backgroundHash(vec2(floor(p.x/64.),floor(p.y/scale)),seed)-.5;
    float across=dot((v_uv-.5)*res,craftDirection(ubuf.angle))/max(res.x,res.y);
    float sweep=(across-.3*sin(fxClock()*2.*fxPi))/.18;
    float highlight=exp(-sweep*sweep);
    vec3 color=mix(fxStraight(original),vec3(.15+.75*fxLuma(original)),clamp(ubuf.metallic,0.,1.));
    color*=1.+grain*clamp(ubuf.grain,0.,.8);
    color+=highlight*clamp(ubuf.highlight,0.,2.)*.45;
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
