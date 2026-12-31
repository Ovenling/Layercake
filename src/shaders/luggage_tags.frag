#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float swing;
    float string_width;
    float hole;
    float wear;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "themed_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,16.,96.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*res/size,cell=floor(p),q=fract(p)-.5;
    float h=backgroundHash(cell,seed),angle=sin(fxClock()*2.*fxPi+h*6.28)*clamp(ubuf.swing,0.,.5);
    vec2 pivot=vec2(0,-.25),local=fxRotate(q-pivot,-angle)+pivot;
    float shape=themedBox(local-vec2(0,.04),vec2(.22,.29),.02);
    shape=max(shape,abs(local.x)-(.22-max(0.,-.12-local.y)*.6));
    float tag=1.-smoothstep(-1./size,0.,shape),hole=clamp(ubuf.hole,.025,.13);
    tag*=smoothstep(hole,hole+1./size,length(local-vec2(0,-.17)));
    vec2 attach=fxRotate(vec2(0,-.17)-pivot,angle)+pivot;
    float cord=1.-smoothstep(clamp(ubuf.string_width,.3,2.)*.5,clamp(ubuf.string_width,.3,2.)*.5+.7,atelierSegment(q,vec2(0,-.48),attach)*size);
    vec4 sampled=atelierCell((cell+.5)*size/res,vec2(size)/res);
    float wear=backgroundNoise(local*size*1.8+cell*7.,seed)*clamp(ubuf.wear,0.,1.);
    vec3 color=fxStraight(sampled)*(.92-wear*.25);
    vec4 result=kineticOver(fxPaint(color,sampled.a*tag),fxPaint(vec3(.86,.78,.58),sampled.a*cord));
    fragColor=fxFinish(original,result);
}
