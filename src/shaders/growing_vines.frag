#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float growth;
    float width;
    float reach;
    float leaf_size;
    float density;
    float curl;
    vec3 color;
    float seed;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "edge_filter.glsl"

float vineSegment(vec2 p,vec2 a,vec2 b) {
    vec2 ab=b-a;
    return length(p-a-ab*clamp(dot(p-a,ab)/max(dot(ab,ab),.00001),0.,1.));
}

vec2 vineBend(vec2 p,float reach,float curl,float seed) {
    vec2 noise=vec2(backgroundNoise(p/47.,seed+3.),backgroundNoise(p/47.+29.,seed+11.))-.5;
    return noise*(reach*.34*curl);
}

float vineActivity(vec2 region,float seed) {
    // Broad habitat patches leave genuinely quiet stretches. Smaller pockets
    // vary the density inside a thriving patch without filling its bare gaps.
    float habitat=backgroundNoise(region*.075+vec2(3.7,11.3),seed+211.);
    float pocket=backgroundNoise(region*.46+vec2(9.1,2.8),seed+233.);
    return smoothstep(.34,.68,habitat)*(.40+.60*pocket);
}

// Every fragment evaluating a cell finds the exact same root and frame.
// Alpha determines the attachment once; it never warps or clips a leaf blade.
bool vineAnchor(vec2 cell,float spacing,float seed,out vec2 root,out vec2 normal,out float strength) {
    vec2 origin=(cell-vec2(.37,.61))*spacing;
    vec2 minimumPoint=origin,maximumPoint=origin;
    float minimumAlpha=2.,maximumAlpha=-1.;
    vec2 target=origin+spacing*(.08+.84*vec2(backgroundHash(cell,seed+197.),
        backgroundHash(cell,seed+199.)));
    float minimumDistance=1e20,maximumDistance=1e20;
    // Stratification keeps the stencil distributed across the cell; independent
    // jitter avoids repeatedly stepping over thin strokes on aligned grid rows.
    for(int y=0;y<4;++y)for(int x=0;x<4;++x) {
        vec2 index=vec2(x,y),key=cell*4.+index;
        vec2 jitter=vec2(backgroundHash(key,seed+181.),backgroundHash(key,seed+193.));
        vec2 point=origin+(index+.04+.92*jitter)*(spacing*.25);
        float coverage=edgeAlpha(point/fxResolution());
        float distance=dot(point-target,point-target);
        // Equal alpha samples used to select the same corner of every cell.
        // A seeded target distributes the roots across the available contour.
        if(coverage<minimumAlpha || (coverage==minimumAlpha && distance<minimumDistance)) {
            minimumAlpha=coverage;minimumPoint=point;minimumDistance=distance;
        }
        if(coverage>maximumAlpha || (coverage==maximumAlpha && distance<maximumDistance)) {
            maximumAlpha=coverage;maximumPoint=point;maximumDistance=distance;
        }
    }
    strength=maximumAlpha-minimumAlpha;
    if(strength<=.001)return false;
    float threshold=(minimumAlpha+maximumAlpha)*.5;
    vec2 low=minimumPoint,high=maximumPoint;
    for(int refine=0;refine<7;++refine) {
        vec2 middle=(low+high)*.5;
        if(edgeAlpha(middle/fxResolution())>threshold)high=middle;else low=middle;
    }
    root=(low+high)*.5;
    vec2 res=fxResolution();
    float left=edgeAlpha((root-vec2(1.,0.))/res);
    float right=edgeAlpha((root+vec2(1.,0.))/res);
    float top=edgeAlpha((root-vec2(0.,1.))/res);
    float bottom=edgeAlpha((root+vec2(0.,1.))/res);
    vec2 gradient=vec2(left-right,top-bottom);
    normal=length(gradient)>.00001 ? normalize(gradient) : normalize(minimumPoint-maximumPoint);
    return true;
}

vec2 vineTendril(float t,float reach,float curl,float side,float lean,float sway) {
    // An open, tightening spiral starts exactly on the supporting stem.
    // Its tip grows around the curve; the root never slides along the edge.
    float angle=t*(1.1+curl*5.2);
    float radius=reach*(.45-.35*t);
    return vec2(lean*sin(angle)*radius+sway*t*t,
        side*(reach*.45-cos(angle)*radius));
}

