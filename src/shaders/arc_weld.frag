#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float width; float sparks; float heat; float cooling; float seam;
    vec3 color; vec3 hot_color; float seed; float speed; float phase; float time_offset;
} ubuf;
#include "living_border.glsl"
#include "living_objects.glsl"

float weldingSegment(vec2 p,vec2 a,vec2 z) {
    vec2 span=z-a;
    return length(p-a-span*clamp(dot(p-a,span)/max(dot(span,span),.00001),0.,1.));
}

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    LivingBorder b=livingBorder(v_uv*fxResolution(),ubuf.width);
    if(b.band.strength<=.001) {
        fragColor=original*ubuf.layercake_opacity;return;
    }
    float sparks=clamp(ubuf.sparks,0.,1.),heat=clamp(ubuf.heat,0.,1.);
    float cooling=clamp(ubuf.cooling,0.,1.),seam=clamp(ubuf.seam,0.,1.);
    vec3 metal=clamp(ubuf.color,0.,1.),hot=clamp(ubuf.hot_color,0.,1.);
    vec4 paint=vec4(0.);
    if(b.contour.id!=contourInvalid && b.contour.perimeter>.01) {
        float pitch=livingPitch(b,160.);
        float travel=b.clock*42.+livingRandom(b,0.,3.)*pitch;
        float behind=mod(travel-b.contour.along,pitch);
        // Distance behind the moving torch is also the age of deposited metal.
        // A complete old bead remains after the thermal history has cooled away.
        float temperature=exp(-behind/(42.*mix(1.45,.23,cooling)))
            *(1.-smoothstep(pitch*.7,pitch*.96,behind));
        float ripplePitch=livingPitch(b,5.5);
        float ripple=.5+.5*cos((b.contour.along/ripplePitch+livingRandom(b,0.,7.))*2.*fxPi);
        float beadRadius=max(.8,b.halfWidth*.23)*(1.+.12*ripple);
        float bead=borderFill(abs(b.band.distance)-beadRadius,b.aa);
        float across=clamp(b.band.distance/beadRadius,-1.,1.);
        float rounded=sqrt(max(0.,1.-across*across));
        float ridge=pow(ripple,3.)*(.35+.65*rounded);
        vec3 steel=metal*(.48+.44*rounded+.3*ridge);
        steel=mix(steel,vec3(.95,.98,1.),pow(max(0.,rounded*.8-across*.42),9.)*.38);
        vec3 warm=mix(vec3(1.,.13,.025),hot,pow(temperature,.55));
        steel=mix(steel,warm,temperature*heat*.94);
        float thermalAlpha=clamp(temperature*heat*1.5,0.,1.);
        paint=fxPaint(warm,exp(-b.band.distance*b.band.distance/(8.+b.halfWidth*.9))
            *temperature*heat*.27);
        paint=edgeOver(paint,steel,bead*mix(seam*.96,.98,thermalAlpha));
    }

    float tick=floor(b.clock*10.);
    LivingObjects objects=livingObjects(b.pixel);
    for(int visit=0;visit<livingObjectLimit();++visit) {
        LivingBorder item;float id,pitch,target;
        if(!livingNext(objects,b,item,id,pitch,target))break;
        vec2 q=livingLocal(item,b.pixel,target,10.);
        float head=borderFill(length(q/vec2(1.25,1.))-max(1.1,b.halfWidth*.19),b.aa);
        float halo=exp(-dot(q,q)/(9.+b.halfWidth*1.1))*heat
            *(1.-smoothstep(20.,24.,length(q)));
        paint=edgeOver(paint,hot,halo*.44);
        paint=edgeOver(paint,mix(hot,vec3(1.),.8),head*(.35+.65*heat));
        if(sparks<=0.)continue;
        // Reconstruct short ballistic histories from their birth ticks. No
        // accumulated state or frame delta is needed for reverse seeking.
        for(int history=0;history<5;++history) {
            float born=(tick-float(history))/10.,age=item.clock-born;
            float birthTarget=target-age*42.;
            vec2 local=livingLocal(item,b.pixel,birthTarget,10.);
            for(int particle=0;particle<2;++particle) {
                float event=(tick-float(history))*2.+float(particle);
                float random=livingRandom(item,event+id*79.,13.);
                float lifetime=.27+.16*random;
                if(age>=lifetime)continue;
                vec2 velocity=vec2((random-.5)*34.,12.+18.*livingRandom(item,event+id*79.,19.));
                float previous=max(0.,age-.035);
                vec2 position=velocity*age-vec2(0.,32.*age*age);
                vec2 tail=velocity*previous-vec2(0.,32.*previous*previous);
                float ember=borderFill(weldingSegment(local,tail,position)-(.4+.25*random),b.aa*.72);
                float life=smoothstep(0.,.025,age)*(1.-smoothstep(lifetime*.5,lifetime,age));
                paint=edgeOver(paint,mix(vec3(1.,.29,.035),hot,life),ember*life*sparks);
            }
        }
    }
    fragColor=livingComposite(original,paint,b);
}
