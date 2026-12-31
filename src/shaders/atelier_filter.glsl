#include "kinetic_filter.glsl"
// Fixed nine-sample cell footprint: average premultiplied source before tone lookup.
vec4 atelierCell(vec2 center,vec2 span) {
    vec4 sum=vec4(0);
    for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x)
        sum+=fxRead(center+vec2(x,y)*span*.28);
    return sum/9.;
}
float atelierSegment(vec2 p,vec2 a,vec2 b) {
    vec2 edge=b-a;
    return length(p-a-edge*clamp(dot(p-a,edge)/max(dot(edge,edge),.000001),0.,1.));
}
vec3 atelierLight(float turns) {
    float angle=turns*2.*fxPi;
    return normalize(vec3(cos(angle)*.65,sin(angle)*.65,1.));
}
