#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float rise;
    float width;
    float spread;
    float curl;
    float wind;
    float gust;
    float gust_frequency;
    float gust_duration;
    float density;
    vec3 color;
    float seed;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "edge_filter.glsl"
#include "edge_wind.glsl"

// Analytic noise derivatives give the plume a continuous rotational flow and
// a light-facing density gradient, without a simulation or frame history.
vec3 smokeNoise(vec2 p,float seed) {
    vec2 cell=floor(p),f=p-cell;
    vec2 u=f*f*f*(f*(f*6.-15.)+10.);
    vec2 du=30.*f*f*(f-1.)*(f-1.);
    float a=backgroundHash(cell,seed),b=backgroundHash(cell+vec2(1,0),seed);
    float c=backgroundHash(cell+vec2(0,1),seed),d=backgroundHash(cell+vec2(1,1),seed);
    float crossTerm=a-b-c+d;
    return vec3(a+(b-a)*u.x+(c-a)*u.y+crossTerm*u.x*u.y,
                du*vec2(b-a+crossTerm*u.y,c-a+crossTerm*u.x));
}

vec3 smokePackets(vec2 p,float seed) {
    vec2 cell=floor(p);
    vec3 volume=vec3(0.);
    for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x) {
        vec2 id=cell+vec2(x,y);
        vec2 jitter=vec2(backgroundHash(id,seed),backgroundHash(id,seed+11.));
        vec2 shape=vec2(backgroundHash(id,seed+23.),backgroundHash(id,seed+37.));
        vec2 radius=.60+.35*shape;
        vec2 local=(p-id-(.16+.68*jitter))/radius;
        float shell=max(1.-dot(local,local),0.);
        float mass=.8+.4*shape.x;
        // Compact overlapping volumes, with zero density and zero slope at
        // their boundary. Gradients light broad puffs, never fine wisps.
        volume.x+=mass*shell*shell*shell;
        volume.yz-=6.*mass*shell*shell*local/radius;
    }
    float attenuation=exp(-volume.x*1.6);
    return vec3(1.-attenuation,volume.yz*(1.6*attenuation));
}

