// Shared sampling for filters of captured artwork. All colors are premultiplied.
#include "background_noise.glsl"
const float fxPi=3.141592653589793;
vec2 fxResolution() {return max(ubuf.layercake_resolution,vec2(1));}
vec4 fxRead(vec2 uv) {
    vec2 halfPixel=.5/fxResolution();
    float inside=step(0.,uv.x)*step(uv.x,1.)*step(0.,uv.y)*step(uv.y,1.);
    return texture(source,clamp(uv,halfPixel,1.-halfPixel))*inside;
}
vec3 fxStraight(vec4 c) {return c.rgb/max(c.a,.000001);}
float fxLuma(vec4 c) {return dot(fxStraight(c),vec3(.2126,.7152,.0722));}
#ifndef LAYERCAKE_PROGRESS_ONLY
float fxClock() {
    return clamp(ubuf.phase,-10000.,10000.)+
        (ubuf.layercake_time+clamp(ubuf.time_offset,-100000.,100000.))*clamp(ubuf.speed,-100.,100.);
}
#endif
vec2 fxRotate(vec2 p,float angle) {
    float c=cos(angle),s=sin(angle);return vec2(c*p.x-s*p.y,s*p.x+c*p.y);
}
vec4 fxPaint(vec3 color,float alpha) {return vec4(clamp(color,0.,1.)*alpha,alpha);}
vec4 fxFinish(vec4 original,vec4 result) {
    return mix(original,result,clamp(ubuf.amount,0.,1.))*ubuf.layercake_opacity;
}
// Dispersion follows the central sample's coverage. Missing side samples fall
// back to its color, so a transparent border cannot introduce a black fringe.
vec4 fxRefract(vec2 pixelOffset,float dispersion) {
    vec2 offset=pixelOffset/fxResolution();
    vec4 middle=fxRead(v_uv+offset);
    if(dispersion<=0.)return middle;
    vec4 red=fxRead(v_uv+offset*(1.+dispersion*.35));
    vec4 blue=fxRead(v_uv+offset*(1.-dispersion*.35));
    vec3 color=fxStraight(middle);
    if(red.a>.000001)color.r=fxStraight(red).r;
    if(blue.a>.000001)color.b=fxStraight(blue).b;
    return fxPaint(color,middle.a);
}
