#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float angle;
    float echoes;
    float decay;
    float strength;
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
    vec2 res=fxResolution(),center=clamp(vec2(ubuf.center_x,ubuf.center_y),vec2(0),vec2(1));vec3 emission=vec3(0);
    int count=int(clamp(floor(ubuf.echoes+.5),1.,8.));
    float angle=radians(clamp(ubuf.angle,-45.,45.))*sin(fxClock()*2.*fxPi),decay=clamp(ubuf.decay,.05,.95);
    for(int i=1;i<=8;++i) {
        if(i>count)break;
        vec4 sampled=fxRead(center+fxRotate((v_uv-center)*res,angle*float(i))/res);
        emission+=sampled.rgb*pow(decay,float(i));
    }
    fragColor=fxFinish(original,craftEmit(original,emission*clamp(ubuf.strength,0.,3.)));
}
