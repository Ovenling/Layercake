#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float width; float spacing; float bulb_size; float chase; float glow; float flicker;
    vec3 color; vec3 accent_color; float seed; float speed; float phase; float time_offset;
} ubuf;
#include "living_border.glsl"
#include "living_objects.glsl"

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    LivingBorder b=livingBorder(v_uv*fxResolution(),ubuf.width);
    if(b.band.strength<=.001) {
        fragColor=original*ubuf.layercake_opacity;return;
    }
    float radius=clamp(ubuf.bulb_size,2.,7.);
    float chase=clamp(ubuf.chase,0.,1.),glow=clamp(ubuf.glow,0.,1.);
    float flicker=clamp(ubuf.flicker,0.,1.);
    vec3 gold=clamp(ubuf.color,0.,1.),accent=clamp(ubuf.accent_color,0.,1.);
    float wire=borderStroke(b.band.distance+radius*.7,.48,b.aa*.8);
    vec4 paint=fxPaint(vec3(.13,.15,.16),wire*.56);
    LivingObjects objects=livingObjects(b.pixel);
    for(int visit=0;visit<livingObjectLimit();++visit) {
        LivingBorder item;float id,pitch,target;
        if(!livingNext(objects,b,item,id,pitch,target))break;
        float count=item.contour.perimeter/pitch;
        float chaseCount=max(1.,floor(count/6.+.5));
        float origin=livingRandom(item,0.,23.)*2.*fxPi;
        // Only the light sequence moves. A bulb keeps its socket, orientation,
        // and glass reflection at exactly the same contour slot at every time.
        vec2 q=livingLocal(item,b.pixel,target,radius*2.);
        float cycle=sin(id/count*chaseCount*2.*fxPi-item.clock*5.2+origin);
        float light=mix(1.,.12+.88*smoothstep(-.45,.82,cycle),chase);
        float fluctuation=.5+.5*sin(item.clock*(7.+livingRandom(item,id,29.)*5.)+livingRandom(item,id,31.)*2.*fxPi);
        light*=1.-flicker*.45*fluctuation*fluctuation;
        vec3 tint=mix(gold,accent,mod(id,2.));
        vec2 globe=q-vec2(0.,radius*.12);
        float distance=length(globe);
        float halo=exp(-dot(globe,globe)/(radius*radius*2.3))
            *(1.-smoothstep(radius*3.,radius*3.5,distance));
        paint=edgeOver(paint,tint,halo*glow*light*.34);

        vec2 base=q+vec2(0.,radius*.64);
        float socket=borderFill(borderRoundBox(base,vec2(radius*.52,radius*.43),radius*.17),b.aa);
        float socketRidge=.5+.5*cos(base.y*2.*fxPi/max(radius*.42,1.4));
        vec3 socketColor=vec3(.16,.17,.18)*(.7+.5*socketRidge);
        socketColor+=vec3(.14,.14,.12)*exp(-base.x*base.x/max(radius*.12,.6));
        paint=edgeOver(paint,socketColor,socket*.96);

        float body=borderFill(distance-radius,b.aa);
        vec2 normal=globe/radius;
        float z=sqrt(max(0.,1.-dot(normal,normal)));
        float shading=clamp(.52+.36*z-.15*normal.x-.2*normal.y,.12,1.);
        vec3 glass=tint*(.16+.74*light)*shading;
        float core=exp(-dot(globe,globe)/(radius*radius*.32))*light;
        glass=mix(glass,mix(tint,vec3(1.),.58),core*.7);
        float rim=borderStroke(distance-radius*.83,radius*.055,b.aa*.65);
        glass+=vec3(.11,.12,.13)*rim;
        vec2 glint=(globe-vec2(-.28,-.35)*radius)/vec2(.22,.30);
        float highlight=borderFill(length(glint)-radius,b.aa*2.5);
        glass=mix(glass,vec3(1.),highlight*(.43+.3*light));
        paint=edgeOver(paint,glass,body*.98);
    }
    fragColor=livingComposite(original,paint,b);
}
