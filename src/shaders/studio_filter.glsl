#include "kinetic_filter.glsl"
vec4 studioBlur(vec2 uv,float radius) {
    if(radius<=0.)return fxRead(uv);
    vec4 sum=fxRead(uv);
    for(int i=0;i<16;++i) {
        float angle=float(i)*2.39996323;
        vec2 offset=vec2(cos(angle),sin(angle))*sqrt((float(i)+.5)/16.)*radius/fxResolution();
        sum+=fxRead(uv+offset);
    }
    return sum/17.;
}
const uint studioGlyphRows[56]=uint[56](0u,0u,0u,0u,0u,4u,4u,0u,4u,4u,0u,4u,4u,0u,0u,0u,0u,31u,0u,0u,0u,0u,4u,4u,31u,4u,4u,0u,17u,10u,4u,4u,4u,10u,17u,4u,21u,14u,31u,14u,21u,4u,10u,31u,10u,10u,31u,10u,0u,14u,17u,23u,21u,23u,16u,14u);
const uint studioDigitMasks[10]=uint[10](63u,6u,91u,79u,102u,109u,125u,7u,127u,111u);
float studioGlyph(vec2 q,int glyph) {
    if(any(lessThan(q,vec2(0))) || any(greaterThanEqual(q,vec2(1))))return 0.;
    ivec2 pixel=ivec2(floor(q*vec2(5,7)));
    return float((studioGlyphRows[clamp(glyph,0,7)*7+pixel.y]>>uint(4-pixel.x))&1u);
}
