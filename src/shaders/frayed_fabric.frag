#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float width; float strand_length; float density; float wind; float gust; float thickness;
    vec3 color; vec3 accent_color; float seed; float speed; float phase; float time_offset;
} ubuf;
#include "living_border.glsl"
#include "living_objects.glsl"

vec2 fabricPoint(float t,float reach,float lean,float bend,float curl,
    float flutter,float wave,float bunch) {
    float t2=t*t,t3=t2*t;
    float x=reach*(lean*t+bend*t2+curl*sin(t*fxPi)*t);
    x+=reach*flutter*.055*sin(t*10.4+wave)*t2+bunch*t3;
    float y=reach*(t-.13*abs(bend)*t3);
    y+=reach*flutter*.045*sin(t*7.1+wave*.73)*t2;
    return vec2(x,y);
}

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    LivingBorder b=livingBorder(v_uv*fxResolution(),ubuf.width);
    if(b.band.strength<=.001 || b.contour.id==contourInvalid || b.contour.perimeter<=.01) {
        fragColor=original*ubuf.layercake_opacity;return;
    }
    float reachControl=clamp(ubuf.strand_length,3.,14.),density=clamp(ubuf.density,0.,1.);
    float wind=clamp(ubuf.wind,-2.,2.),gust=clamp(ubuf.gust,0.,1.);
    float thickness=clamp(ubuf.thickness,.4,2.);
    vec3 yarn=clamp(ubuf.color,0.,1.),shadowYarn=clamp(ubuf.accent_color,0.,1.);
    // Closed weave coordinates join at the contour seam. Fine warp marks
    // cross two low-contrast weft threads just inside the original edge.
    float weaveCount=max(2.,floor(b.contour.perimeter/3.+.5));
    float weavePhase=b.contour.along/b.contour.perimeter*weaveCount*2.*fxPi;
    float warp=pow(max(0.,cos(weavePhase+b.band.distance*.8)),5.);
    float backing=borderFill(abs(b.band.distance+.9)-.85,b.aa);
    float weft=max(borderStroke(b.band.distance+.3,.18,b.aa),
        borderStroke(b.band.distance+1.45,.22,b.aa));
    float woven=backing*(.16+.19*warp)+weft*.24;
    vec4 paint=fxPaint(mix(shadowYarn,yarn,.40+.24*warp),woven);
    LivingObjects objects=livingObjects(b.pixel);
    for(int visit=0;visit<livingObjectLimit();++visit) {
        LivingBorder item;float id,pitch,target;
        if(!livingNext(objects,b,item,id,pitch,target))break;
        vec2 local=livingLocal(item,b.pixel,target,6.);
        // Neighboring strands share only the passing gust's broad envelope.
        // Their phase, stiffness and length stay independent, so loose tips
        // gather into small bunches and then relax instead of forming a comb.
        float group=floor(id/3.);
        float groupPhase=livingRandom(item,group,71.)*2.*fxPi;
        float gustEnvelope=smoothstep(.16,.92,.5+.5*sin(item.clock*
            mix(.58,.94,livingRandom(item,group,73.))+groupPhase));
        for(int strand=0;strand<2;++strand) {
            float key=id*2.+float(strand);
            if(strand==1 && livingRandom(item,key,5.)>.10+.40*density)continue;
            float phase=livingRandom(item,key,11.)*2.*fxPi;
            float lengthVariation=livingRandom(item,key,17.);
            float rootY=-min(1.5,b.halfWidth*.25)*mix(.45,1.,livingRandom(item,key,19.));
            float radius=min(thickness*.5*mix(.72,1.12,livingRandom(item,key,41.)),b.halfWidth*.30);
            float reach=min(reachControl*mix(.34,1.,pow(lengthVariation,.7)),
                max(.9,(b.halfWidth-rootY-radius*.4-b.aa)/1.06));
            if(strand==1)reach*=.67;
            float rootX=(livingRandom(item,key,23.)-.5)*pitch*.64;
            vec2 q=local-vec2(rootX,rootY);
            if(abs(q.x)>reach*1.15+pitch+thickness+b.aa ||
                q.y< -thickness-b.aa || q.y>reach*1.06+thickness+b.aa)continue;
            float rate=mix(1.35,2.65,livingRandom(item,key,29.));
            float flutter=gust*(.20+.80*gustEnvelope)+abs(wind)*.12;
            float wave=item.clock*rate+phase;
            float push=gust*gustEnvelope*(.55*sin(wave)+.25*sin(wave*1.79+phase));
            float lean=(livingRandom(item,key,31.)-.5)*.32;
            float bend=wind*.21+push*.31;
            float curl=(livingRandom(item,key,37.)-.5)*.55;
            float bunch=(1.-mod(id,3.))*pitch*gust*gustEnvelope*.52;
            bunch+=(livingRandom(item,group,79.)-.5)*pitch*gust*gustEnvelope*.30;
            float distance=1e10,closestT=0.;
            vec2 previous=vec2(0.);
            for(int segment=0;segment<8;++segment) {
                float start=float(segment)/8.,end=float(segment+1)/8.;
                vec2 next=fabricPoint(end,reach,lean,bend,curl,flutter,wave,bunch);
                vec2 ab=next-previous;
                float fraction=clamp(dot(q-previous,ab)/max(dot(ab,ab),.00001),0.,1.);
                float t=mix(start,end,fraction);
                float tube=radius*mix(1.,.36,t*t);
                float candidate=length(q-mix(previous,next,fraction))-tube;
                if(candidate<distance) {distance=candidate;closestT=t;}
                previous=next;
            }
            float fiber=borderFill(distance,b.aa)*mix(.78,.98,livingRandom(item,key,43.));
            float tone=livingRandom(item,key,47.);
            vec3 tint=mix(shadowYarn,yarn,.52+.45*tone);
            tint*=.83+.17*smoothstep(0.,.65,closestT);
            paint=edgeOver(paint,tint,fiber);
        }
    }
    fragColor=livingComposite(original,paint,b);
}
