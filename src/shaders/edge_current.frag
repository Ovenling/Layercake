#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float width; float pulse_length; float pulses; float glow; float detail;
    float center_x; float center_y; vec3 color;
    float phase; float speed; float time_offset;
} ubuf;
#include "source_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float contrast=0.;
    for(int i=0;i<8;++i) {
        float angle=float(i)*fxPi*.25;
        vec4 other=fxRead(v_uv+vec2(cos(angle),sin(angle))*clamp(ubuf.width,1.,24.)/fxResolution());
        contrast=max(contrast,abs(original.a-other.a)+clamp(ubuf.detail,0.,1.)*abs(fxLuma(original)-fxLuma(other))*other.a);
    }
    vec2 v=(v_uv-clamp(vec2(ubuf.center_x,ubuf.center_y),0.,1.))*fxResolution();
    float angle=dot(v,v)>0.?atan(v.y,v.x):0.;
    float wave=fract((angle/(2.*fxPi)-fxClock())*clamp(floor(ubuf.pulses+.5),1.,12.));
    float distance=min(wave,1.-wave),length=clamp(ubuf.pulse_length,.01,1.)*.5;
    float pulse=1.-smoothstep(length*.55,length,distance);
    float energy=clamp(contrast*4.,0.,1.)*pulse*clamp(ubuf.glow,0.,2.);
    vec3 color=fxStraight(original)+clamp(ubuf.color,0.,1.)*energy;
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
