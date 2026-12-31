#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float pitch;
    float registration;
    float dot_gain;
    float ink_density;
    float angle;
    float paper;
    float phase;
    float speed;
    float time_offset;
} ubuf;
#include "craft_filter.glsl"
float pressPlate(float rotation,int channel) {
    float pitch=clamp(ubuf.pitch,3.,48.),angle=radians(clamp(ubuf.angle,-3600.,3600.)+rotation);
    vec2 res=fxResolution();
    float t=fxClock()*2.*fxPi+float(channel)*1.7;
    vec2 shift=vec2(cos(t),sin(t))*clamp(ubuf.registration,0.,12.);
    vec2 p=fxRotate(v_uv*res-shift,-angle)/pitch;
    vec3 color=craftColor(fxRotate((floor(p)+.5)*pitch,angle)/res,fxStraight(texture(source,v_uv)));
    vec3 ink=1.-color;float black=min(ink.r,min(ink.g,ink.b));
    float level=channel==3?black:(ink[clamp(channel,0,2)]-black)/max(1.-black,.001);
    level=clamp(level+clamp(ubuf.dot_gain,-.4,.4),0.,1.);
    if(level<=0.)return 0.;
    float radius=sqrt(level)*.7,aa=.6/pitch;
    return 1.-smoothstep(max(0.,radius-aa),radius+aa,length(fract(p)-.5));
}
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0. || ubuf.ink_density<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec3 ink=vec3(pressPlate(0.,0),pressPlate(60.,1),pressPlate(-15.,2));
    float black=pressPlate(30.,3);
    vec3 paper=mix(vec3(1),vec3(1,.92,.78),clamp(ubuf.paper,0.,1.));
    vec3 color=(1.-ink)*(1.-black)*paper;
    fragColor=fxFinish(original,fxPaint(mix(fxStraight(original),color,clamp(ubuf.ink_density,0.,1.)),original.a));
}
