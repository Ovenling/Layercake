#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float spacing; float depth; float center_x; float center_y; float eccentricity;
    float gloss; float light_angle; float phase; float speed; float time_offset;
} ubuf;
#include "source_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float t=fxClock()*2.*fxPi,eccentricity=clamp(ubuf.eccentricity,0.,1.);
    vec2 origin=clamp(vec2(ubuf.center_x,ubuf.center_y),0.,1.)*res;
    origin+=vec2(cos(t),sin(t))*eccentricity*min(res.x,res.y)*.05;
    vec2 d=v_uv*res-origin;float radius=length(d);
    vec2 radial=radius>.0001?d/radius:vec2(0);
    float theta=radius>.0001?atan(d.y,d.x):0.;
    float groove=radius/clamp(ubuf.spacing,2.,32.)*2.*fxPi+eccentricity*sin(theta*3.-t)*3.;
    float resolved=1.-smoothstep(.6,1.8,fwidth(groove)/(2.*fxPi));
    float depth=clamp(ubuf.depth,0.,1.);
    vec3 normal=normalize(vec3(radial*cos(groove)*depth*resolved,1.));
    float angle=radians(clamp(ubuf.light_angle,-3600.,3600.))+t;
    vec3 light=normalize(vec3(cos(angle),sin(angle),.8));
    float shine=pow(max(cos(theta-angle),0.),16.)*(.35+.65*max(sin(groove),0.)*resolved);
    vec3 color=fxStraight(original)*(1.+.65*(dot(normal,light)-light.z));
    color+=vec3(.85,.9,1)*shine*clamp(ubuf.gloss,0.,1.)*.5;
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
