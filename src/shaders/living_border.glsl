// Stable frames for decorations on closed opacity contours. Materials share
// the same subpixel distance and periodic cubic trajectory as the accepted
// water ribbon and moving currency, including holes and physical borders.
#include "border_ribbons.glsl"
#include "contour_print.glsl"
#include "money_path.glsl"

struct LivingBorder {
    vec2 pixel;
    WaterEdgeBand band;
    PrintContour contour;
    float halfWidth;
    float aa;
    float clock;
    float seed;
    vec4 objectPose;
    float objectTarget;
    bool cachedPose;
};

// Raw-alpha thresholding can overlook a faint component when an opaque one
// enters its search neighborhood. The contour map already normalizes local
// coverage consistently, so use its actual segments for the final distance.
PrintContour livingNearest(vec2 p,float radius,out vec2 nearest,out vec2 outward) {
    ivec2 grid=ivec2(floor(p+.5)),extent=textureSize(contourLinks,0);
    uint best=contourInvalid;float bestSquared=radius*radius,offset=0.;
    nearest=p+vec2(radius,0.);outward=vec2(1.,0.);
    for(int ring=0;ring<=16;++ring) {
        if(float(ring)-1.5>sqrt(bestSquared))break;
        for(int y=-ring;y<=ring;++y)for(int x=-ring;x<=ring;++x) {
            if(max(abs(x),abs(y))!=ring)continue;
            ivec2 cell=grid+ivec2(x,y);
            vec2 delta=max(abs(vec2(cell)-p)-.5,vec2(0.));
            if(dot(delta,delta)>bestSquared)continue;
            for(int triangle=0;triangle<2;++triangle) {
                ivec2 at=ivec2(cell.x*2+triangle,cell.y);
                if(any(lessThan(at,ivec2(0))) || any(greaterThanEqual(at,extent)))continue;
                uvec4 link=texelFetch(contourLinks,at,0);
                if(link.w!=1u)continue;
                vec4 segment=texelFetch(contourGeometry,at,0);
                vec2 tangent=segment.zw-segment.xy;
                float t=clamp(dot(p-segment.xy,tangent)/max(dot(tangent,tangent),1e-10),0.,1.);
                vec2 point=segment.xy+t*tangent;
                float squared=dot(point-p,point-p);
                uint candidate=uint(at.y)*uint(extent.x)+uint(at.x);
                // At a corner's medial axis two perpendicular segments are
                // equally near. UV roundoff after translation must not switch
                // their arc coordinates, phases, and material noise at random.
                const float tieTolerance=.001;
                if(squared<bestSquared-tieTolerance ||
                    (abs(squared-bestSquared)<=tieTolerance && candidate<best)) {
                    bestSquared=squared;nearest=point;
                    outward=normalize(vec2(tangent.y,-tangent.x)+vec2(1e-10,0.));
                    best=candidate;
                    offset=t*uintBitsToFloat(link.z);
                }
            }
        }
    }
    if(best==contourInvalid)return PrintContour(best,0.,0.,0.);
    uvec4 rank=contourRank(best),root=contourLink(rank.z);
    float perimeter=uintBitsToFloat(root.z)+uintBitsToFloat(contourRank(root.x).w);
    float along=mod(perimeter-uintBitsToFloat(rank.w)+offset,max(perimeter,.00001));
    return PrintContour(best,offset,along,perimeter);
}

LivingBorder livingBorder(vec2 p,float width) {
    float halfWidth=clamp(width,4.,28.)*.5;
    WaterEdgeBand band=waterBand(p,halfWidth+2.);
    // Object coverage depends on the pixel footprint, not on which source
    // edge is nearest. A second nearby outline must not change an existing
    // bead/link's antialiasing at the distance field's medial axis.
    float aa=clamp(.65*max(length(dFdx(p)),length(dFdy(p))),.65,1.2);
    PrintContour contour=PrintContour(contourInvalid,0.,0.,0.);
    if(band.strength>.001) {
        vec2 nearest,outward;
        contour=livingNearest(p,halfWidth+2.,nearest,outward);
        if(contour.id!=contourInvalid) {
            vec2 delta=p-nearest;float distance=length(delta);
            float side=dot(delta,outward)>=0.?1.:-1.;
            band.distance=distance*side;
            band.normal=distance>.001?delta*side/distance:outward;
        }
    }
    return LivingBorder(p,band,contour,halfWidth,aa,fxClock(),clamp(ubuf.seed,0.,65535.),vec4(0.),0.,false);
}

float livingCoverage(LivingBorder b) {
    return borderRibbonBody(b.band.distance,b.halfWidth,b.aa)*b.band.strength;
}

vec4 livingPose(LivingBorder b,float target,float size) {
    if(b.cachedPose && abs(borderWrap(target-b.objectTarget,b.contour.perimeter))<.0001)
        return b.objectPose;
    return moneyPose(b.contour,target,size);
}

vec2 livingLocal(LivingBorder b,vec2 p,float target,float size) {
    vec4 pose=livingPose(b,target,size);
    vec2 delta=p-pose.xy;
    // Contour links keep opaque pixels to their right in screen coordinates;
    // the opposite normal points out, including into transparent holes.
    return vec2(dot(delta,pose.zw),dot(delta,vec2(pose.w,-pose.z)));
}

float livingPitch(LivingBorder b,float desired) {
    return b.contour.perimeter/max(1.,floor(b.contour.perimeter/max(desired,1.)+.5));
}

float livingRandom(LivingBorder b,float id,float salt) {
    // Raster addresses change when artwork moves inside a capture. Persistent
    // slot/seed identity must not depend on that address or on render order.
    return backgroundHash(vec2(id,salt),b.seed);
}

vec4 livingComposite(vec4 original,vec4 paint,LivingBorder b) {
    paint*=livingCoverage(b);
    return fxFinish(original,paint+original*(1.-clamp(paint.a,0.,1.)));
}
