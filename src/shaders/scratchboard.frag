#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float strokes;
    float width;
    float jitter;
    float contrast;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "workshop_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,5.,40.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*res/size,cell=floor(p),q=fract(p)-.5;
    float tone=pow(clamp(fxLuma(atelierCell((cell+.5)*size/res,vec2(size)/res)),0.,1.),clamp(ubuf.contrast,.2,3.));
    int strokes=int(clamp(floor(ubuf.strokes+.5),1.,6.));float ink=0.;
    for(int i=0;i<6;++i)if(i<strokes) {
        float h=backgroundHash(cell+vec2(i*13,i*7),seed),h2=backgroundHash(cell+vec2(i*9+5,i*17),seed);
        float a=(h-.5)*2.4+sin(fxClock()*2.*fxPi+h2*6.28)*clamp(ubuf.jitter,0.,1.)*.4;
        vec2 center=vec2((float(i)+.5)/float(strokes)-.5,(h2-.5)*.35);
        vec2 axis=vec2(sin(a),cos(a));float reach=.08+.35*tone;
        float d=atelierSegment(q,center-axis*reach,center+axis*reach)*size;
        ink=max(ink,(1.-smoothstep(clamp(ubuf.width,.3,3.)*.5,clamp(ubuf.width,.3,3.)*.5+.7,d))*tone);
    }
    fragColor=fxFinish(original,fxPaint(mix(vec3(.015,.02,.025),vec3(.93,.95,.91),ink),original.a));
}
