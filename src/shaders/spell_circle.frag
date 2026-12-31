#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float radius;
    float rings;
    float symbols;
    float width;
    float glow;
    vec3 tint;
    float center_x;
    float center_y;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "worlds_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float clock=fxClock();
    float shortSide=min(res.x,res.y),radius=clamp(ubuf.radius,.15,.9)*shortSide;
    vec2 p=(v_uv-clamp(vec2(ubuf.center_x,ubuf.center_y),0.,1.))*res;
    float r=length(p),angle=worldsAngle(p),rings=floor(clamp(ubuf.rings,2.,6.)+.5),symbols=floor(clamp(ubuf.symbols,5.,24.)+.5);
    float d=1e6,shine=0.;
    for(int i=0;i<6;++i)if(float(i)<rings) {
        float band=radius*(.3+.7*float(i)/max(1.,rings-1.));
        float a=angle+clock*2.*fxPi*(mod(float(i),2.)<.5?1.:-.7);
        float arc=step(.16,fract(a*symbols/(2.*fxPi)+float(i)*.3));
        if(arc>.5)d=min(d,abs(r-band));
        float sector=2.*fxPi/symbols,slot=floor(a/sector+.5);
        vec2 local=vec2((a-slot*sector)*band,r-band)/(radius*.18);
        if(abs(local.x)<.5 && abs(local.y)<.5)
            d=min(d,worldsRune(local,mod(mod(slot,symbols)+float(i)*7.,16.))*radius*.18);
        shine+=exp(-abs(r-band)/max(1.,radius*.025))*(.5+.5*cos(a*3.+float(i)));
    }
    float ink=worldsStroke(d,clamp(ubuf.width,.4,4.)*.5,.8);
    vec3 color=fxStraight(original)*.7+clamp(ubuf.tint,0.,1.)*(ink+.25*shine)*clamp(ubuf.glow,0.,1.);
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
