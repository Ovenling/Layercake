#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float pitch;
    float lift;
    float radius;
    float gloss;
    float wave;
    float light_angle;
    float phase;
    float speed;
    float time_offset;
} ubuf;
#include "craft_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float pitch=clamp(ubuf.pitch,4.,64.),radius=clamp(ubuf.radius,.18,.46);
    vec2 res=fxResolution(),p=v_uv*res/pitch,cell=floor(p),local=fract(p)-.5;
    vec3 sourceColor=fxStraight(original),capColor=craftColor((cell+.5)*pitch/res,sourceColor);
    float tone=dot(capColor,vec3(.2126,.7152,.0722)),t=fxClock()*2.*fxPi;
    float wave=.5+.5*sin(dot(cell,vec2(.43,.31))-t);
    float lift=min(clamp(ubuf.lift,0.,32.)/pitch,.42)*mix(tone,wave,clamp(ubuf.wave,0.,1.));
    vec2 cap=local+vec2(0,lift);
    float distance=length(cap),aa=.6/pitch;
    float head=1.-smoothstep(radius-aa,radius+aa,distance);
    float stem=(1.-smoothstep(radius*.55,radius*.55+aa,abs(local.x)))*
        smoothstep(-lift-aa,-lift+aa,local.y)*(1.-smoothstep(.3,.3+aa,local.y));
    vec3 normal=normalize(vec3(cap/max(radius,.001),sqrt(max(1.-dot(cap,cap)/(radius*radius),.02))));
    vec2 direction=craftDirection(ubuf.light_angle+fxClock()*90.);
    vec3 light=normalize(vec3(direction,1.));
    float shine=pow(max(dot(normal,normalize(light+vec3(0,0,1))),0.),24.)*clamp(ubuf.gloss,0.,1.);
    vec3 color=sourceColor*.18;
    color=mix(color,capColor*.35,stem);
    color=mix(color,capColor*(.5+.55*max(dot(normal,light),0.))+vec3(shine*.4),head);
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
