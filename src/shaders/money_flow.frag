#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float width; float bill_size; float coin_ratio; float detail; float shimmer;
    vec3 color; vec3 coin_color; float seed; float speed; float phase; float time_offset;
} ubuf;
#include "border_ribbons.glsl"
#include "border_letters.glsl"
layout(binding=2) uniform usampler2D billHeads;
layout(binding=3) uniform sampler2D billPoses;
layout(binding=4) uniform usampler2D billLinks;
const uint moneyInvalid=0xffffffffu;
ivec2 moneyAddress(uint id) {
    uint width=uint(textureSize(billLinks,0).x);
    return ivec2(id%width,id/width);
}
uvec4 moneyRecord(uint id) {return texelFetch(billLinks,moneyAddress(id),0);}

// Render a whole note/coin in one immutable frame. Every engraving and glyph
// uses these same planar coordinates, including where the silhouette turns.
vec4 moneyPrint(vec2 q,float size,float halfWidth,float detail,float cell,float seed) {
    float coinChoice=backgroundHash(vec2(mod(cell,8.),5.),seed+11.);
    float coin=1.-smoothstep(clamp(ubuf.coin_ratio,0.,1.)-.025,
        clamp(ubuf.coin_ratio,0.,1.)+.025,coinChoice);
    vec3 tint=clamp(ubuf.color,0.,1.),gold=clamp(ubuf.coin_color,0.,1.);
    vec2 billHalf=vec2(size*.44,halfWidth*.72);
    float note=borderFill(borderRoundBox(q,billHalf,.9),.6);
    float outer=borderStroke(borderRoundBox(q,billHalf-vec2(1.),.55),.38,.45);
    float inner=borderStroke(borderRoundBox(q,billHalf-vec2(2.4,1.6),.5),.28,.4);
    float portrait=borderStroke(length(q/vec2(max(2.8,size*.16),max(2.6,halfWidth*.48)))-1.,.08,.09);
    float glyphScale=max(.65,min(halfWidth*.145,size*.095));
    float dollar=borderLetter(q/glyphScale+vec2(2.5,3.5),36,glyphScale);
    float engraved=sin(q.x*2.6+sin(q.y*1.6)*1.5)*sin(q.y*3.1);
    float hatch=smoothstep(.65,.95,engraved)*note*.15*detail;
    vec3 noteColor=mix(tint,vec3(1.),.46);
    noteColor=mix(noteColor,tint*.22,clamp((outer+inner*.65+portrait*.6+dollar)*detail+hatch,0.,1.));
    vec4 paint=fxPaint(noteColor,note*(1.-coin));

    float radius=min(size*.32,halfWidth*.76),coinDistance=length(q)-radius;
    float coinMask=borderFill(coinDistance,.7)*coin;
    float radial=clamp(length(q)/max(radius,1.),0.,1.);
    float rim=borderStroke(length(q)-radius*.82,.52,.45);
    float angle=atan(q.y,q.x);
    float milling=(.5+.5*cos(angle*28.))*smoothstep(.77,.95,radial);
    float coinLight=clamp(.55+dot(q/max(radius,1.),normalize(vec2(-.5,-.8)))*.3,0.,1.);
    vec3 coinColor=gold*(.61+.5*coinLight)-gold*(rim*.38+milling*.17)*detail;
    float coinDollar=borderLetter(q/max(.65,radius*.19)+vec2(2.5,3.5),36,max(.65,radius*.19));
    coinColor=mix(coinColor,gold*.27,coinDollar*detail*.86);
    return fxPaint(coinColor,coinMask)+paint*(1.-coinMask);
}

