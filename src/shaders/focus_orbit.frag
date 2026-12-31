#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float radius;
    float feather;
    float blur;
    float orbit;
    float center_x;
    float center_y;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "studio_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float side=min(res.x,res.y),time=fxClock()*2.*fxPi;
    vec2 center=clamp(vec2(ubuf.center_x,ubuf.center_y),vec2(0),vec2(1));
    center+=vec2(cos(time),sin(time))*clamp(ubuf.orbit,0.,.6)*side/res;
    float radius=clamp(ubuf.radius,.04,1.),feather=clamp(ubuf.feather,.005,.5);
    float focus=1.-smoothstep(radius,radius+feather,length((v_uv-center)*res)/side);
    vec4 blurred=studioBlur(v_uv,clamp(ubuf.blur,0.,64.));
    fragColor=fxFinish(original,mix(blurred,original,focus));
}
