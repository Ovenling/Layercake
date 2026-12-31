#include "worlds_filter.glsl"

// Saturated, smooth color progression shared by the abstract treatments.
vec3 aicolorPalette(float turns) {
    return .08+.92*(.5+.5*cos(2.*fxPi*(turns+vec3(0.,.34,.67))));
}

vec3 aicolorTint(vec3 sourceColor,vec3 tint) {
    float tone=dot(sourceColor,vec3(.2126,.7152,.0722));
    return tint*(.2+.8*sqrt(max(tone,0.)))+sourceColor*.14;
}

// A directed network node. Positions stay inside their logical neighborhood.
vec2 aicolorNode(vec2 id,float seed) {
    return id+.5+.4*(vec2(backgroundHash(id,seed),
        backgroundHash(id+vec2(19,47),seed))-.5);
}
