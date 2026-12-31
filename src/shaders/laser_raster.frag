#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float width;
    float pitch;
    float detail;
    float brightness;
    float base;
    float angle;
    vec3 color;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "kinetic_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float angle=radians(clamp(ubuf.angle,-3600.,3600.));
    vec2 p=fxRotate((v_uv-.5)*res,-angle);
    float span=abs(sin(angle))*res.x+abs(cos(angle))*res.y;
    float center=(fract(fxClock())-.5)*(span+4.*clamp(ubuf.width,2.,128.));
    float beam=exp(-pow((p.y-center)/clamp(ubuf.width,2.,128.),2.));
    float pitch=clamp(ubuf.pitch,2.,24.),raster=.6+.4*cos(p.y/pitch*2.*fxPi);
    float edges=clamp(length(kineticGradient(v_uv,1.))*clamp(ubuf.detail,0.,6.),0.,1.);
    vec3 color=fxStraight(original)*clamp(ubuf.base,0.,1.);
    color+=clamp(ubuf.color,0.,1.)*(fxLuma(original)+edges)*beam*raster*clamp(ubuf.brightness,0.,3.);
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
