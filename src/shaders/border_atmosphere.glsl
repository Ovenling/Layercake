// Shared geometry for atmospheric alpha-edge decorations. Inward light uses
// bounded one-pixel alpha traces; waterBand is reserved for short smooth rims.
#include "water_edge.glsl"

float atmosphereSegment(vec2 p,vec2 a,vec2 b) {
    vec2 ab=b-a;
    return length(p-a-ab*clamp(dot(p-a,ab)/max(dot(ab,ab),.000001),0.,1.));
}

float atmosphereStroke(float distance,float radius,float softness) {
    return 1.-smoothstep(max(0.,radius-softness),radius+softness,distance);
}

// Screen light into the existing premultiplied color. Apply amount to RGB
// directly so coverage, including partial alpha and holes, remains exact.
vec4 atmosphereLight(vec4 original,vec3 color,float coverage) {
    float blend=clamp(coverage,0.,1.)*clamp(ubuf.amount,0.,1.);
    vec3 light=(vec3(original.a)-original.rgb)*clamp(color,0.,1.)*blend;
    return vec4(original.rgb+light,original.a)*ubuf.layercake_opacity;
}

// Probe outward from each source pixel and integrate only falling alpha.
// The encountered border sends light back into the source, opposite outward.
// Alpha increases behind a hole cannot emit from the far side. Each
// interval is <= one pixel, including at the maximum 144-pixel reach, so a
// thin edge is not skipped by a coarse radial tap. The bound is independent
// of source dimensions and all transitions include physical capture edges.
float atmosphereRay(vec2 p,vec2 outward,float reach,float taper) {
    int samples=int(clamp(ceil(reach),1.,144.));
    float previous=edgeAlpha(p/fxResolution()),emission=0.;
    for(int i=1;i<=144;++i) {
        if(i>samples)break;
        float age=float(i)/float(samples);
        float alpha=edgeAlpha((p+outward*(age*reach))/fxResolution());
        float fade=pow(max(1.-age,0.),mix(.35,2.6,clamp(taper,0.,1.)));
        emission+=max(previous-alpha,0.)*fade;
        previous=alpha;
    }
    return min(emission,1.);
}
