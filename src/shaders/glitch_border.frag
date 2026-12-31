#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float width; float block_size; float displacement; float rgb_split; float frequency; float intensity;
    vec3 color; float seed; float speed; float phase; float time_offset;
} ubuf;
#include "border_atmosphere.glsl"

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0. || ubuf.intensity<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),p=v_uv*res;
    float width=clamp(ubuf.width,2.,14.),block=clamp(ubuf.block_size,2.,32.);
    float displacement=clamp(ubuf.displacement,0.,14.),split=clamp(ubuf.rgb_split,0.,8.);
    float seed=clamp(ubuf.seed,0.,65535.),clock=fxClock();
    float tick=floor(clock*clamp(ubuf.frequency,.2,12.));
    float row=floor(p.y/block),random=backgroundHash(vec2(row,tick),seed+13.);
    float offset=(random*2.-1.)*displacement;
    vec2 cell=floor(p/vec2(block*2.3,block));
    float packet=backgroundHash(cell+vec2(tick,0.),seed+37.);
    float activity=smoothstep(.32,.57,random)*smoothstep(.18,.42,packet);
    WaterEdgeBand band=waterBand(p,width+2.);
    float rim=(1.-smoothstep(width*.22,width*.55,abs(band.distance)))*band.strength;
    float shifted=edgeBoundary((p-vec2(offset,0.))/res,width*.4);
    float red=edgeBoundary((p-vec2(offset+split,0.))/res,width*.27);
    float blue=edgeBoundary((p-vec2(offset-split,0.))/res,width*.27);
    float scan=.55+.45*step(.35,fract(p.y*.5+random));
    float coverage=(rim*.12+shifted*activity*.78)*scan;
    coverage=max(coverage,max(red,blue)*activity*.54);
    coverage*=clamp(ubuf.intensity,0.,1.);
    vec3 tint=clamp(ubuf.color,0.,1.);
    vec3 fringe=vec3(red,.2*min(red,blue),blue);
    float channels=max(red,blue);
    tint=mix(tint,clamp(tint*.25+fringe,0.,1.),clamp(channels*split*.3,0.,.9));
    float barcode=step(.62,backgroundHash(vec2(floor(p.x/2.),row+tick),seed+61.));
    tint=mix(tint,vec3(1.),barcode*activity*.3);
    fragColor=fxFinish(original,edgeOver(original,tint,coverage));
}
