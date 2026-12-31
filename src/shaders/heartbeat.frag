#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float spacing;
    float height;
    float width;
    float trail;
    float glow;
    vec3 tint;
    float variation;
    float rhythm;
    float seed;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "themed_filter.glsl"
float heartRandom(float beat,float lane,float salt) {
    return backgroundHash(vec2(beat,lane)+vec2(salt*13.71,salt*5.37),clamp(ubuf.seed,0.,65535.));
}
float heartPulse(float x,float center,float width) {
    return exp(-themedSquare((x-center)/width));
}
float heartBeat(float at,float event,float lane) {
    float variety=.4+.6*clamp(ubuf.variation,0.,1.);
    float center=event+.35+.3*heartRandom(event,lane,1.);
    float stretch=mix(1.,.65+.75*heartRandom(event,lane,2.),variety);
    float x=(at-center)/stretch;
    // Every event has independent lobe amplitudes, widths, positions and shape.
    // No row is a shifted instance of another row's waveform.
    float p=-.29+(heartRandom(event,lane,3.)-.5)*.1*variety;
    float q=-.11+(heartRandom(event,lane,4.)-.5)*.06*variety;
    float r=-.025+(heartRandom(event,lane,5.)-.5)*.08*variety;
    float s=.055+(heartRandom(event,lane,6.)-.5)*.08*variety;
    float t=.22+(heartRandom(event,lane,7.)-.5)*.12*variety;
    float wave=(.04+.24*heartRandom(event,lane,8.))*heartPulse(x,p,.025+.045*heartRandom(event,lane,9.))
        -(.06+.26*heartRandom(event,lane,10.))*heartPulse(x,q,.014+.035*heartRandom(event,lane,11.))
        +(.4+.6*heartRandom(event,lane,12.))*heartPulse(x,r,.012+.045*heartRandom(event,lane,13.))
        -(.15+.4*heartRandom(event,lane,14.))*heartPulse(x,s,.02+.045*heartRandom(event,lane,15.))
        +(.06+.32*heartRandom(event,lane,16.))*heartPulse(x,t,.05+.12*heartRandom(event,lane,17.));
    float split=heartRandom(event,lane,18.);
    if(split>.55)wave+=(split-.55)*.7*heartPulse(x,r+.08+.07*heartRandom(event,lane,19.),.018+.025*split);
    float polarity=heartRandom(event,lane,20.)>.86?-1.:1.;
    return wave*polarity*mix(.7,1.,variety);
}
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float spacing=clamp(ubuf.spacing,12.,80.);
    vec2 p=v_uv*res/spacing;
    float clock=fxClock(),row=floor(p.y),y=fract(p.y)-.5;
    // Each pixel holds the most recent sweep analytically. New beats are written
    // at the head while the already drawn trace stays in place.
    float written=floor(clock)+v_uv.x-(v_uv.x>fract(clock)?1.:0.);
    float beats=max(1.,floor(res.x/(4.*spacing)+.5));
    float rate=mix(1.,.55+1.35*heartRandom(0.,row,31.),.35+.65*clamp(ubuf.rhythm,0.,1.));
    float at=written*beats*rate+heartRandom(0.,row,32.)*8.,event=floor(at),wave=0.;
    for(int i=-1;i<=1;++i)wave+=heartBeat(at,event+float(i),row);
    float stroke=clamp(ubuf.width,.4,4.);
    float height=min(clamp(ubuf.height,0.,.5),max(.05,.5-(stroke*.5+.8)/spacing));
    float d=abs(y-clamp(wave,-.9,.9)*height)*spacing;
    float line=1.-smoothstep(stroke*.5,stroke*.5+.8,d);
    float age=fract(clock-v_uv.x);
    float tail=1.-smoothstep(0.,clamp(ubuf.trail,.1,1.),age);
    vec3 glow=clamp(ubuf.tint,0.,1.)*(line+exp(-d*.45)*.25)*(.2+.8*tail)*clamp(ubuf.glow,0.,2.);
    vec3 color=fxStraight(original)*.4+glow*(.3+.7*fxLuma(original));
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