vec4 vineLeaf(vec2 p,vec2 root,vec2 direction,float size,float unfold,vec3 tint,float variation) {
    if(size<=0. || unfold<=0.)return vec4(0.);
    float length=size*mix(.16,1.,unfold);
    vec2 axis=normalize(direction),across=vec2(-axis.y,axis.x);
    vec2 local=vec2(dot(p-root,axis),dot(p-root,across));
    float t=clamp(local.x/length,0.,1.);
    // A pointed lanceolate leaf, with a folded blade and a fine central vein.
    float halfWidth=length*mix(.19,.38,variation)
        *pow(max(sin(fxPi*t),0.),mix(.65,1.15,variation))*mix(.35,1.,unfold);
    float distance=max(abs(local.y)-halfWidth,max(-local.x,local.x-length));
    float coverage=(1.-smoothstep(-.55,.55,distance))*unfold;
    float fold=.75+.20*smoothstep(-.4,.4,local.y)+variation*.14;
    float edgeShade=smoothstep(-1.,.1,distance)*.17;
    vec3 color=tint*(fold-edgeShade);
    float vein=(1.-smoothstep(.12,.55,abs(local.y)))*smoothstep(.06,.22,t)*(1.-smoothstep(.77,.98,t));
    color=mix(color,mix(tint,vec3(.72,.79,.35),.40),vein*.65);
    return fxPaint(color,coverage);
}

vec4 vinePlant(vec2 local,vec2 key,float activity,float width,float reach,float leafSize,
    float curl,float reveal,float clock,float seed) {
    float jitter=backgroundHash(key,seed+37.);
    vec3 tint=clamp(ubuf.color,0.,1.)*mix(vec3(.80,.88,.72),vec3(1.12,1.04,.91),jitter);
    // Every shoot keeps its own fixed angle, vigor, curl, and germination age.
    // Rotating this whole frame preserves complete blades at contour corners.
    float angle=(backgroundHash(key,seed+43.)-.5)*.90;
    local=fxRotate(local,-angle);
    float side=backgroundHash(key,seed+59.)>.24 ? 1. : -1.;
    float lean=(backgroundHash(key,seed+71.)>.5 ? 1. : -1.)
        *mix(.48,1.,backgroundHash(key,seed+73.));
    float season=backgroundNoise((key+.5)*.19+vec2(2.4,5.7),seed+227.);
    float birth=.015+.42*season+.22*backgroundHash(key,seed+89.);
    float progress=clamp((reveal-birth)/(1.-birth),0.,1.);
    if(progress<=0.)return vec4(0.);
    float branchReach=reach*mix(.24,1.,pow(jitter,.70))*mix(.78,1.,activity);
    float branchCurl=clamp(curl*mix(.30,1.50,backgroundHash(key,seed+97.)),0.,1.);
    float branchWidth=width*mix(.44,1.15,backgroundHash(key,seed+101.));
    float sway=sin(clock*1.6+jitter*2.*fxPi)*leafSize*.045*smoothstep(.55,.95,reveal);
    float branch=0.;
    if(branchReach>0.) {
        vec2 previous=vec2(0.);
        for(int segment=0;segment<14;++segment) {
            float start=float(segment)/14.;
            if(start>=progress)break;
            float end=min(float(segment+1)/14.,progress);
            vec2 next=vineTendril(end,branchReach,branchCurl,side,lean,sway);
            float thickness=branchWidth*.45*mix(1.,.16,end);
            float distance=vineSegment(local,previous,next);
            branch=max(branch,1.-smoothstep(max(thickness-.5,0.),thickness+.5,distance));
            previous=next;
        }
    }
    vec4 plant=fxPaint(tint*vec3(.48,.63,.40),branch);
    int count=1+int(floor(min(.999,activity*.42+backgroundHash(key,seed+103.)*.58)*5.));
    // Shoots carry one to five unequally spaced blades. Each blade opens only
    // after its own attachment point has grown, so no leaf floats ahead of it.
    for(int leaf=0;leaf<5;++leaf) {
        if(leaf>=count)break;
        vec2 leafKey=key+vec2(float(leaf)*13.,float(leaf)*7.);
        float leafVariation=backgroundHash(leafKey,seed+107.);
        float along=count>1 ? float(leaf)/float(count-1) : 0.;
        float t=clamp(.06+along*.69+(leafVariation-.5)*.10,0.,.82);
        float unfold=smoothstep(t+.01,min(t+.24+.08*leafVariation,.99),progress);
        vec2 root=vineTendril(t,branchReach,branchCurl,side,lean,sway);
        vec2 tangent=vec2(lean,0.);
        if(branchReach>.001) {
            // Orient the leaf on the stationary branch. Sway moves its root
            // and adds a small rotation below; it must not cancel/reverse the
            // tangent and flip a leaf at a short tendril's turning point.
            vec2 delta=vineTendril(t+.01,branchReach,branchCurl,side,lean,0.)
                -vineTendril(t-.01,branchReach,branchCurl,side,lean,0.);
            float tangentLength=length(delta);
            if(tangentLength>.00001)tangent=delta/tangentLength;
        }
        float alternate=mod(float(leaf),2.)<.5 ? 1. : -1.;
        float spread=.58+.75*backgroundHash(leafKey,seed+109.);
        vec2 direction=fxRotate(tangent,side*alternate*spread+sway*.065);
        float size=leafSize*mix(.40,1.02,pow(backgroundHash(leafKey,seed+113.),.70));
        vec4 blade=vineLeaf(local,root,direction,size,unfold,tint,leafVariation);
        plant=blade+plant*(1.-blade.a);
    }
    return plant;
}

