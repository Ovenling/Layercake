#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float contrast;
    float edge_strength;
    float scan;
    float width;
    vec3 color;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "studio_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float luma=fxLuma(original),edge=clamp(length(kineticGradient(v_uv,1.))*clamp(ubuf.edge_strength,0.,4.),0.,1.);
    float band=fract(v_uv.y-fxClock()+.5)-.5;
    float scan=exp(-pow(band/clamp(ubuf.width,.02,.5),2.))*clamp(ubuf.scan,0.,1.);
    float brightness=pow(clamp(1.-luma,0.,1.),clamp(ubuf.contrast,.3,3.))*.65+edge*.5;
    vec3 color=clamp(ubuf.color,0.,1.)*brightness*(.7+.8*scan);
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
