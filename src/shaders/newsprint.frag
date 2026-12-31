#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float size; float registration; float contrast;
    vec3 ink_color; vec3 accent_color;
    float speed; float phase; float time_offset;
} ubuf;
#include "kinetic_filter.glsl"

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(), pixel=v_uv*res;
    float size=clamp(ubuf.size,4.,48.);
    float aa=.65/size;
    float t=fxClock()*2.*fxPi;
    vec2 shift=vec2(cos(t),sin(t))*clamp(ubuf.registration,0.,24.);
    float contrast=clamp(ubuf.contrast,.2,3.);

    // The moving spot-color plate uses a diagonal line screen. Warm tones
    // receive more of this ink and less of the darker key plate below.
    vec3 spot=craftColor(v_uv-shift/res,fxStraight(original));
    float warm=spot.r-.5*(spot.g+spot.b);
    float density=clamp((.5-spot.b)*contrast*.65+.36+.46*warm,0.,1.);
    float line=dot(pixel-shift,vec2(.5,.8660254))/size;
    float stripes=1.-smoothstep(.5*density-aa,.5*density+aa,abs(fract(line)-.5));

    vec2 grid=fxRotate(pixel,-.25*fxPi)/size;
    vec2 center=fxRotate((floor(grid)+.5)*size,.25*fxPi);
    vec3 key=craftColor(center/res,fxStraight(original));
    float tone=dot(key,vec3(.43,.50,.07));
    float ink=clamp(.5+(.5-tone)*contrast,0.,1.);
    float radius=.58*sqrt(ink)+.12*ink*ink*ink;
    float dots=1.-smoothstep(radius-aa,radius+aa,length(fract(grid)-.5));
    vec3 paper=vec3(1.,.96,.83);
    vec3 underprint=mix(paper,clamp(ubuf.accent_color,0.,1.),stripes);
    vec3 color=mix(underprint,clamp(ubuf.ink_color,0.,1.),dots);
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
