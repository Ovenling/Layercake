#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float width; float grain; float erosion; float gust; float wind; float density;
    vec3 color; vec3 accent_color; float seed; float speed; float phase; float time_offset;
} ubuf;
#include "living_border.glsl"
#include "living_objects.glsl"

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 p=v_uv*fxResolution();
    LivingBorder b=livingBorder(p,ubuf.width);
    if(b.band.strength<=.001 || b.contour.id==contourInvalid || b.contour.perimeter<=.01) {
        fragColor=original*ubuf.layercake_opacity;return;
    }
    float grain=clamp(ubuf.grain,.75,3.),erosion=clamp(ubuf.erosion,0.,1.);
    float gust=clamp(ubuf.gust,0.,1.),wind=clamp(ubuf.wind,-24.,24.);
    float density=clamp(ubuf.density,0.,1.);
    vec3 sand=clamp(ubuf.color,0.,1.),lightSand=clamp(ubuf.accent_color,0.,1.);
    float pitch=livingPitch(b,max(5.,grain*4.2));
    float count=max(1.,floor(b.contour.perimeter/pitch+.5));
    float nearest=floor(b.contour.along/pitch+.5);
    float first=nearest-min(2.,floor((count-1.)*.5));
    float avalanche=0.;
    // Stable, overlapping patches shed at unrelated times. Each new episode
    // changes its path only while its visible envelope is exactly zero.
    for(int neighbor=0;neighbor<5;++neighbor) {
        if(float(neighbor)>=count)break;
        float id=mod(first+float(neighbor),count);
        float period=mix(1.7,3.9,livingRandom(b,id,2.));
        float cycle=b.clock/period+livingRandom(b,id,3.);
        float age=fract(cycle),episode=floor(cycle);
        float fall=smoothstep(.02,.19,age)*(1.-smoothstep(.52,.86,age));
        float along=borderWrap(b.contour.along-id*pitch,pitch*count);
        float sandPatch=exp(-along*along/max(pitch*pitch*.53,1.));
        avalanche+=sandPatch*fall*(.45+.55*livingRandom(b,id,episode+9.));
    }
    avalanche=min(avalanche,1.);
    float loopAngle=b.contour.along/b.contour.perimeter*2.*fxPi;
    // A periodic polar chart keeps the surface grain attached to its contour
    // under translation while joining the loop seam without a texture jump.
    float loopRadius=b.contour.perimeter/(2.*fxPi);
    vec2 grainChart=vec2(cos(loopAngle),sin(loopAngle))*(loopRadius+b.band.distance);
    float textureGrain=backgroundNoise(grainChart/max(grain,1.3)*.8,b.seed+31.);
    float dune=backgroundNoise(vec2(cos(loopAngle),sin(loopAngle))*3.1,b.seed+37.);
    float bank=b.halfWidth*(.27+.11*dune)*(.45+.55*density);
    float deposit=-b.halfWidth*.10+avalanche*erosion*b.halfWidth*.11;
    float ridge=abs(b.band.distance-deposit)-bank*(1.-erosion*avalanche*.42);
    float surface=borderFill(ridge+(textureGrain-.5)*grain*.70,b.aa)*density;
    float topLight=clamp(.48-.32*b.band.distance/max(bank,1.)+.35*textureGrain,0.,1.);
    vec3 sandColor=mix(sand*.76,lightSand,topLight*.53);
    vec4 paint=fxPaint(sandColor,surface*.94);

    LivingObjects it=livingObjects(b.pixel);
    for(int visit=0;visit<livingObjectLimit();++visit) {
        LivingBorder item;float id,itemPitch,target;
        if(!livingNext(it,b,item,id,itemPitch,target))break;
        float particleCount=max(1.,floor(item.contour.perimeter/itemPitch+.5));
        for(int layer=0;layer<2;++layer) {
            float particle=id+float(layer)*particleCount;
            float period=mix(1.6,4.,livingRandom(item,particle,41.));
            float cycle=item.clock/period+livingRandom(item,particle,43.);
            float age=fract(cycle),episode=floor(cycle);
            float eventSeed=episode*7.;
            float radius=min(grain*mix(.46,.83,livingRandom(item,particle,47.)),item.halfWidth*.20);
            float ease=age*age*(3.-2.*age);
            float puff=gust*(.25+.75*livingRandom(item,particle,eventSeed+51.));
            float drift=wind*.20*ease*(.35+.65*puff);
            drift+=erosion*(livingRandom(item,particle,eventSeed+53.)-.5)*itemPitch*.38*ease;
            vec2 q=livingLocal(item,p,target+drift,grain*2.);
            float reach=max(0.,item.halfWidth-radius-1.2);
            float outward=-item.halfWidth*.18+ease*reach*(.40+.55*puff);
            outward+=sin(age*fxPi)*(livingRandom(item,particle,59.)-.5)*grain;
            float stagger=(livingRandom(item,particle,61.)-.5)*itemPitch*.58;
            float distance=length(q-vec2(stagger,outward))-radius;
            float fade=smoothstep(.01,.14,age)*(1.-smoothstep(.64,.98,age));
            float present=smoothstep(livingRandom(item,particle,67.)-.14,
                livingRandom(item,particle,67.)+.14,density)*density;
            float alpha=borderFill(distance,item.aa)*fade*present*(.18+.82*erosion);
            vec3 tint=mix(sand,lightSand,livingRandom(item,particle,71.)*.85);
            paint=edgeOver(paint,tint,alpha);
        }
    }
    fragColor=livingComposite(original,paint,b);
}
