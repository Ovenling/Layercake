#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float size; float lead; float saturation; float glow;
    vec3 lead_color;
    float speed; float seed; float phase; float time_offset;
} ubuf;
#include "surface_cells.glsl"

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0. || original.a<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float size=clamp(ubuf.size,8.,160.), seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*fxResolution()/size, center;
    float gap;
    surfaceCell(p,seed,center,gap);
    vec3 glass=surfaceDye(center*size,vec2(.24*size,0.),vec2(0.,.24*size),original);
    float tone=dot(glass,vec3(.2126,.7152,.0722));
    glass=mix(vec3(tone),glass,clamp(ubuf.saturation,0.,2.5));

    float t=fxClock()*2.*fxPi;
    float facing=backgroundHash(center,seed+2.);
    float glowPhase=.5+.5*sin(t+facing*4.+center.x*size/fxResolution().x*3.);
    float lead=clamp(ubuf.lead,0.,size*.45);
    float edge=gap*size-lead;
    float seam=(1.-smoothstep(-1.,1.,edge))*min(1.,lead);
    float bevel=1.-smoothstep(0.,size*.18,edge);
    float glow=clamp(ubuf.glow,0.,1.5);
    vec3 light=vec3(1.,.89,.68)*glow*glowPhase*glowPhase;
    glass=glass*(.72+.35*glowPhase-.28*bevel)+light*(.12+.38*bevel);
    vec3 metal=clamp(ubuf.lead_color,0.,1.)+.11*light;
    fragColor=fxFinish(original,fxPaint(mix(glass,metal,seam),original.a));
}
