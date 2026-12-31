#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float width; float roughness; float wobble;
    vec3 color; float seed; float speed; float phase; float time_offset;
} ubuf;
#include "water_edge.glsl"

// Visit actual texel contour segments, rather than sparse radial probes: a
// wide outline must also reach one-pixel details between sampling directions.
// The low alpha threshold follows the outer support of antialiased artwork.
float markerDistance(vec2 pixel,float reach) {
    vec2 grid=floor(pixel-.5)+.5,fractional=pixel-grid;
    float bestSquared=(reach+1.5)*(reach+1.5);
    vec2 nearest=vec2(reach+1.5,0.);
    int rings=int(ceil(reach+1.5))+1;
    for(int ring=1;ring<=64;++ring) {
        if(ring>rings || float(ring)-1.-max(fractional.x,fractional.y)>sqrt(bestSquared))break;
        float r=float(ring);
        for(int side=0;side<4;++side)for(int index=0;index<128;++index) {
            if(index>=ring*2)break;
            if(side>=2 && (index==0 || index==ring*2-1))continue;
            float step=float(index)-r;
            vec2 offset=side==0?vec2(step,-r):side==1?vec2(step,r-1.):
                side==2?vec2(-r,step):vec2(r-1.,step);
            waterCell(pixel,grid+offset,1./510.,bestSquared,nearest);
        }
    }
    return sqrt(bestSquared);
}

void main() {
    vec4 original=texture(source,v_uv);
    // The marker starts outside all source coverage, even for faint or
    // antialiased pixels. Preserve their original color and alpha exactly.
    if(ubuf.amount<=0. || original.a>0.) {
        fragColor=original*ubuf.layercake_opacity;
        return;
    }
    vec2 pixel=v_uv*fxResolution();
    float width=clamp(ubuf.width,1.,48.);
    float roughness=clamp(ubuf.roughness,0.,1.);
    float wobble=clamp(ubuf.wobble,0.,1.),seed=clamp(ubuf.seed,0.,65535.);
    float epoch=floor(fxClock()*8.);
    vec2 redraw=(vec2(backgroundHash(vec2(epoch,0.),seed+31.),
        backgroundHash(vec2(epoch,1.),seed+37.))*2.-1.)*wobble*2.;
    float broad=backgroundNoise(pixel/max(18.,width*2.4)+redraw,seed+41.)*2.-1.;
    float fine=backgroundNoise(pixel/max(5.,width*.4)+redraw*.7,seed+47.)*2.-1.;
    float outerWidth=width*(1.+roughness*(broad*.22+fine*.06));
    float distance=markerDistance(pixel,outerWidth);
    float aa=clamp(.65*fwidth(distance),.65,1.1);
    float coverage=1.-smoothstep(outerWidth-aa,outerWidth+aa,distance);
    // One opaque color throughout the band; only its outer edge is antialiased.
    fragColor=fxFinish(original,fxPaint(clamp(ubuf.color,0.,1.),coverage));
}
