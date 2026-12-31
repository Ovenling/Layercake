#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float amount;
    float thread_size;
    float contrast;
    float roughness;
    float angle;
    float phase;
    float speed;
    float time_offset;
    float seed;
} ubuf;
#include "background_noise.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 resolution=max(ubuf.layercake_resolution,vec2(1));
    float a=radians(ubuf.angle);
    mat2 rotation=mat2(cos(a),-sin(a),sin(a),cos(a));
    vec2 p=rotation*((v_uv-.5)*resolution);
    float size=max(ubuf.thread_size,2.);
    float phase=ubuf.phase+(ubuf.layercake_time+ubuf.time_offset)*ubuf.speed;
    vec2 weave=p/size*vec2(.75,1.35)+vec2(phase,phase*.5);
    vec2 cell=floor(weave),f=fract(weave);
    float over=mod(cell.x+cell.y,2.);
    float across=mix(f.y,f.x,over);
    float along=mix(f.x,f.y,over);
    // A rounded, slightly uneven yarn is laid over the perpendicular yarn.
    float yarnNoise=backgroundNoise(cell+vec2(along*3.,across),ubuf.seed);
    float center=.5+(yarnNoise-.5)*clamp(ubuf.roughness,0.,1.)*.10;
    float edge=abs(across-center)/.46;
    float coverage=1.-smoothstep(.88,1.05,edge);
    float cylinder=sqrt(max(0.,1.-edge*edge));
    float endLift=.5+.5*sin(along*3.14159265);
    float height=cylinder*(.72+.28*endLift);
    // Light catches the top-left side of each yarn; gaps and crossings recede.
    float side=clamp((center-across)/.46,-1.,1.);
    float underside=.65+.14*sin(along*3.14159265);
    float lighting=mix(underside,.58+.52*height+.16*side,coverage);
    float crossing=smoothstep(.05,.25,along)*(1.-smoothstep(.75,.95,along));
    lighting*=.92+.08*crossing;
    float fiberPhase=across*4.+backgroundNoise(vec2(along*3.,cell.y),ubuf.seed+3.)*.25;
    float fibers=sin(fiberPhase*6.2831853);
    float fiberResolved=1.-smoothstep(.3,.65,fwidth(fiberPhase));
    float fuzz=backgroundHash(floor(p),ubuf.seed+7.)-.5;
    float rough=clamp(ubuf.roughness,0.,1.);
    lighting+=(fibers*.08*fiberResolved+fuzz*.16)*rough*coverage;
    float light=(lighting-1.)*clamp(ubuf.contrast,0.,1.);
    // Average unresolved thread crossings rather than aliasing fine weave.
    float footprint=max(fwidth(weave.x),fwidth(weave.y));
    float resolved=1.-smoothstep(.25,.75,footprint);
    // Dye follows each yarn across its width, producing woven color boundaries.
    vec2 yarn=mix(vec2(weave.x,cell.y+center),vec2(cell.x+center,weave.y),over);
    vec2 yarnPixel=(yarn-vec2(phase,phase*.5))*size/vec2(.75,1.35);
    vec2 yarnUV=transpose(rotation)*yarnPixel/resolution+.5;
    vec2 halfPixel=.5/resolution;
    vec4 dye=texture(source,clamp(yarnUV,halfPixel,1.-halfPixel));
    vec3 sourceColor=original.rgb/max(original.a,.000001);
    vec3 yarnColor=dye.a>.000001 ? dye.rgb/dye.a : sourceColor;
    vec3 base=mix(sourceColor,yarnColor,resolved*.65);
    vec3 fabric=clamp(base*(1.+light*resolved)+vec3(.14,.12,.09)*max(light,0.)*resolved,0.,1.);
    fragColor=vec4(mix(original.rgb,fabric*original.a,clamp(ubuf.amount,0.,1.)),original.a)*ubuf.layercake_opacity;
}
