#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float width;
    float reach;
    float branching;
    float flicker;
    float glow;
    float scale;
    float intensity;
    vec3 color;
    float seed;
    float speed;
    float phase;
    float time_offset;
    float envelope;
} ubuf;
#include "edge_filter.glsl"
float lightningNoise(vec2 p,float seed) {
    vec2 cell=floor(p),f=fract(p);
    // Linear interpolation preserves the sharp changes of direction in a leader.
    return mix(mix(backgroundHash(cell,seed),backgroundHash(cell+vec2(1,0),seed),f.x),
        mix(backgroundHash(cell+vec2(0,1),seed),backgroundHash(cell+vec2(1,1),seed),f.x),f.y);
}
vec2 lightningLeader(vec2 p,float seed) {
    vec2 coarse=vec2(lightningNoise(p,seed),lightningNoise(p+31.,seed+19.));
    vec2 medium=vec2(lightningNoise(p*2.17+9.,seed+41.),lightningNoise(p*2.17+47.,seed+53.));
    vec2 fine=vec2(lightningNoise(p*5.13+17.,seed+73.),lightningNoise(p*5.13+63.,seed+89.));
    return clamp(((coarse*.62+medium*.26+fine*.12)*2.-1.)*1.7,-1.,1.);
}
vec2 lightningFilament(vec2 uv,float radius,float glow) {
    float core=edgeBoundary(uv,radius),halo=0.;
    if(glow>0.) {
        // Bloom belongs to the displaced filament, not to the source perimeter.
        for(int i=1;i<=5;++i) {
            float ring=float(i);
            halo+=edgeBoundary(uv,radius+ring*1.5)*exp(-ring*ring*.12)*.28;
        }
    }
    return vec2(core,halo*glow);
}
vec4 lightningEnvelope(vec4 original) {
    vec2 res=fxResolution(),p=v_uv*res;
    float width=clamp(ubuf.width,.5,4.),reach=clamp(ubuf.reach,0.,20.);
    float scale=clamp(ubuf.scale,8.,64.),seed=clamp(ubuf.seed,0.,65535.);
    float clock=fxClock()*5.5+.42,glow=clamp(ubuf.glow,0.,1.);
    vec2 q=p/length(vec2(scale,reach*2.8));
    // Continuous flow reshapes the entire contour between frames. It has no
    // burst gate or epoch reseeding, so there are no dark spatial segments.
    vec2 flow=q+vec2(clock*.83,-clock*.61);
    vec2 jitter=lightningLeader(flow,seed+233.)*reach;
    float pulse=1.-clamp(ubuf.flicker,0.,1.)*(.18+.26*backgroundNoise(q*1.7+clock*.9,seed+251.));
    vec2 light=lightningFilament(v_uv+jitter/res,.14+width*.44,glow)*pulse;
    vec2 companion=lightningLeader(q+vec2(-clock*.57,clock*.94),seed+277.)*reach*.72;
    light+=lightningFilament(v_uv+companion/res,.12+width*.28,glow*.65)*pulse*.62;
    // A fine attached corona keeps every true edge energized even where a
    // moving leader crosses the capture boundary or pulls away from a corner.
    light.x+=edgeBoundary(v_uv,.35+width*.25)*.32*pulse;

    float branching=clamp(ubuf.branching,0.,1.);
    if(branching>0. && reach>0.) {
        float along=dot(q,vec2(.8,.6))/3.2+clock*.24;
        float cell=floor(along),u=fract(along);
        float forkSeed=seed+backgroundHash(vec2(cell,7.),seed+293.)*251.;
        float end=.54+.3*backgroundHash(vec2(cell,11.),forkSeed);
        float progress=clamp((u-.12)/(end-.12),0.,1.);
        float fork=smoothstep(.1,.18,u)*(1.-smoothstep(end-.12,end,u));
        float angle=backgroundHash(vec2(cell,19.),forkSeed)*2.*fxPi;
        vec2 direction=vec2(cos(angle),sin(angle));
        vec2 split=(direction+lightningLeader(flow*1.71,forkSeed)*.34)*reach*1.6*progress;
        float tip=sqrt(max(1.-progress,0.));
        vec2 branch=lightningFilament(v_uv+(jitter+split)/res,
            (.12+width*.32)*mix(.18,1.,tip),glow*.7);
        light+=branch*fork*tip*pulse*branching*1.2;
    }
    float core=light.x*4.2;
    float energy=(core+light.y)*clamp(ubuf.intensity,0.,2.);
    vec3 color=mix(clamp(ubuf.color,0.,1.),vec3(.98,.99,1.),smoothstep(.18,.9,core)*.91);
    return edgeOver(original,color,energy);
}
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0. || ubuf.intensity<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float envelope=clamp(ubuf.envelope,0.,1.);
    if(envelope>=1.) {fragColor=fxFinish(original,lightningEnvelope(original));return;}
    vec2 res=fxResolution(),p=v_uv*res;
    float width=clamp(ubuf.width,.5,4.),reach=clamp(ubuf.reach,0.,20.);
    float scale=clamp(ubuf.scale,8.,64.),seed=clamp(ubuf.seed,0.,65535.);
    float clock=fxClock()*5.5+.42;
    // A smooth lower bound avoids folded contours at high reach while retaining
    // a visible scale response even when the displacement sets the spacing.
    float spacing=length(vec2(scale,reach*2.8)),glow=clamp(ubuf.glow,0.,1.);
    vec2 q=p/spacing;

    // One spatially continuous path is held for a whole burst. Local ignition
    // may be delayed, but every discharge fades before the shared epoch ends;
    // a per-pixel epoch would cut the filament where adjacent seeds disagree.
    float epoch=floor(clock);
    float age=fract(clock)-backgroundNoise(q*.44+5.,seed+101.)*.27;
    float eventSeed=seed+mod(epoch,4096.)*17.;
    float flash=max(exp(-max(age-.075,0.)*8.),.8*exp(-abs(age-.29)*23.));
    flash*=smoothstep(0.,.035,age)*(1.-smoothstep(.52,.65,age));
    float quiet=pow(1.-clamp(ubuf.flicker,0.,1.),5.);
    float pulse=mix(quiet,1.,flash);
    float activity=backgroundNoise(q*.56+13.,eventSeed+127.);
    float arc=smoothstep(.34,.51,activity);
    float taper=smoothstep(0.,.55,arc);

    // The displacement returns to zero at an arc's ends, anchoring it to the
    // real alpha boundary. No separate geometry can light an empty source.
    vec2 jitter=lightningLeader(q,eventSeed)*reach*arc*arc;
    float radius=(.14+width*.44)*mix(.25,1.,taper);
    vec2 light=lightningFilament(v_uv+jitter/res,radius,glow)*arc*pulse;

    float branching=clamp(ubuf.branching,0.,1.);
    if(branching>0. && reach>0.) {
        float along=dot(q,vec2(.8,.6))/3.2+backgroundHash(vec2(epoch,3.),seed+149.);
        float cell=floor(along),u=fract(along);
        float forkSeed=eventSeed+backgroundHash(vec2(cell,7.),seed+163.)*251.;
        float end=.54+.3*backgroundHash(vec2(cell,11.),forkSeed);
        float progress=clamp((u-.12)/(end-.12),0.,1.);
        float fork=smoothstep(.1,.18,u)*(1.-smoothstep(end-.12,end,u));
        float angle=backgroundHash(vec2(cell,19.),forkSeed)*2.*fxPi;
        vec2 direction=vec2(cos(angle),sin(angle));
        // A fork shares the parent displacement at its root and diverges only
        // afterward; both its width and emission disappear at the free tip.
        vec2 split=(direction+lightningLeader(q*1.71,forkSeed)*.34)*reach*1.6*progress;
        float tip=sqrt(max(1.-progress,0.));
        float forkRadius=(.12+width*.32)*mix(.18,1.,tip);
        vec2 branch=lightningFilament(v_uv+(jitter+split)/res,forkRadius,glow*.7);
        light+=branch*fork*tip*arc*pulse*branching*1.2;
    }

    float core=light.x*4.2;
    float energy=(core+light.y)*clamp(ubuf.intensity,0.,2.);
    vec3 color=mix(clamp(ubuf.color,0.,1.),vec3(.98,.99,1.),smoothstep(.18,.9,core)*.91);
    vec4 result=edgeOver(original,color,energy);
    if(envelope>0.)result=mix(result,lightningEnvelope(original),envelope);
    fragColor=fxFinish(original,result);
}
