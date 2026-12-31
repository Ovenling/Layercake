#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float reach; float width; float density; float center_x; float center_y; float dash; float taper;
    vec3 color; float seed; float speed; float phase; float time_offset;
} ubuf;
#include "border_atmosphere.glsl"

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0. || ubuf.density<=0. || original.a<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),p=v_uv*res;
    vec2 center=clamp(vec2(ubuf.center_x,ubuf.center_y),vec2(0.),vec2(1.))*res;
    vec2 delta=p-center;
    float radius=length(delta);
    if(radius<=.0001) {fragColor=original*ubuf.layercake_opacity;return;}
    float reach=clamp(ubuf.reach,8.,120.),width=clamp(ubuf.width,.5,4.);
    float density=clamp(ubuf.density,0.,1.),dash=clamp(ubuf.dash,0.,1.),taper=clamp(ubuf.taper,0.,1.);
    float clock=fxClock(),seed=clamp(ubuf.seed,0.,65535.);
    vec2 outward=delta/radius;
    float spacing=5.+(1.-density)*15.;
    float referenceRadius=max(length(max(center,res-center)),1.);
    // An integer lane count closes the circle exactly. Keys and distances
    // wrap together, so the two sides of the atan branch cut share their rays.
    float laneCount=max(8.,floor(2.*fxPi*referenceRadius/spacing+.5));
    float coordinate=fract(atan(outward.y,outward.x)/(2.*fxPi)+.5)*laneCount;
    float lane=floor(coordinate),nearest=referenceRadius*2.;
    // The neighboring lane centers include the closest ray across either
    // partition. Measuring arc distance here keeps width in actual pixels.
    for(int neighbor=-1;neighbor<=1;++neighbor) {
        float key=mod(lane+float(neighbor),laneCount);
        float random=backgroundHash(vec2(key,7.),seed+11.);
        float ray=key+.2+.6*random;
        float distance=mod(coordinate-ray+laneCount*.5,laneCount)-laneCount*.5;
        nearest=min(nearest,abs(distance)*(2.*fxPi/laneCount)*radius);
    }
    float stroke=atmosphereStroke(nearest,width*.5,.65);
    // A periodic, interpolated packet clock stays continuous when wide rays
    // overlap near the center. Positive time moves packets to smaller radii.
    float first=backgroundHash(vec2(lane,13.),seed+23.);
    float next=backgroundHash(vec2(mod(lane+1.,laneCount),13.),seed+23.);
    float random=mix(first,next,smoothstep(0.,1.,fract(coordinate)));
    float streak=fract(radius/max(16.,reach*.8)+clock*(1.3+random*.7)+random);
    float gate=smoothstep(.02,.14,streak)*(1.-smoothstep(.45,.94,streak));
    float pulse=.7+.3*sin(clock*4.1+random*2.*fxPi);
    float lines=stroke*mix(1.,gate,dash)*pulse;
    if(lines<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float sourceEdge=atmosphereRay(p,outward,reach,taper);
    // The angle is undefined only at the center; smoothly absorb the last
    // two pixels there without inventing an arbitrary preferred direction.
    float coverage=sourceEdge*lines*density*smoothstep(0.,2.,radius);
    fragColor=atmosphereLight(original,clamp(ubuf.color,0.,1.),coverage);
}
