#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float size; float thickness; float sheen;
    vec3 cloth_color;
    float speed; float phase; float time_offset;
} ubuf;
#include "surface_cells.glsl"

vec3 stitch(vec3 cloth, vec3 dye, vec2 p, float size, float light) {
    float radius=.5*clamp(ubuf.thickness,.08,.40);
    float d=length(vec2(max(abs(p.x)-.43,0.),p.y));
    float aa=.55/size;
    float thread=1.-smoothstep(radius-aa,radius+aa,d);
    float shadow=1.-smoothstep(radius,radius+.10,d);
    float across=clamp(p.y/radius,-1.,1.);
    float roundness=sqrt(1.-across*across);
    float spec=pow(max(0.,roundness*.8+across*.6*sin(light)),6.);
    float twist=sin(28.*p.x+2.*across)*smoothstep(9.,20.,size);
    vec3 yarn=dye*(.68+.39*roundness+.07*twist);
    yarn+=vec3(1.,.92,.80)*spec*clamp(ubuf.sheen,0.,1.)*.54;
    return mix(cloth*(1.-.4*shadow),yarn,thread);
}

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0. || original.a<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float size=clamp(ubuf.size,6.,64.);
    vec2 p=v_uv*fxResolution()/size;
    vec2 q=fract(p)-.5;
    vec3 dye=surfaceDye((floor(p)+.5)*size,vec2(.30*size,0.),vec2(0.,.30*size),original);
    float puncture=1.-smoothstep(0.,.14,length(abs(q)-.38));
    vec3 cloth=clamp(ubuf.cloth_color,0.,1.)*(.9-.58*puncture);
    float t=fxClock()*2.*fxPi;
    vec2 diagonal=vec2(q.x+q.y,q.y-q.x)*.70710678;
    vec3 color=stitch(cloth,dye*.86,diagonal,size,t);
    color=stitch(color,dye,diagonal.yx,size,t+.5*fxPi);
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
