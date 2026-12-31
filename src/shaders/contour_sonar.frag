#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float width; float spacing; float thickness; float fade; float glow;
    vec3 color; vec3 accent_color; float seed; float speed; float phase; float time_offset;
} ubuf;
#include "living_border.glsl"

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    LivingBorder b=livingBorder(v_uv*fxResolution(),ubuf.width);
    if(original.a<=0. || b.band.strength<=.001 || b.contour.id==contourInvalid || b.contour.perimeter<=.01) {
        fragColor=original*ubuf.layercake_opacity;return;
    }
    float inward=-b.band.distance;
    if(inward<=0. || inward>=b.halfWidth) {fragColor=original*ubuf.layercake_opacity;return;}
    float spacing=clamp(ubuf.spacing,3.,16.),thickness=clamp(ubuf.thickness,.5,3.);
    float fade=clamp(ubuf.fade,0.,1.),glow=clamp(ubuf.glow,0.,1.);
    float offset=livingRandom(b,0.,47.)*spacing;
    float distance=abs(borderWrap(inward-b.clock*12.-offset,spacing));
    float wave=borderFill(distance-thickness*.5,b.aa*.8);
    float halo=exp(-distance*distance/max(1.5,thickness*thickness*2.))*glow*.44;
    float envelope=smoothstep(0.,max(.8,b.aa),inward)
        *(1.-smoothstep(max(0.,b.halfWidth-1.5),b.halfWidth,inward))
        *exp(-inward*fade*.13);
    float coverage=clamp((wave*.88+halo)*envelope*b.band.strength,0.,1.);
    vec3 tint=mix(clamp(ubuf.color,0.,1.),clamp(ubuf.accent_color,0.,1.),wave*.67);
    vec3 mixed=mix(fxStraight(original),tint,coverage);
    // The sonar changes color only: source alpha survives both the wave train
    // and the common amount/opacity interpolation exactly, including holes.
    fragColor=fxFinish(original,fxPaint(mixed,original.a));
}
