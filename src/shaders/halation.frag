#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float radius;
    float threshold;
    float softness;
    float intensity;
    vec3 tint;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "kinetic_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec3 glow=vec3(0);float radius=clamp(ubuf.radius,1.,64.)*(.8+.2*sin(fxClock()*2.*fxPi));
    float threshold=clamp(ubuf.threshold,0.,1.),softness=clamp(ubuf.softness,.005,.4);
    for(int i=0;i<32;++i) {
        float angle=float(i)*2.39996323;
        vec2 offset=vec2(cos(angle),sin(angle))*sqrt((float(i)+.5)/32.)*radius;
        vec4 sampled=fxRead(v_uv+offset/fxResolution());
        glow+=sampled.rgb*smoothstep(threshold-softness,threshold+softness,fxLuma(sampled));
    }
    vec3 emission=glow/32.*clamp(ubuf.tint,0.,1.)*clamp(ubuf.intensity,0.,4.);
    fragColor=fxFinish(original,craftEmit(original,emission));
}
