// A print belongs to a closed contour, never to a screen-space edge chart.
// Integer links and ranks are produced from the same captured source alpha.
layout(binding=2) uniform sampler2D contourGeometry;
layout(binding=3) uniform usampler2D contourLinks;
layout(binding=4) uniform usampler2D contourRanks;
const uint contourInvalid=0xffffffffu;
ivec2 contourAddress(uint id) {
    uint width=uint(textureSize(contourLinks,0).x);
    return ivec2(id%width,id/width);
}
uvec4 contourLink(uint id) {return texelFetch(contourLinks,contourAddress(id),0);}
uvec4 contourRank(uint id) {return texelFetch(contourRanks,contourAddress(id),0);}
vec4 contourSegment(uint id) {return texelFetch(contourGeometry,contourAddress(id),0);}
struct PrintContour {uint id;float offset;float along;float perimeter;};

PrintContour printContour(vec2 nearPoint,vec2 pixel) {
    ivec2 grid=ivec2(floor(nearPoint+.5)),size=textureSize(contourLinks,0);
    uint best=contourInvalid;float distance=1e10,offset=0.;
    // The smooth ribbon and a faint/feathered silhouette can use different
    // alpha levels. Search outward only when the usual five-cell window has
    // no path, instead of silently dropping its print on a soft boundary.
    for(int ring=0;ring<=16;++ring) {
      for(int y=-ring;y<=ring;++y)for(int x=-ring;x<=ring;++x)for(int triangle=0;triangle<2;++triangle) {
        if(max(abs(x),abs(y))!=ring)continue;
        ivec2 cell=grid+ivec2(x,y),at=ivec2(cell.x*2+triangle,cell.y);
        if(any(lessThan(at,ivec2(0))) || any(greaterThanEqual(at,size)))continue;
        uvec4 link=texelFetch(contourLinks,at,0);
        if(link.w!=1u)continue;
        vec4 segment=texelFetch(contourGeometry,at,0);
        vec2 delta=segment.zw-segment.xy;
        float t=clamp(dot(pixel-segment.xy,delta)/max(dot(delta,delta),1e-10),0.,1.);
        vec2 point=segment.xy+t*delta;
        float d=dot(point-pixel,point-pixel);
        if(d<distance) {
            distance=d;best=uint(at.y)*uint(size.x)+uint(at.x);
            offset=t*uintBitsToFloat(link.z);
        }
      }
      if(ring>=2 && best!=contourInvalid)break;
    }
    if(best==contourInvalid)return PrintContour(best,0.,0.,0.);
    uvec4 rank=contourRank(best),root=contourLink(rank.z);
    float perimeter=uintBitsToFloat(root.z)+uintBitsToFloat(contourRank(root.x).w);
    float along=mod(perimeter-uintBitsToFloat(rank.w)+offset,max(perimeter,.00001));
    return PrintContour(best,offset,along,perimeter);
}

vec2 contourPosition(PrintContour contour,float target,out PrintContour located) {
    float delta=mod(target-contour.along+contour.perimeter*.5,contour.perimeter)-contour.perimeter*.5;
    uint id=contour.id;float offset=contour.offset+delta;
    // At most a few neighboring bill/glyph slots are queried. Walking real
    // links makes corners, concavities and the loop seam ordinary path points.
    for(int step=0;step<512;++step) {
        uvec4 link=contourLink(id);float span=uintBitsToFloat(link.z);
        if(offset<0.) {
            id=link.y;offset+=uintBitsToFloat(contourLink(id).z);
        } else if(offset>span) {offset-=span;id=link.x;}
        else break;
    }
    vec4 segment=contourSegment(id);
    float span=uintBitsToFloat(contourLink(id).z);
    located=PrintContour(id,clamp(offset,0.,span),mod(target,contour.perimeter),contour.perimeter);
    return mix(segment.xy,segment.zw,clamp(offset/max(span,.00001),0.,1.));
}

vec2 contourPrintCoordinates(PrintContour contour,vec2 pixel,float target,float rounding) {
    PrintContour center,unused;
    vec2 anchor=contourPosition(contour,target,center);
    float radius=min(rounding,contour.perimeter*.12);
    vec2 before=contourPosition(center,target-radius,unused);
    vec2 after=contourPosition(center,target+radius,unused);
    vec2 tangent=after-before;
    if(dot(tangent,tangent)<.00001) {
        vec4 segment=contourSegment(center.id);tangent=segment.zw-segment.xy;
    }
    tangent=normalize(tangent+vec2(1e-10,0.));
    // Round the trajectory as well as its orientation. The whole stamp stays
    // rigid; it is neither squeezed into corner UVs nor faded to hide a seam.
    anchor=(before+2.*anchor+after)*.25;
    vec2 d=pixel-anchor;
    return vec2(dot(d,tangent),dot(d,vec2(-tangent.y,tangent.x)));
}
