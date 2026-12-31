#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float grain;
    float frequency;
    float contrast;
    float scan;
    vec3 tint;
    float center_x;
    float center_y;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "themed_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),center=clamp(vec2(ubuf.center_x,ubuf.center_y),0.,1.);
    vec2 p=(v_uv-center)*res/min(res.x,res.y);
    float frequency=clamp(ubuf.frequency,.5,5.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 noisePoint=v_uv*res*frequency+vec2(fxClock()*17.,-fxClock()*9.);
    float speck=backgroundNoise(noisePoint,seed),grain=clamp(ubuf.grain,0.,1.);
    float tone=pow(clamp(fxLuma(original),0.,1.),clamp(ubuf.contrast,.2,3.));
    float angle=dot(p,p)>.000001?atan(p.y,p.x):0.;
    float beam=exp(-themedSquare((angle+fxPi*.5-.6*sin(fxClock()*2.*fxPi))/.2));
    float echo=tone*(1.-grain*.6+grain*speck*1.2)*(.6+beam*clamp(ubuf.scan,0.,1.));
    fragColor=fxFinish(original,fxPaint(clamp(ubuf.tint,0.,1.)*echo,original.a));
}
