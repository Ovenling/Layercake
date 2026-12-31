#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float radius;
    float inner_radius;
    float rotation;
    float center_x;
    float center_y;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "kinetic_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),center=clamp(vec2(ubuf.center_x,ubuf.center_y),vec2(0),vec2(1));
    vec2 p=(v_uv-center)*res/min(res.x,res.y);float r=length(p);
    float radius=clamp(ubuf.radius,.1,1.5),inner=min(clamp(ubuf.inner_radius,0.,1.4),radius-.02);
    float rotation=clamp(ubuf.rotation,-3600.,3600.)/360.+fxClock();
    vec2 uv=vec2(fract(atan(p.y,p.x)/(2.*fxPi)+.5+rotation),1.-(r-inner)/(radius-inner));
    vec4 sampled=fxRead(uv);float aa=1./min(res.x,res.y);
    float coverage=(1.-smoothstep(radius-aa,radius,r))*smoothstep(inner,inner+aa,r);
    fragColor=fxFinish(original,sampled*coverage);
}
