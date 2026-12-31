#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float depth;
    float light_angle;
    float shading;
    float gloss;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "kinetic_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 direction=fxRotate(craftDirection(ubuf.light_angle),fxClock()*2.*fxPi);
    float depth=clamp(ubuf.depth,0.,48.);
    float height=fxLuma(original)-.5;
    vec2 uv=v_uv-direction*height*depth/fxResolution();
    vec4 sampled=fxRead(uv);vec2 slope=kineticGradient(uv,2.)*depth*.15;
    vec3 normal=normalize(vec3(-slope,1.)),light=normalize(vec3(direction,.8));
    float diffuse=dot(normal,light),specular=pow(max(dot(normal,normalize(light+vec3(0,0,1))),0.),20.);
    vec3 color=fxStraight(sampled)*(1.+clamp(ubuf.shading,0.,1.)*(diffuse-.65));
    color+=clamp(ubuf.gloss,0.,1.)*specular*.6;
    fragColor=fxFinish(original,fxPaint(color,sampled.a));
}
