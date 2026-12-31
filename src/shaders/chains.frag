#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(binding=2) uniform sampler2D alphaBounds;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float animation; float disappear_direction; float at; float duration;
    float chain_count; float link_size; float thickness; float seed;
    vec3 color; vec3 rust_color; vec3 highlight_color;
    float rust; float roughness; float shine; float speed; float phase; float time_offset;
} ubuf;
#include "source_filter.glsl"

vec4 over(vec4 back,vec3 front,float coverage) {
    coverage=clamp(coverage,0.,1.);
    return vec4(front*coverage,coverage)+back*(1.-coverage);
}
float randomAt(float chain,float salt) {
    return backgroundHash(vec2(chain,salt),clamp(ubuf.seed,0.,65535.));
}
float ring(vec2 q,float straight,float radius) {
    return length(vec2(q.x-clamp(q.x,-straight,straight),q.y))-radius;
}
vec3 metalAt(vec2 q,float straight,float radius,float tube,float chain,float link) {
    vec2 radial=vec2(q.x-clamp(q.x,-straight,straight),q.y);
    float r=length(radial),across=clamp((r-radius)/tube,-1.,1.);
    vec3 normal=vec3(radial/max(r,.00001)*across,sqrt(max(0.,1.-across*across)));
    vec3 light=normalize(vec3(-.35,-.65,1.));
    float diffuse=max(0.,dot(normal,light));
    float rough=clamp(ubuf.roughness,0.,1.);
    float spec=pow(max(0.,dot(normal,normalize(light+vec3(0.,0.,1.)))),mix(72.,7.,rough));
    float materialSeed=clamp(ubuf.seed,0.,65535.)+chain*173.+link*29.;
    // Coordinates travel with each physical link, including during feeding.
    float pits=backgroundFbm(q*.29,materialSeed);
    float corrosion=smoothstep(.28,.69,pits+(clamp(ubuf.rust,0.,1.)-.5)*1.35);
    corrosion*=step(.0001,ubuf.rust);
    vec3 steel=clamp(ubuf.color,0.,1.)*(.52+.48*diffuse);
    vec3 oxide=clamp(ubuf.rust_color,0.,1.)*(.48+.42*diffuse)*(.8+.35*pits);
    vec3 finish=mix(steel,oxide,corrosion);
    float flecks=backgroundNoise(q*1.9,materialSeed+13.);
    finish*=1.-rough*.22*flecks;
    finish=mix(finish,clamp(ubuf.highlight_color,0.,1.),spec*clamp(ubuf.shine,0.,1.)*(1.-corrosion*.82)*(1.-rough*.45));
    return finish;
}
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.){fragColor=original*ubuf.layercake_opacity;return;}
    vec4 bounds=texelFetch(alphaBounds,ivec2(0),0);
    if(bounds.z<0. || bounds.w<0.){fragColor=original*ubuf.layercake_opacity;return;}
    int count=int(clamp(floor(ubuf.chain_count+.5),1.,16.));
    float timeline=clamp((fxClock()-ubuf.at)/max(ubuf.duration,.00001),0.,1.);
    bool forwards=ubuf.animation>.5 && ubuf.animation<1.5 && ubuf.disappear_direction>.5;
    float pose=ubuf.animation>1.5?1.:(ubuf.animation>.5?1.-timeline:timeline);
    if(pose<=0.){fragColor=original*ubuf.layercake_opacity;return;}
    vec2 resolution=fxResolution(),pixel=v_uv*resolution;
    float size=clamp(ubuf.link_size,12.,128.);
    float tube=.5*clamp(ubuf.thickness,.5,min(16.,size*.2));
    float pitch=size*.69;
    // Derivatives are evaluated outside divergent path branches.
    float aa=max(.35,length(fwidth(pixel))*.5);
    vec4 result=original;
    for(int index=0;index<16;++index) {
        if(index>=count)break;
        float removal=clamp(timeline*float(count)-float(index),0.,1.);
        float progress=forwards?1.-removal:clamp(pose*float(count)-float(index),0.,1.);
        if(progress<=0.)continue;
        float chain=float(index);
        float side=floor(randomAt(chain,3.)*4.);
        float tilt=mix(-.7,.7,randomAt(chain,7.));
        vec2 direction=side<.5?vec2(1.,tilt):side<1.5?vec2(tilt,1.):side<2.5?vec2(-1.,tilt):vec2(tilt,-1.);
        direction=normalize(direction);
        vec2 normal=vec2(-direction.y,direction.x);
        vec2 center=(bounds.xy+bounds.zw)*.5;
        vec2 extent=max(bounds.zw-bounds.xy,vec2(1.));
        center+=normal*(randomAt(chain,11.)-.5)*min(extent.x,extent.y)*.58;
        // Intersect the seeded line with the capture, extending through its
        // boundary so the offscreen ends act as external anchor points.
        vec2 safeDirection=vec2(abs(direction.x)<.00001?.00001:direction.x,abs(direction.y)<.00001?.00001:direction.y);
        vec2 t0=-center/safeDirection,t1=(resolution-center)/safeDirection;
        vec2 nearT=min(t0,t1),farT=max(t0,t1);
        float entry=max(nearT.x,nearT.y),exit=min(farT.x,farT.y);
        vec2 start=center+direction*entry;
        float span=max(1.,exit-entry);
        vec2 delta=pixel-start;
        float along=dot(delta,direction),perp=dot(delta,normal);
        float slack=min(30.,span*.06)*sin(progress*fxPi);
        float bend=sin(clamp(along/span,0.,1.)*fxPi)*slack;
        if(abs(perp-bend)>size*.45+tube+aa*3.)continue;
        float feed=smoothstep(0.,.86,progress);
        float tip=forwards?span+size+smoothstep(0.,1.,removal)*(span+2.*size):mix(-size,span+size,feed);
        float lastLink=floor((span+2.*size)/pitch);
        float nearest=floor((tip-along)/pitch+.5);
        vec4 paint=vec4(0.);
        float contact=0.;
        // Rear halves, open face links, then front halves make adjacent links
        // pass through one another rather than stacking opaque oval stamps.
        for(int pass=0;pass<3;++pass)for(int neighbor=-1;neighbor<=1;++neighbor) {
            float link=nearest+float(neighbor);
            if(link<0. || (forwards && link>lastLink))continue;
            float distanceAlong=tip-link*pitch;
            if(distanceAlong< -size || distanceAlong>span+size)continue;
            float u=clamp(distanceAlong/span,0.,1.);
            float sag=sin(u*fxPi)*slack;
            vec2 tangent=normalize(direction+normal*(cos(u*fxPi)*slack*fxPi/span));
            vec2 outward=vec2(-tangent.y,tangent.x);
            vec2 local=pixel-(start+direction*distanceAlong+normal*sag);
            vec2 q=vec2(dot(local,tangent),dot(local,outward));
            bool turned=mod(link,2.)>.5;
            if((pass==0 && !turned)||(pass==1 && turned)||(pass==2 && !turned))continue;
            float radius=turned?max(tube*.5,size*.035):size*.20;
            float straight=max(.1,size*.5-tube-radius);
            float sd=ring(q,straight,radius);
            float coverage=1.-smoothstep(tube-aa,tube+aa,abs(sd));
            if(pass==0 || pass==1)contact=max(contact,1.-smoothstep(tube+1.,tube+3.+aa,abs(ring(q-vec2(0.,1.7),straight,radius))));
            if(turned) {
                float front=coverage*smoothstep(-aa*.4,aa*.4,q.y);
                coverage=pass==0?(coverage-front)/max(1.-front,.00001):front;
            }
            if(coverage<=0.)continue;
            paint=over(paint,metalAt(q,straight,radius,tube,chain,link),coverage);
        }
        result.rgb*=1.-contact*.34;
        result=paint+result*(1.-paint.a);
    }
    fragColor=fxFinish(original,result);
}
