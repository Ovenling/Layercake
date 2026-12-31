// Complete spatial candidates for discrete border objects, including objects
// whose centers belong to another nearby contour or another part of a loop.
layout(binding=5) uniform usampler2D objectHeads;
layout(binding=6) uniform sampler2D objectPoses;
layout(binding=7) uniform usampler2D objectLinks;
layout(binding=8) uniform sampler2D objectMetadata;
struct LivingObjects {uint heads[25];uvec4 records[25];};

ivec2 livingObjectAddress(uint id) {
    uint width=uint(textureSize(objectLinks,0).x);
    return ivec2(id%width,id/width);
}
uvec4 livingObjectRecord(uint id) {return texelFetch(objectLinks,livingObjectAddress(id),0);}
int livingObjectLimit() {return textureSize(objectLinks,0).x*textureSize(objectLinks,0).y;}

LivingObjects livingObjects(vec2 pixel) {
    LivingObjects objects;
    ivec2 bin=ivec2(floor(pixel/32.)),extent=textureSize(objectHeads,0);
    // Include two neighboring bins in every direction so complete motifs and
    // departing particles survive bends and nearby overlapping contours.
    for(int i=0;i<25;++i) {
        ivec2 at=bin+ivec2(i%5-2,i/5-2);
        objects.heads[i]=any(lessThan(at,ivec2(0))) || any(greaterThanEqual(at,extent))?
            contourInvalid:texelFetch(objectHeads,at,0).x;
        objects.records[i]=objects.heads[i]==contourInvalid?uvec4(0.):livingObjectRecord(objects.heads[i]);
    }
    return objects;
}

bool livingNext(inout LivingObjects objects,LivingBorder base,out LivingBorder item,
    out float id,out float pitch,out float target) {
    int front=-1;uvec4 best=uvec4(0.);
    for(int i=0;i<25;++i)if(objects.heads[i]!=contourInvalid) {
        uvec4 record=objects.records[i];
        if(front<0 || record.y>best.y || (record.y==best.y && record.z>best.z)) {
            front=i;best=record;
        }
    }
    if(front<0)return false;
    ivec2 address=livingObjectAddress(objects.heads[front]);
    objects.heads[front]=best.x;
    if(best.x!=contourInvalid)objects.records[front]=livingObjectRecord(best.x);
    vec4 data=texelFetch(objectMetadata,address,0);
    item=base;
    item.contour=PrintContour(best.w,data.y,data.x,data.z);
    item.objectPose=texelFetch(objectPoses,address,0);
    item.objectTarget=data.x;
    item.cachedPose=true;
    id=float(best.z);pitch=data.w;target=data.x;
    return true;
}
