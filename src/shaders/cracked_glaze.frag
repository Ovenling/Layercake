#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float cell_size; float growth; float gap; float depth; float gloss;
    float light_angle; float center_x; float center_y;
    float phase; float speed; float time_offset; float seed;
} ubuf;
#include "source_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0. || ubuf.growth<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.cell_size,6.,192.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*res/size,cell=floor(p),nearest=vec2(0),nearestId=cell;
    float first=100.,second=100.;
    for(int j=-1;j<=1;++j) for(int i=-1;i<=1;++i) {
        vec2 id=cell+vec2(i,j);
        vec2 center=id+.5+.7*(vec2(backgroundHash(id,seed),backgroundHash(id,seed+1.))-.5);
        vec2 delta=p-center;float distance=length(delta);
        if(distance<first) {second=first;first=distance;nearest=delta;nearestId=id;}
        else second=min(second,distance);
    }
    float t=fxClock(),opening=.5+.5*sin(t*2.*fxPi);
    float gap=clamp(ubuf.gap,0.,8.)*opening;
    float distance=(second-first)*size*.5;
    float crack=(1.-smoothstep(gap*.5,gap*.5+.8,distance))*smoothstep(0.,.15,gap);
    vec2 origin=clamp(vec2(ubuf.center_x,ubuf.center_y),0.,1.)*res;
    float farthest=max(length(max(origin,res-origin)),1.);
    float threshold=clamp(length(v_uv*res-origin)/farthest+.04*(backgroundHash(nearestId,seed+2.)-.5),0.,1.);
    float growth=clamp(ubuf.growth,0.,1.);
    float grown=1.-smoothstep(growth*1.08-.08,growth*1.08,threshold);
    if(growth>=1.)grown=1.;
    float angle=radians(ubuf.light_angle);
    vec2 light=vec2(cos(angle),sin(angle));
    float lip=exp(-pow((distance-gap*.5-.6)/.85,2.))*dot(normalize(nearest+vec2(.0001)),light);
    float depth=clamp(ubuf.depth,0.,1.);
    vec3 color=fxStraight(original)*(1.-crack*depth*.85);
    color+=vec3(lip*.25*clamp(ubuf.gloss,0.,1.)*opening);
    fragColor=fxFinish(original,mix(original,fxPaint(color,original.a),grown));
}
