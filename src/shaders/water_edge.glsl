// Subpixel contour distances for the water ribbon. Searching actual contour
// segments keeps the bank smooth where a radial probe changes direction.
#include "edge_filter.glsl"

struct WaterEdgeBand {
    vec2 normal;
    float distance;
    float strength;
};

void waterNearestSegment(vec2 a,vec2 b,inout float bestSquared,inout vec2 nearest) {
    vec2 ab=b-a;
    vec2 point=a+ab*clamp(-dot(a,ab)/max(dot(ab,ab),.000001),0.,1.);
    float squared=dot(point,point);
    if(squared<bestSquared) {bestSquared=squared;nearest=point;}
}

void waterTriangle(vec2 a,vec2 b,vec2 c,float va,float vb,float vc,float threshold,
    inout float bestSquared,inout vec2 nearest) {
    bool sa=va>=threshold,sb=vb>=threshold,sc=vc>=threshold;
    if(sa==sb && sb==sc)return;
    vec2 first,second;
    if(sa==sb) {
        first=mix(a,c,clamp((threshold-va)/(vc-va),0.,1.));
        second=mix(b,c,clamp((threshold-vb)/(vc-vb),0.,1.));
    } else if(sb==sc) {
        first=mix(b,a,clamp((threshold-vb)/(va-vb),0.,1.));
        second=mix(c,a,clamp((threshold-vc)/(va-vc),0.,1.));
    } else {
        first=mix(a,b,clamp((threshold-va)/(vb-va),0.,1.));
        second=mix(c,b,clamp((threshold-vc)/(vb-vc),0.,1.));
    }
    waterNearestSegment(first,second,bestSquared,nearest);
}

void waterCell(vec2 pixel,vec2 cell,float threshold,inout float bestSquared,inout vec2 nearest) {
    vec2 a=cell-pixel,b=a+vec2(1.,0.),c=a+vec2(1.,1.),d=a+vec2(0.,1.);
    vec2 closest=clamp(vec2(0.),a,c);
    if(dot(closest,closest)>=bestSquared)return;
    vec2 res=fxResolution();
    float va=edgeAlpha(cell/res),vb=edgeAlpha((cell+vec2(1.,0.))/res);
    float vc=edgeAlpha((cell+vec2(1.,1.))/res),vd=edgeAlpha((cell+vec2(0.,1.))/res);
    if(min(min(va,vb),min(vc,vd))>=threshold || max(max(va,vb),max(vc,vd))<threshold)return;
    // Piecewise-linear triangles include every crossing in the texel cell,
    // including thin strokes and saddle cases, without snapping to texels.
    waterTriangle(a,b,c,va,vb,vc,threshold,bestSquared,nearest);
    waterTriangle(a,c,d,va,vc,vd,threshold,bestSquared,nearest);
}

WaterEdgeBand waterBand(vec2 p,float radius) {
    vec2 grid=floor(p-.5)+.5;
    float center=edgeAlpha(p/fxResolution()),low=center,high=center;
    // Inspect the complete local texel neighbourhood, not a sparse set of
    // rays: dots, small holes and stroke endpoints can sit between rays.
    // The extra texel covers interpolation at the search-radius boundary.
    int reach=int(ceil(radius+1.));
    for(int y=-reach;y<=reach;++y) {
        for(int x=-reach;x<=reach;++x) {
            vec2 point=grid+vec2(float(x),float(y)),delta=point-p;
            if(dot(delta,delta)>(radius+1.)*(radius+1.))continue;
            float alpha=edgeAlpha(point/fxResolution());
            low=min(low,alpha);high=max(high,alpha);
            if(high-low>=.9999)break;
        }
        if(high-low>=.9999)break;
    }
    float strength=high-low;
    if(strength<=.001)return WaterEdgeBand(vec2(0.,-1.),radius,0.);
    float threshold=(low+high)*.5,bestSquared=radius*radius;
    vec2 nearest=vec2(radius,0.);
    vec2 fractional=p-grid;
    // Visit cells from near to far, pruning against the best Euclidean
    // distance. Width clamps keep the entire search inside sixteen pixels.
    for(int ring=1;ring<=16;++ring) {
        if(float(ring)-1.-max(fractional.x,fractional.y)>sqrt(bestSquared))break;
        float r=float(ring);
        for(int side=0;side<4;++side)for(int index=0;index<32;++index) {
            if(index>=ring*2)break;
            if(side>=2 && (index==0 || index==ring*2-1))continue;
            float step=float(index)-r;
            vec2 offset=side==0?vec2(step,-r):side==1?vec2(step,r-1.):
                side==2?vec2(-r,step):vec2(r-1.,step);
            waterCell(p,grid+offset,threshold,bestSquared,nearest);
        }
    }
    float distance=sqrt(bestSquared),sign=center>=threshold?-1.:1.;
    vec2 normal;
    if(distance>.001)normal=-sign*nearest/distance;
    else {
        vec2 res=fxResolution();
        vec2 gradient=vec2(edgeAlpha((p-vec2(1.,0.))/res)-edgeAlpha((p+vec2(1.,0.))/res),
            edgeAlpha((p-vec2(0.,1.))/res)-edgeAlpha((p+vec2(0.,1.))/res));
        normal=length(gradient)>.00001?normalize(gradient):vec2(0.,-1.);
    }
    return WaterEdgeBand(normal,sign*distance,strength);
}
