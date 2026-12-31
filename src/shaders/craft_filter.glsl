#include "source_filter.glsl"
vec3 craftColor(vec2 uv,vec3 fallback) {
    vec4 sampled=fxRead(uv);
    return sampled.a>.000001?fxStraight(sampled):fallback;
}
vec2 craftDirection(float degrees) {
    float angle=radians(clamp(degrees,-3600.,3600.));
    return vec2(cos(angle),sin(angle));
}
// Source-derived light can occupy transparent padding. Clamp premultiplied RGB
// to its coverage, and keep existing source coverage even where no light lands.
vec4 craftEmit(vec4 original,vec3 emission) {
    emission=max(emission,vec3(0));
    float alpha=max(original.a,clamp(max(emission.r,max(emission.g,emission.b)),0.,1.));
    return vec4(min(original.rgb+emission,vec3(alpha)),alpha);
}