float smokeActivity(vec2 p,float clock,float spread,float seed) {
    vec2 q=p/(38.+spread*1.7);
    float region=backgroundNoise(q*.53+vec2(12.1,3.7)+clock*vec2(.19,.11),seed+71.);
    float cluster=backgroundNoise(q*1.61+vec2(4.3,17.9)+clock*vec2(-.47,.31),seed+89.);
    // A quiet coarse region stays quiet even when a fine pocket passes it.
    // Adding the fields instead would fill the gaps into a continuous veil.
    return smoothstep(.34,.7,region)*(.2+.8*smoothstep(.25,.78,cluster));
}

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0. || ubuf.density<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),p=v_uv*res;
    float rise=clamp(ubuf.rise,4.,96.),width=clamp(ubuf.width,.5,4.);
    float spread=clamp(ubuf.spread,2.,32.),curl=clamp(ubuf.curl,0.,1.);
    float clock=fxClock(),seed=clamp(ubuf.seed,0.,65535.),wind=clamp(ubuf.wind,-48.,48.);
    float gust=clamp(ubuf.gust,0.,1.),gustReach=rise*.95*gust;
    EdgeWind windHistory=EdgeWind(vec3(0.),vec3(0.),vec3(0.),vec3(0.));
    if(gust>0.)windHistory=edgeWind(clock,seed,ubuf.gust_frequency,ubuf.gust_duration);

    float scale=16.+spread*.9;
    vec2 flowPoint=p/scale+vec2(-clock*wind*.008,clock*.92);
    if(gust>0.)flowPoint.x-=gustReach*edgeWindTravel(windHistory,.875)/(1.75*scale);
    vec3 potential=smokeNoise(flowPoint*.43+vec2(8.3,1.7),seed+7.);
    vec2 roll=vec2(potential.z,-potential.y);
    roll/=sqrt(1.+dot(roll,roll));
    vec2 folded=flowPoint+roll*(.95*curl);
    vec3 front=smokePackets(folded,seed+19.);
    vec3 back=smokePackets(folded*.76+vec2(7.3,3.8)+clock*vec2(-.06,.12),seed+149.);
    float pockets=front.x*.65+back.x*.35;
    float threads=backgroundFbm(folded*vec2(2.7,1.3)+vec2(3.1,7.8),seed+47.);
    float wisps=pow(smoothstep(.38,.82,threads),1.4);
    float lifespan=backgroundNoise(flowPoint*.31+vec2(4.7,11.2),seed+59.);
    float expansion=smoothstep(.16,.84,
        backgroundNoise(flowPoint*.27+vec2(19.3,6.1),seed+101.));

    // Sample the emitting region at three points along its history. Smooth
    // interpolation keeps evolving clusters coherent without extra texture
    // reads or independent noise work in every quadrature interval.
    float turn=1.2*curl*(potential.x*2.-1.);
    vec2 middleRoll=fxRotate(roll,turn*.5),oldRoll=fxRotate(roll,turn);
    float fresh=smokeActivity(p,clock,spread,seed);
    vec2 middleOffset=vec2((-wind+spread*curl*middleRoll.x)*.5,
        rise*(.5+.18*curl*middleRoll.y));
    vec2 oldOffset=vec2(-wind+spread*curl*oldRoll.x,rise);
    if(gust>0.) {
        middleOffset.x-=gustReach*edgeWindTravel(windHistory,.875)/1.75;
        oldOffset.x-=gustReach*edgeWindTravel(windHistory,1.75)/1.75;
    }
    float middle=smokeActivity(p+middleOffset,
        clock-.875,spread,seed);
    float old=smokeActivity(p+oldOffset,
        clock-1.75,spread,seed);

    vec3 lightDirection=normalize(vec3(-.6,-.8,1.1));
    float frontLight=.70+.35*max(dot(normalize(vec3(-front.yz,2.2)),lightDirection),0.);
    float backLight=(.65+.35*max(dot(normalize(vec3(-back.yz*.76,2.2)),lightDirection),0.))
        *exp(-front.x*.18);

    // A local rim retains subpixel contours and the clipped physical border.
    // All other density is conditional on a back-traced alpha boundary.
    float opticalDepth=edgeBoundary(v_uv,width)*(.025+.10*fresh*fresh);
    float illuminatedDepth=opticalDepth*frontLight;
    // Bound each quadrature interval to one source pixel along the flow.
    // This resolves the alpha footprint even at width=.5 and keeps a thin
    // emitter from landing between trace samples at large rise or wind.
    // Rotating the flow retains its magnitude. Differentiating both the
    // rotation and sine bounds the entire curved path, including high wind.
    float rollLength=length(roll),turnRate=abs(turn);
    vec2 traceRate=vec2(abs(wind)+spread*curl*rollLength*(1.+turnRate),
        rise*(1.+.18*curl*rollLength*(fxPi+turnRate)));
    // d/d(age) of the wind integral is the velocity at departure. Its exact
    // recent peak adds no samples in calm intervals. With rise<=96, wind<=48,
    // spread<=32, |roll|<=1 and |turn|<=1.2, the full rate is below 271 pixels.
    if(gust>0.)traceRate.x+=gustReach*edgeWindPeak(windHistory,1.75);
    int samples=int(clamp(ceil(length(traceRate)),8.,272.));
    float stepLength=rise/float(samples);
    for(int i=0;i<272;++i) {
        if(i>=samples)break;
        float age=(float(i)+.5)/float(samples);
        float activity=age<.5 ? mix(fresh,middle,smoothstep(0.,.5,age))
            : mix(middle,old,smoothstep(.5,1.,age));
        float strength=.06+2.7*pow(activity,1.45);
        float lifetime=.18+.82*pow(activity*.72+lifespan*.28,.8);
        vec2 rolled=fxRotate(roll,turn*age);
        float travel=age+curl*.18*rolled.y*sin(age*fxPi);
        vec2 offset=vec2((-wind+spread*curl*rolled.x)*age,rise*travel);
        if(gust>0.)offset.x-=gustReach*edgeWindTravel(windHistory,age*1.75)/1.75;
        float radius=width+spread*sqrt(age)*(.07+.40*expansion+.13*pockets);
        float emitter=edgeBoundary(v_uv+offset/res,radius);
        float dissipation=1.-smoothstep(lifetime*.45,lifetime,age);
        float depth=smoothstep(.15,.8,age);
        float puff=mix(front.x,back.x,depth);
        float body=mix(puff,.16*puff+1.2*wisps,smoothstep(.3,.9,age));
        body+=.12*(1.-smoothstep(0.,.18,age));
        // Normalize by the growing sampling footprint: expansion lowers
        // density instead of turning the entire swept region into a slab.
        float volume=emitter*body*dissipation*strength*stepLength/(radius+.75)*.82;
        opticalDepth+=volume;
        illuminatedDepth+=volume*mix(frontLight,backLight,depth);
    }

    float shade=illuminatedDepth/max(opticalDepth,.000001)*exp(-opticalDepth*.12);
    vec3 color=clamp(ubuf.color,0.,1.)*shade;
    float coverage=1.-exp(-opticalDepth*clamp(ubuf.density,0.,1.5)*1.4);
    fragColor=fxFinish(original,edgeOver(original,color,coverage));
}
