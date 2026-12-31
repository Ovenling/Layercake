// Two-scene procedural transitions. Keep formulas and uniform packing in sync
// with engine/src/effects/paired. Noise comes from a pure integer hash.
const float pairPi=3.14159265358979323846;
float pairHash(vec2 cell,float seed) {
    uvec2 key=uvec2(ivec2(cell));
    uint n=key.x*1664525u ^ key.y*1013904223u ^ uint(seed)*747796405u;
    n^=n>>16;n*=2246822519u;n^=n>>13;
    return float(n&0x00ffffffu)/16777216.0;
}
float pairNoise(vec2 p,float seed) {
    vec2 cell=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);
    return mix(mix(pairHash(cell,seed),pairHash(cell+vec2(1,0),seed),f.x),
               mix(pairHash(cell+vec2(0,1),seed),pairHash(cell+vec2(1),seed),f.x),f.y);
}
float pairFbm(vec2 p,float seed) {
    return .57*pairNoise(p,seed)+.28*pairNoise(p*2.0,seed+1.0)+.15*pairNoise(p*4.0,seed+2.0);
}
vec4 pairFrom(vec2 uv){return texture(backdrop,clamp(uv,vec2(0),vec2(1)));}
vec4 pairTo(vec2 uv){return texture(foreground,clamp(uv,vec2(0),vec2(1)));}
vec4 pairShade(vec4 c,float shade){return vec4(c.rgb*shade,c.a);}
float pairReveal(float threshold,float progress,float feather) {
    float edge=progress*(1.0+2.0*feather)-feather;
    return 1.0-smoothstep(edge-feather,edge+feather,threshold);
}
#include "spatial_transition.glsl"
#include "material_transition.glsl"
#include "kinetic_transition.glsl"
#include "graphic_transition.glsl"
#include "camera_transition.glsl"
#include "optical_transition.glsl"
// The document-only material shares its equations with Kernel::paper_curl.
vec4 documentPaperCurl(vec2 uv,float p,int direction,float aspect,float radius) {
    float envelope=sin(pairPi*p);
    bool left=direction==0||direction==2,top=direction==0||direction==1;
    vec2 q=vec2(left?1.0-uv.x:uv.x,top?1.0-uv.y:uv.y)*vec2(aspect,1);
    vec2 normal=normalize(vec2(1.0/aspect,1));
    float r=max(.0001,radius*(.45+.55*pow(envelope,.75)));
    float span=dot(vec2(aspect,1),normal),d=dot(q,normal)-mix(span+r,-r,p);
    float pixel=max(.0001,1.0/u.canvasSize.y);
    vec4 front=pairFrom(uv),incoming=pairTo(uv);
    if(d<=0.0)return pairShade(front,1.0-.12*u.paperParameters.y*envelope*exp(d/max(pixel,r*.12)));
    float distance=max(0.0,d-r);
    float contact=.58*exp(-distance/max(pixel*1.5,r*.14))+.42*exp(-distance/max(pixel*4.0,r*.65));
    vec4 background=pairShade(incoming,1.0-u.paperParameters.y*envelope*contact);
    if(d>=r+pixel)return background;
    float along=clamp(d/r,0.0,1.0),normalZ=sqrt(max(0.0,1.0-along*along));
    vec2 folded=(q-normal*(d+asin(along)*r))/vec2(aspect,1);
    folded=vec2(left?1.0-folded.x:folded.x,top?1.0-folded.y:folded.y);
    vec4 printing=pairFrom(folded);float alpha=min(printing.a,u.materialColor.a);
    vec4 backPrinting=printing*(alpha/max(printing.a,.000001));
    vec4 material=vec4(u.materialColor.rgb*alpha,alpha);
    float highlight=exp(-pow((along-.32)/.16,2.0));
    float lighting=clamp(.52+.42*(.82*normalZ+.57*along)+.06*highlight,0.0,1.0);
    vec4 back=pairShade(mix(material,backPrinting,u.paperParameters.w),lighting);
    float thickness=max(u.paperParameters.z,pixel*.2),rim=smoothstep(r-thickness-pixel,r+pixel*.5,d);
    back=mix(back,pairShade(material,.44),rim*.65);
    back=mix(front,back,smoothstep(0.0,pixel*2.0,d));
    return mix(background,back,1.0-smoothstep(r-pixel,r+pixel,d));
}
vec4 pairedSceneTransition(vec2 uv) {
    int style=int(u.transitionA.x),direction=int(u.transitionA.w);
    float p=u.transitionA.y,feather=mix(.001,.18,u.transitionA.z*u.transitionA.z);
    float aspect=u.canvasSize.x/u.canvasSize.y;
    vec2 pos=vec2(uv.x*aspect,uv.y),center=u.transitionB.xy*vec2(aspect,1);
    vec2 delta=pos-center;
    float farthest=length(max(center,vec2(aspect,1)-center));
    float cellSize=u.transitionB.z,angle=u.transitionB.w*pairPi/180.0;
    float seed=u.transitionC.x,frequency=u.transitionC.y,intensity=u.transitionC.z;
    float columns=u.transitionD.x,rows=u.transitionD.y,blades=u.transitionD.z,radius=u.transitionD.w;
    vec4 a=pairFrom(uv),b=pairTo(uv);
    if(p<=0.0)return a;
    if(p>=1.0)return b;
    if(style>=46)return mix(mix(a,opticalSceneTransition(uv,style,direction,aspect),smoothstep(0.0,.01,p)),b,smoothstep(.99,1.0,p));
    if(style>=43)return mix(mix(a,cameraSceneTransition(uv,style,aspect),smoothstep(0.0,.01,p)),b,smoothstep(.99,1.0,p));
    if(style>=35)return mix(mix(a,graphicSceneTransition(uv,style,aspect),smoothstep(0.0,.01,p)),b,smoothstep(.99,1.0,p));
    if(style>=27)return mix(mix(a,kineticSceneTransition(uv,style,aspect),smoothstep(0.0,.01,p)),b,smoothstep(.99,1.0,p));
    if(style>=19)return mix(mix(a,materialSceneTransition(uv,style,p,direction,aspect),smoothstep(0.0,.01,p)),b,smoothstep(.99,1.0,p));
    if(style>=12)return mix(mix(a,spatialSceneTransition(uv,style,p,direction,aspect),smoothstep(0.0,.01,p)),b,smoothstep(.99,1.0,p));
    float threshold=0.0;
    if(style==0) { // ink blooms
        float d=length(delta);
        for(int i=1;i<5;++i) {
            vec2 site=vec2(pairHash(vec2(i,7),seed)*aspect,pairHash(vec2(i,19),seed));
            d=min(d,length(pos-site));
        }
        // transitionD.x contains the CPU-computed covering radius of the
        // seeded blooms. No clipped plateau may wait for the final frame.
        float t=d/u.transitionD.x;
        threshold=t+.7*t*(1.0-t)*(2.0*pairFbm(pos*frequency,seed)-1.0);
    } else if(style==1) { // water ripple
        float d=length(delta),front=p*(farthest+.2);
        float wave=sin(2.0*pairPi*(frequency*d-3.0*p))*.035*intensity*sin(pairPi*p);
        wave*=1.0-smoothstep(front-.15,front+.05,d);
        vec2 offset=delta*(wave/max(d,.001))/vec2(aspect,1);
        return mix(pairFrom(uv+offset),pairTo(uv-offset*.35),p);
    } else if(style==2) { // rotating shutter aperture
        float metric=-1000.0,rotation=angle+p*1.5*pairPi/blades;
        for(int i=0;i<int(blades);++i) {
            float theta=rotation+2.0*pairPi*float(i)/blades;
            metric=max(metric,dot(delta,vec2(cos(theta),sin(theta))));
        }
        threshold=clamp(metric/farthest,0.0,1.0);
    } else if(style==3) { // Voronoi cells
        vec2 grid=pos/cellSize,base=floor(grid),site=vec2(0);
        float nearest=100.0;
        for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x) {
            vec2 cell=base+vec2(x,y);
            vec2 point=cell+vec2(.1)+.8*vec2(pairHash(cell,seed),pairHash(cell,seed+1.0));
            float d=dot(grid-point,grid-point);
            if(d<nearest){nearest=d;site=cell;}
        }
        vec2 cellCenter=(site+.5)*cellSize;
        threshold=clamp(.65*length(cellCenter-center)/(farthest+cellSize)+.35*pairHash(site,seed+2.0),0.0,1.0);
    } else if(style==4) { // expanding contour bands
        float field=.5+.18*sin(pos.x*3.0+sin(pos.y*2.0))+.18*cos(pos.y*3.0-pos.x)
                    +.14*(pairFbm(pos*2.0,seed)-.5);
        threshold=abs(fract(field*frequency)-.5)*2.0;
    } else if(style==5) { // expanding dots
        vec2 cell=(floor(pos/cellSize)+.5)*cellSize;
        float delay=.3*length(cell-center)/(farthest+cellSize);
        float local=clamp((p-delay)/(1.0-delay),0.0,1.0);
        return mix(a,b,pairReveal(length(pos-cell)/(cellSize*.707107),local,feather));
    } else if(style==6) {
        threshold=pairFbm(pos*frequency,seed);
    } else if(style==7) { // actual outgoing scene luminance
        float luma=a.a>0.0?dot(a.rgb,vec3(.2126,.7152,.0722))/a.a:0.0;
        threshold=u.transitionC.w>.5?luma:1.0-luma;
    } else if(style==8) { // directional wind streaks
        float along=direction==1?1.0-uv.x:direction==2?1.0-uv.y:direction==3?uv.y:uv.x;
        float across=direction>=2?uv.x:uv.y;
        threshold=.65*along+.35*pairHash(vec2(floor(across*frequency*8.0),0),seed);
    } else if(style==9) { // turning tiles over the incoming scene
        vec2 cell=floor(uv*vec2(columns,rows));
        float delay=.25*(cell.x+cell.y)/max(1.0,columns+rows-2.0)+.15*pairHash(cell,seed);
        float local=clamp((p-delay)/(1.0-delay),0.0,1.0),turn=cos(pairPi*local),width=abs(turn);
        float x=fract(uv.x*columns)-.5,edge=max(.0001,columns/u.canvasSize.x*.5);
        float overlap=max(0.0,min(x+edge,width*.5)-max(x-edge,-width*.5));
        float fullOverlap=max(.0001,min(x+edge,.5)-max(x-edge,-.5));
        float coverage=overlap/fullOverlap;
        vec2 q=vec2((cell.x+.5+x/max(width,.0001))/columns,uv.y);
        vec4 tile=pairShade(turn>=0.0?pairFrom(q):pairTo(q),.55+.45*width);
        return mix(pairShade(b,1.0-.18*sin(pairPi*p)),tile,coverage);
    } else if(style==10) { // diagonal cylindrical page curl
        if(u.paperParameters.x>.5)return documentPaperCurl(uv,p,direction,aspect,radius);
        bool left=direction==0||direction==2,top=direction==0||direction==1;
        vec2 q=vec2(left?1.0-uv.x:uv.x,top?1.0-uv.y:uv.y)*vec2(aspect,1);
        vec2 normal=normalize(vec2(1.0/aspect,1));
        float span=dot(vec2(aspect,1),normal),d=dot(q,normal)-mix(span+radius,-radius,p);
        if(d<=0.0)return a;
        vec4 background=pairShade(b,1.0-.25*exp(-max(0.0,d-radius)/radius*3.0)*sin(pairPi*p));
        if(d>=radius)return background;
        vec2 folded=(q-normal*(2.0*d))/vec2(aspect,1);
        folded=vec2(left?1.0-folded.x:folded.x,top?1.0-folded.y:folded.y);
        vec4 back=pairFrom(folded);back.rgb=mix(back.rgb,vec3(back.a),.65);
        back=pairShade(back,.65+.35*sqrt(max(0.0,1.0-d*d/(radius*radius))));
        float edge=max(.0001,1.0/u.canvasSize.y),coverage=1.0-smoothstep(radius-edge,radius,d);
        back=mix(a,back,smoothstep(0.0,edge*2.0,d));
        return mix(background,back,coverage);
    } else if(style==11) { // deterministic scanline displacement and RGB split
        float band=floor(uv.y*frequency*4.0),tick=floor(p*24.0),envelope=sin(pairPi*p)*intensity;
        float shift=(pairHash(vec2(band,tick),seed)*2.0-1.0)*.12*envelope,split=.012*envelope;
        vec4 ar=pairFrom(uv+vec2(shift+split,0)),ag=pairFrom(uv+vec2(shift,0)),ab=pairFrom(uv+vec2(shift-split,0));
        vec4 br=pairTo(uv+vec2(-shift+split,0)),bg=pairTo(uv+vec2(-shift,0)),bb=pairTo(uv+vec2(-shift-split,0));
        return mix(vec4(ar.r,ag.g,ab.b,max(ar.a,max(ag.a,ab.a))),
                   vec4(br.r,bg.g,bb.b,max(br.a,max(bg.a,bb.a))),smoothstep(.25,.75,p));
    }
    return mix(a,b,pairReveal(threshold,p,feather));
}
