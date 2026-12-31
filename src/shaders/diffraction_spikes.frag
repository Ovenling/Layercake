#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float reach;
    float rays;
    float threshold;
    float softness;
    float intensity;
    float rotation;
    vec3 tint;
    float phase;
    float speed;
    float time_offset;
} ubuf;
#include "craft_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0. || ubuf.intensity<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    int rays=int(clamp(floor(ubuf.rays+.5),3.,12.));
    float reach=clamp(ubuf.reach,4.,128.),threshold=clamp(ubuf.threshold,0.,1.),softness=clamp(ubuf.softness,.005,.4);
    float rotation=radians(clamp(ubuf.rotation,-3600.,3600.))+fxClock()*.6;
    vec3 glow=vec3(0);float total=0.;
    for(int ray=0;ray<12;++ray) {
        if(ray>=rays)break;
        float angle=rotation+float(ray)*2.*fxPi/float(rays);
        vec2 direction=vec2(cos(angle),sin(angle));
        for(int i=1;i<=24;++i) {
            float unit=float(i)/24.,weight=exp(-unit*3.);
            vec4 sampled=fxRead(v_uv+direction*unit*reach/fxResolution());
            float gate=smoothstep(threshold-softness,threshold+softness,fxLuma(sampled));
            glow+=sampled.rgb*gate*weight;total+=weight;
        }
    }
    vec3 emission=glow/max(total,.001)*clamp(ubuf.intensity,0.,4.)*clamp(ubuf.tint,0.,1.);
    fragColor=fxFinish(original,craftEmit(original,emission));
}