void main() {
    vec4 original=texture(source,v_uv);
    float clock=fxClock();
    float reveal=clamp(.15+clock*.4,0.,1.)*clamp(ubuf.growth,0.,1.);
    if(ubuf.amount<=0. || reveal<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),p=v_uv*res;
    float width=clamp(ubuf.width,.5,4.),reach=clamp(ubuf.reach,0.,32.);
    float leafSize=clamp(ubuf.leaf_size,0.,18.),density=clamp(ubuf.density,0.,1.);
    float curl=clamp(ubuf.curl,0.,1.),seed=clamp(ubuf.seed,0.,65535.);
    vec3 tint=clamp(ubuf.color,0.,1.);
    float extent=reach*(1.+.17*curl)+leafSize*1.2+width+3.;
    float spacing=max(mix(66.,24.,density)*max(leafSize/9.,.7),extent);
    // Low amplitude, stationary bends let the stem wind across the silhouette.
    // Only the reveal and small distal leaf sway change with time.
    vec2 q=p+vineBend(p,reach,curl,seed);
    float activity=vineActivity(q/spacing+vec2(.37,.61),seed);
    float birth=.04+.72*backgroundNoise(q/79.+7.,seed+139.);
    float grown=smoothstep(birth-.12,birth+.05,reveal);
    float root=smoothstep(0.,.2,reveal)*.25;
    float thickness=.38+.62*backgroundNoise(q/39.+13.,seed+151.);
    float stemWidth=width*thickness*mix(.35,1.,smoothstep(0.,.65,reveal));
    float stem=edgeBoundary(q/res,.35+stemWidth*.45)*max(root,grown)*(.48+.52*activity);
    vec3 stemColor=mix(tint*vec3(.47,.56,.32),tint*vec3(.57,.75,.45),grown)
        *(.82+.18*thickness);
    vec4 result=edgeOver(original,stemColor,stem);
    float highlight=edgeBoundary(q/res,.18+stemWidth*.14)*grown*(.22+.30*activity);
    result=edgeOver(result,tint*1.12,highlight);

    if(density>0. && (leafSize>0. || reach>0.)) {
        // A complete plant, including the bent root, fits within one cell's
        // radius. The surrounding 3x3 cells therefore include every plant that
        // can touch this fragment, with identical ordering across cell seams.
        vec2 cell=floor(p/spacing+vec2(.37,.61));
        for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x) {
            vec2 key=cell+vec2(x,y);
            float activity=vineActivity(key+.5,seed);
            float chance=clamp(density*activity*1.65,0.,1.);
            if(backgroundHash(key,seed+17.)>=chance)continue;
            vec2 sourceRoot,normal;float strength;
            if(!vineAnchor(key,spacing,seed,sourceRoot,normal,strength))continue;
            // Invert the stationary stem bend at this fixed root. Its frame
            // remains fixed for all leaf pixels, including pixels whose own
            // closest alpha contour belongs to another letter or hole.
            vec2 root=sourceRoot-vineBend(sourceRoot,reach,curl,seed);
            root=sourceRoot-vineBend(root,reach,curl,seed);
            vec2 relative=p-root,tangent=vec2(-normal.y,normal.x);
            vec2 local=vec2(dot(relative,tangent),dot(relative,normal));
            vec4 plant=vinePlant(local,key,activity,width,reach,leafSize,curl,reveal,clock,seed);
            plant*=clamp(strength*1.2,0.,1.);
            result=plant+result*(1.-plant.a);
        }
    }
    fragColor=fxFinish(original,result);
}
