#include "kinetic_filter.glsl"

// Pick a single source texel, avoiding an interpolated color at a sharp edge.
// The search is anchored to the piece, never to the current fragment.
vec3 surfaceDye(vec2 center, vec2 stepX, vec2 stepY, vec4 original) {
    ivec2 bounds = textureSize(source, 0);
    vec2 toTexel = vec2(bounds) / fxResolution();
    ivec2 site = clamp(ivec2(floor(center * toTexel)), ivec2(0), bounds - 1);
    vec4 dye = texelFetch(source, site, 0);
    if (dye.a > 0.0) return fxStraight(dye);

    // A cutout or glyph may not cover the center. Prefer the most opaque
    // of eight fixed alternatives, keeping the original alpha separately.
    for (int y = -1; y <= 1; ++y) for (int x = -1; x <= 1; ++x) {
        if (x == 0 && y == 0) continue;
        vec2 point = center + float(x) * stepX + float(y) * stepY;
        ivec2 tap = clamp(ivec2(floor(point * toTexel)), ivec2(0), bounds - 1);
        vec4 candidate = texelFetch(source, tap, 0);
        if (candidate.a > dye.a) dye = candidate;
    }
    // Preserve hairlines that slip between all nine samples.
    return fxStraight(dye.a > 0.0 ? dye : original);
}

// Keep the cell sites fixed while the light moves. The gap to the second
// nearest site vanishes on a shared ridge, including at three-way corners.
void surfaceCell(vec2 p, float seed, out vec2 center, out float gap) {
    float nearest=8., second=8.;
    center=vec2(0.);
    for(int y=-1;y<=1;++y) for(int x=-1;x<=1;++x) {
        vec2 cell=floor(p)+vec2(x,y);
        vec2 jitter=vec2(backgroundHash(cell,seed),backgroundHash(cell,seed+1.));
        vec2 site=cell+.5+(jitter-.5)*.58;
        float d=dot(site-p,site-p);
        second=min(second,max(nearest,d));
        if(d<nearest) {
            nearest=d;
            center=site;
        }
    }
    gap=sqrt(second)-sqrt(nearest);
}
