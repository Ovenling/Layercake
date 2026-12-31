// Alpha-only contours: transparent samples outside the capture close physical borders.
#include "source_filter.glsl"
float edgeAlpha(vec2 uv) {
    vec2 res=fxResolution(),halfPixel=.5/res;
    // Include the half-texel transition to transparent space at physical
    // capture borders. Clamping alone would extend opaque edge texels forever.
    vec2 coverage=clamp(uv*res+.5,0.,1.)*clamp((1.-uv)*res+.5,0.,1.);
    return texture(source,clamp(uv,halfPixel,1.-halfPixel)).a*coverage.x*coverage.y;
}
float edgeBoundary(vec2 uv,float width) {
    float low=edgeAlpha(uv),high=low;
    for(int i=0;i<8;++i) {
        float angle=float(i)*fxPi*.25;
        float coverage=edgeAlpha(uv+vec2(cos(angle),sin(angle))*width/fxResolution());
        low=min(low,coverage);high=max(high,coverage);
    }
    return high-low;
}
vec4 edgeOver(vec4 original,vec3 color,float coverage) {
    coverage=clamp(coverage,0.,1.);
    return fxPaint(color,coverage)+original*(1.-coverage);
}
