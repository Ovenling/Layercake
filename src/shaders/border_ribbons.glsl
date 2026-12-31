// Shared geometry for the new ribbon effects. The protected water contour
// finder supplies the same subpixel banks, including holes and thin strokes.
#include "water_edge.glsl"

float borderRibbonBody(float distance,float halfWidth,float aa) {
    return 1.-smoothstep(halfWidth-aa,halfWidth+aa,abs(distance));
}
float borderRoundBox(vec2 p,vec2 halfSize,float radius) {
    vec2 q=abs(p)-halfSize+radius;
    return length(max(q,vec2(0.)))+min(max(q.x,q.y),0.)-radius;
}
float borderStroke(float distance,float thickness,float aa) {
    return 1.-smoothstep(thickness-aa,thickness+aa,abs(distance));
}
float borderFill(float distance,float aa) {
    return 1.-smoothstep(-aa,aa,distance);
}
float borderWrap(float value,float period) {
    return mod(value+period*.5,period)-period*.5;
}

// Smooth, unnormalized alpha gradient for blending complete planar patterns.
// Never turn this into a per-fragment rotated texture coordinate: its zeroes
// and direction changes must only affect blend weights.
vec2 borderGradient(vec2 p,float radius) {
    vec2 gradient=vec2(0.);
    for(int i=0;i<16;++i) {
        float angle=(float(i)+.5)*fxPi*.125;
        vec2 direction=vec2(cos(angle),sin(angle));
        float alpha=edgeAlpha((p+direction*radius)/fxResolution())
            +.6*edgeAlpha((p+direction*radius*.55)/fxResolution());
        gradient-=direction*alpha;
    }
    return gradient*.16;
}

// Each ray/bin is fixed for the entire bill or character. Walk every falling
// alpha crossing: neighboring holes or stems can share the same search bin.
struct BorderPrintRay {
    vec2 base;
    vec2 normal;
    float begin;
    float stepSize;
    float threshold;
    float previous;
    int samples;
};
BorderPrintRay borderPrintRay(float along,vec2 normal,float bin,float span) {
    vec2 tangent=vec2(-normal.y,normal.x),base=tangent*along;
    float begin=bin*span,low=1.,high=0.;
    int samples=int(ceil(span));
    float stepSize=span/float(samples);
    for(int i=-1;i<=65;++i) {
        if(i>samples+1)break;
        float alpha=edgeAlpha((base+normal*(begin+float(i)*stepSize))/fxResolution());
        low=min(low,alpha);high=max(high,alpha);
    }
    float previous=edgeAlpha((base+normal*begin)/fxResolution());
    return BorderPrintRay(base,normal,begin,stepSize,(low+high)*.5,previous,
        high-low>.001?samples:0);
}
bool borderPrintNext(inout BorderPrintRay ray,int index,out vec2 anchor) {
    float end=ray.begin+float(index)*ray.stepSize;
    float alpha=edgeAlpha((ray.base+ray.normal*end)/fxResolution());
    bool crossing=ray.previous>=ray.threshold && alpha<ray.threshold;
    float at=end-ray.stepSize+ray.stepSize*(ray.previous-ray.threshold)/max(ray.previous-alpha,.00001);
    ray.previous=alpha;
    anchor=ray.base+ray.normal*at;
    return crossing;
}
float borderPrintAlignment(vec2 anchor,vec2 normal) {
    vec2 gradient=borderGradient(anchor,2.5);
    float magnitude=length(gradient);
    if(magnitude<.001)return 0.;
    return smoothstep(.91,.985,dot(gradient,normal)/magnitude);
}
float borderPrintWeight(vec2 anchor,vec2 normal,float halfExtent) {
    vec2 tangent=vec2(-normal.y,normal.x);
    // Confidence is constant for the complete primitive. Reject a print
    // spanning a sharp turn rather than stretching or folding its glyph.
    return min(borderPrintAlignment(anchor,normal),
        min(borderPrintAlignment(anchor-tangent*halfExtent,normal),
            borderPrintAlignment(anchor+tangent*halfExtent,normal)));
}
