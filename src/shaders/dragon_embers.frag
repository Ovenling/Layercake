#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float cracks;
    float heat;
    float speed;
    float seed;
    float phase;
    float time_offset;
    float charring;
} ubuf;
#include "worlds_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float clock=fxClock();
    float size=clamp(ubuf.size,12.,96.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*res/size;vec3 pebble=workshopPebble(p,seed);
    float fissure=1.-smoothstep(clamp(ubuf.cracks,.02,.2),clamp(ubuf.cracks,.02,.2)+1./size,pebble.z);
    float heat=.5+.5*sin(clock*6.283+p.y*1.7+backgroundNoise(p*.7,seed)*5.);
    float glow=fissure*(.2+.8*heat)*clamp(ubuf.heat,0.,1.);
    float rough=backgroundNoise(p*20.,seed);
    vec3 color=fxStraight(original)*(1.-clamp(ubuf.charring,0.,1.)*(.35+.45*rough));
    color+=vec3(1.,.12+.55*heat,.015)*glow;
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
