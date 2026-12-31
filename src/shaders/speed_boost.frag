#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float stretch;
    float streaks;
    float separation;
    float pulse;
    float angle;
    vec3 tint;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "worlds_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),pixel=v_uv*res;
    vec2 direction=craftDirection(clamp(ubuf.angle,-180.,180.)),crossDirection=vec2(-direction.y,direction.x);
    float clock=fxClock()*2.*fxPi,stretch=clamp(ubuf.stretch,0.,64.);
    float beat=.25+.75*themedSquare(.5+.5*sin(clock));
    float pulse=mix(1.,beat,clamp(ubuf.pulse,0.,1.));
    float streak=pow(.5+.5*sin(dot(pixel,crossDirection)*.9+clock*.8),8.);
    vec2 headOffset=-direction*stretch*(.06+.1*pulse);
    vec4 head=fxRead(v_uv+headOffset/res);
    float separation=clamp(ubuf.separation,0.,1.)*(3.+stretch*.08);
    vec4 red=fxRead(v_uv+(headOffset+direction*separation)/res);
    vec4 blue=fxRead(v_uv+(headOffset-direction*separation)/res);
    vec3 headColor=fxStraight(head);
    if(red.a>.000001)headColor.r=fxStraight(red).r;
    if(blue.a>.000001)headColor.b=fxStraight(blue).b;
    head=fxPaint(headColor,head.a);
    vec4 trails=vec4(0);float total=0.;
    for(int i=1;i<=8;++i) {
        float distance=float(i)/8.,weight=1.-distance*.65;
        vec2 offset=direction*stretch*distance*(.35+.65*streak)*pulse;
        trails+=fxRead(v_uv+offset/res)*weight;
        total+=weight;
    }
    trails/=total;
    float streaks=clamp(ubuf.streaks,0.,1.);
    vec4 result=mix(head,trails,streaks*(.22+.45*streak));
    vec3 emission=clamp(ubuf.tint,0.,1.)*trails.rgb*streaks*streak*.32;
    result.rgb=min(result.rgb+emission,vec3(result.a));
    fragColor=fxFinish(original,result);
}
