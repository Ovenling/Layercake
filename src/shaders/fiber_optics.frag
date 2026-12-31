#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float spacing;
    float bend;
    float focus;
    float glow;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "worlds_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float clock=fxClock();
    float spacing=clamp(ubuf.spacing,3.,24.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 pixel=v_uv*res;
    float field=sin(pixel.x/res.x*6.283+clock*2.)*clamp(ubuf.bend,0.,24.);
    float lane=floor((pixel.y-field)/spacing),h=backgroundHash(vec2(lane,0),seed);
    float y=(lane+.5)*spacing+field,dist=abs(pixel.y-y);
    vec4 sampled=fxRead(vec2(v_uv.x,(lane+.5)*spacing/res.y));
    float line=worldsStroke(dist,.55+.35*clamp(ubuf.focus,0.,1.),.65);
    float pulse=exp(-themedSquare((fract(v_uv.x-clock*(.7+h*.6)+h)-.5)/(.035+.1*(1.-clamp(ubuf.focus,0.,1.)))));
    float halo=exp(-dist/spacing*5.)*pulse*clamp(ubuf.glow,0.,1.)*.45;
    vec3 color=fxStraight(sampled)*(.65+1.8*pulse)+vec3(.25,.55,.8)*pulse*clamp(ubuf.glow,0.,1.);
    fragColor=fxFinish(original,fxPaint(color,sampled.a*clamp(line+halo,0.,1.)));
}
