#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float spacing;
    float echoes;
    float decay;
    float angle;
    float intensity;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "kinetic_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec3 emission=vec3(0);float count=clamp(floor(ubuf.echoes+.5),1.,8.);
    float distance=clamp(ubuf.spacing,0.,64.),decay=clamp(ubuf.decay,.05,.95);
    vec2 direction=fxRotate(craftDirection(ubuf.angle),fxClock()*2.*fxPi);
    for(int i=1;i<=8;++i) {
        if(float(i)>count)break;
        vec4 sampled=fxRead(v_uv-direction*float(i)*distance/fxResolution());
        vec3 tint=.55+.45*cos(vec3(0,2.094,4.189)+float(i)*1.6+fxClock()*2.*fxPi);
        emission+=sampled.rgb*tint*pow(decay,float(i));
    }
    fragColor=fxFinish(original,craftEmit(original,emission*clamp(ubuf.intensity,0.,3.)));
}
