#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float thickness;
    float gap;
    float brightness;
    float background;
    float change;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "studio_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,12.,64.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 cellSize=vec2(size*.65,size),p=v_uv*res/cellSize,cell=floor(p),local=fract(p);
    vec4 sampled=fxRead((cell+.5)*cellSize/res);
    int digit=int(clamp(floor(fxLuma(sampled)*10.),0.,9.));
    if(backgroundHash(cell,seed)<clamp(ubuf.change,0.,1.))digit=int(mod(float(digit)+floor(fxClock()*5.),10.));
    uint bits=studioDigitMasks[digit];float ink=0.,thickness=clamp(ubuf.thickness,.03,.2),gap=clamp(ubuf.gap,0.,.12);
    for(int i=0;i<7;++i) {
        vec2 center,extent;
        if(i==0 || i==3 || i==6) {
            center=vec2(.5,i==0?.12:i==3?.88:.5);extent=vec2(.3-gap,thickness*.5);
        } else {
            center=vec2(i==1||i==2?.8:.2,i==1||i==5?.31:.69);extent=vec2(thickness*.5,.19-gap);
        }
        float sd=max(abs(local.x-center.x)-extent.x,abs(local.y-center.y)-extent.y);
        float mask=1.-smoothstep(0.,1./size,sd);
        ink=max(ink,mask*float((bits>>uint(i))&1u));
    }
    float coverage=mix(clamp(ubuf.background,0.,.5),1.,ink);
    fragColor=fxFinish(original,fxPaint(fxStraight(sampled)*clamp(ubuf.brightness,.2,3.),sampled.a*coverage));
}
