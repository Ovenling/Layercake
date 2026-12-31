#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float tilt;
    float gap;
    float contrast;
    float brightness;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "workshop_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,8.,64.);
    vec2 p=v_uv*res/size,cell=floor(p),q=fract(p)-.5;
    vec4 sampled=atelierCell((cell+.5)*size/res,vec2(size)/res);
    float tone=clamp((fxLuma(sampled)-.5)*clamp(ubuf.contrast,.2,3.)+.5,0.,1.);
    float h=backgroundHash(cell,clamp(ubuf.seed,0.,65535.));
    float signal=clamp((tone-.5)*2.+.55*sin(fxClock()*2.*fxPi+h*3.),-1.,1.);
    float facing=mix(1.,max(.025,abs(signal)),clamp(ubuf.tilt,0.,1.));
    float radius=.5*(1.-clamp(ubuf.gap,.02,.4));
    vec2 local=q/vec2(facing,1.);
    float mask=1.-smoothstep(radius-1./size,radius,length(local));
    vec3 color=signal>=0.?vec3(.96,.95,.88)*clamp(ubuf.brightness,.2,2.):vec3(.025,.03,.035);
    color*=.65+.35*facing;
    fragColor=fxFinish(original,fxPaint(color,sampled.a*mask));
}
