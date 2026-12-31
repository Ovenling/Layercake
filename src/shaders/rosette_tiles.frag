#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float petals;
    float radius;
    float pinch;
    float spin;
    float brightness;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "atelier_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,10.,80.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*res/size,cell=floor(p),q=fract(p)-.5;
    vec4 sampled=atelierCell((cell+.5)*size/res,vec2(size)/res);
    float angle=dot(q,q)>.000001?atan(q.y,q.x):0.;
    angle-=(fxClock()*clamp(ubuf.spin,-2.,2.)+backgroundHash(cell,seed))*2.*fxPi;
    float petals=clamp(floor(ubuf.petals+.5),3.,12.);
    float radius=clamp(ubuf.radius,.15,.6)*(.35+.65*fxLuma(sampled));
    radius*=1.-clamp(ubuf.pinch,0.,.8)*(.5+.5*cos(angle*petals));
    float mask=1.-smoothstep(max(0.,radius-1./size),radius,length(q));
    fragColor=fxFinish(original,fxPaint(fxStraight(sampled)*clamp(ubuf.brightness,.2,3.),sampled.a*mask));
}
