#include "craft_filter.glsl"
vec2 kineticGradient(vec2 uv,float detail) {
    vec2 stepSize=vec2(detail)/fxResolution();
    vec3 weights=vec3(.2126,.7152,.0722);
    return vec2(dot(fxRead(uv+vec2(stepSize.x,0)).rgb-fxRead(uv-vec2(stepSize.x,0)).rgb,weights),
        dot(fxRead(uv+vec2(0,stepSize.y)).rgb-fxRead(uv-vec2(0,stepSize.y)).rgb,weights));
}
vec4 kineticOver(vec4 front,vec4 back) {return front+back*(1.-front.a);}
