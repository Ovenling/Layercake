#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float spacing;
    float thickness;
    float bend;
    float frequency;
    float angle;
    float contrast;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "atelier_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 p=fxRotate(v_uv*fxResolution(),-radians(clamp(ubuf.angle,-3600.,3600.)));
    float spacing=clamp(ubuf.spacing,4.,48.);
    float wave=sin(p.x/clamp(ubuf.frequency,16.,256.)*2.*fxPi-fxClock()*2.*fxPi)*clamp(ubuf.bend,0.,12.);
    float distanceToLine=abs(fract((p.y+wave)/spacing)-.5);
    float tone=clamp((fxLuma(original)-.5)*clamp(ubuf.contrast,.2,3.)+.5,0.,1.);
    float width=(1.-tone)*clamp(ubuf.thickness,.1,1.5)*.48;
    float ink=1.-smoothstep(max(0.,width-.6/spacing),width+.6/spacing,distanceToLine);
    fragColor=fxFinish(original,fxPaint(vec3(1.-ink),original.a));
}
