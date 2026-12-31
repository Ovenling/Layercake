#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float spacing;
    float eccentricity;
    float wave;
    float softness;
    float colorize;
    float center_x;
    float center_y;
    vec3 first_color;
    vec3 second_color;
    vec3 third_color;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "aicolor_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 center=clamp(vec2(ubuf.center_x,ubuf.center_y),vec2(0),vec2(1));
    vec2 p=(v_uv-center)*fxResolution();
    float spacing=clamp(ubuf.spacing,12.,160.),clock=fxClock();
    float stretch=1.+clamp(ubuf.eccentricity,-.8,.8)*.75;
    p*=vec2(stretch,1./stretch);
    float radius=length(p),angle=worldsAngle(p);
    float ripple=(sin(angle*3.+clock*2.*fxPi)*.14+sin(angle*5.-clock*3.)*.07);
    radius+=ripple*spacing*clamp(ubuf.wave,0.,1.)*smoothstep(0.,spacing*.3,radius);
    float band=(radius/spacing-clock)*3.;
    float section=mod(floor(band),3.),fraction=fract(band);
    vec3 first=clamp(ubuf.first_color,vec3(0),vec3(1));
    vec3 second=clamp(ubuf.second_color,vec3(0),vec3(1));
    vec3 third=clamp(ubuf.third_color,vec3(0),vec3(1));
    vec3 from=section<.5?first:(section<1.5?second:third);
    vec3 to=section<.5?second:(section<1.5?third:first);
    float softness=max(clamp(ubuf.softness,.02,.5),min(fwidth(band),.5));
    vec3 palette=mix(from,to,smoothstep(1.-softness,1.,fraction));
    vec3 sourceColor=fxStraight(original);
    vec3 color=mix(sourceColor,aicolorTint(sourceColor,palette),clamp(ubuf.colorize,0.,1.));
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
