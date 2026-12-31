#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float amplitude; float wavelength; float damping; float center_x; float center_y;
    float chromatic; float phase; float speed; float time_offset;
} ubuf;
#include "source_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0. || ubuf.amplitude<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),d=(v_uv-clamp(vec2(ubuf.center_x,ubuf.center_y),0.,1.))*res;
    float radius=length(d),wavelength=clamp(ubuf.wavelength,8.,256.);
    vec2 direction=radius>.0001?d/radius:vec2(0);
    float envelope=exp(-clamp(ubuf.damping,0.,8.)*radius/min(res.x,res.y));
    envelope*=smoothstep(0.,min(wavelength*.2,6.),radius);
    float wave=sin(radius/wavelength*2.*fxPi-fxClock()*2.*fxPi);
    vec2 offset=direction*clamp(ubuf.amplitude,0.,48.)*wave*envelope;
    fragColor=fxFinish(original,fxRefract(offset,clamp(ubuf.chromatic,0.,1.)));
}