vec4 moneyPrintNearby(vec2 p,vec2 pixelX,vec2 pixelY,float halfWidth,float detail,float seed,bool filterPixel) {
    // Keep each sample premultiplied through all overlapping bills, then
    // average once. Averaging each bill first changes overlap coverage.
    vec4 covered[16];
    int sampleCount=filterPixel?16:1;
    for(int i=0;i<16;++i)covered[i]=vec4(0.);
    // A bill's maximum corner radius is under 23 pixels. Query the complete
    // neighboring 32px bins, then merge their stable depth-sorted lists.
    uint heads[9];uvec4 records[9];
    ivec2 bin=ivec2(floor(p/32.)),bins=textureSize(billHeads,0);
    for(int i=0;i<9;++i) {
        ivec2 at=bin+ivec2(i%3-1,i/3-1);
        heads[i]=any(lessThan(at,ivec2(0))) || any(greaterThanEqual(at,bins))?
            moneyInvalid:texelFetch(billHeads,at,0).x;
        records[i]=heads[i]==moneyInvalid?uvec4(0):moneyRecord(heads[i]);
    }
    int limit=textureSize(billLinks,0).x*textureSize(billLinks,0).y;
    for(int visited=0;visited<limit;++visited) {
        int front=-1;
        for(int i=0;i<9;++i)if(heads[i]!=moneyInvalid) {
            if(front<0) {front=i;continue;}
            if(records[i].y>records[front].y ||
                (records[i].y==records[front].y && records[i].z>records[front].z))front=i;
        }
        if(front<0)break;
        vec4 pose=texelFetch(billPoses,moneyAddress(heads[front]),0);
        vec2 delta=p-pose.xy,tangent=pose.zw,normal=vec2(-tangent.y,tangent.x);
        vec2 q=vec2(dot(delta,tangent),dot(delta,normal));
        vec2 printX=vec2(dot(pixelX,tangent),dot(pixelX,normal));
        vec2 printY=vec2(dot(pixelY,tangent),dot(pixelY,normal));
        bool opaque=true;
        for(int i=0;i<16;++i) {
            if(i>=sampleCount)break;
            if(covered[i].a>.9999)continue;
            vec2 sampleAt=(vec2(i%4,i/4)+.5)*.25-.5;
            vec4 note=moneyPrint(q+printX*sampleAt.x+printY*sampleAt.y,
                uintBitsToFloat(records[front].w),halfWidth,detail,float(records[front].z),seed);
            covered[i]+=note*(1.-covered[i].a);
            opaque=opaque && covered[i].a>.9999;
        }
        if(opaque)break;
        heads[front]=records[front].x;
        if(heads[front]!=moneyInvalid)records[front]=moneyRecord(heads[front]);
    }
    vec4 printed=vec4(0.);
    for(int i=0;i<16;++i) {
        if(i>=sampleCount)break;
        printed+=covered[i];
    }
    return printed/float(sampleCount);
}

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float width=clamp(ubuf.width,6.,28.),halfWidth=width*.5;
    vec2 p=v_uv*fxResolution();
    // Capture derivatives before any spatially divergent returns or bill
    // traversal; adjacent fragments need not be processing the same bill.
    vec2 pixelX=dFdx(p),pixelY=dFdy(p);
    WaterEdgeBand band=waterBand(p,halfWidth+2.);
    float aa=clamp(.6*fwidth(min(abs(band.distance),halfWidth+2.)),.65,1.);
    if(band.strength<=.001) {fragColor=original*ubuf.layercake_opacity;return;}
    float body=borderRibbonBody(band.distance,halfWidth,aa);
    if(body<=0.) {fragColor=original*ubuf.layercake_opacity;return;}

    float seed=clamp(ubuf.seed,0.,65535.),clock=fxClock();
    float detail=clamp(ubuf.detail,0.,1.),shimmer=clamp(ubuf.shimmer,0.,1.);
    vec4 printed=vec4(0.);
    if(.375*(length(pixelX)+length(pixelY))<=8.) {
        // Bill radius <23px plus at most 8px of sample offset fits within
        // the adjacent 32px bins. Reuse their lists at ordinary scales.
        printed=moneyPrintNearby(p,pixelX,pixelY,halfWidth,detail,seed,true);
    } else {
        // Strong minification can span more bins. Query at each sample's
        // own position so moving bills cannot drop out of its coverage.
        for(int y=0;y<4;++y)for(int x=0;x<4;++x) {
            vec2 sampleAt=(vec2(x,y)+.5)*.25-.5;
            printed+=moneyPrintNearby(p+pixelX*sampleAt.x+pixelY*sampleAt.y,
                vec2(0.),vec2(0.),halfWidth,detail,seed,false);
        }
        printed*=1./16.;
    }
    vec3 tint=clamp(ubuf.color,0.,1.),gold=clamp(ubuf.coin_color,0.,1.);
    float across=clamp(band.distance/halfWidth,-1.,1.);
    vec3 paper=mix(tint*.57,mix(tint,vec3(1.),.25),.71-.12*abs(across));
    paper=mix(paper,printed.rgb/max(printed.a,.00001),clamp(printed.a,0.,1.));
    float glint=pow(max(0.,sin(dot(p,vec2(.11,.09))-clock*2.4+seed*.07)),18.);
    paper=mix(paper,mix(gold,vec3(1.),.8),glint*shimmer*.2);
    float rimLine=borderStroke(abs(band.distance)-halfWidth*.87,.35,.5);
    paper=mix(paper,mix(tint,vec3(1.),.65),rimLine*.62);
    fragColor=fxFinish(original,edgeOver(original,paper,body*band.strength*.97));
}
