#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float height;
    float width;
    float turbulence;
    float wind;
    float gust;
    float gust_frequency;
    float gust_duration;
    float intensity;
    vec3 color;
    vec3 core_color;
    float seed;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "edge_filter.glsl"
#include "edge_wind.glsl"
vec2 fireFuel(vec2 emitter,float clock,float seed) {
    // Fuel belongs to the emitting contour. Broad, slowly evolving patches
    // leave weak stretches between clusters; separate local pulses let a
    // cluster carry short tongues and occasional much taller bursts together.
    float cluster=backgroundNoise(emitter/vec2(64.,91.)+vec2(clock*.13,-clock*.09),seed+3.);
    float tongue=backgroundNoise(emitter/vec2(17.,39.)+vec2(-clock*.31,clock*.43)+cluster*.9,seed+67.);
    float pulse=backgroundNoise(emitter/vec2(37.,57.)+vec2(clock*.17,clock*.29)+11.7,seed+79.);
    float ignition=smoothstep(.25,.76,cluster*.8+tongue*.2);
    float localStrength=pow(smoothstep(.15,.85,tongue),.7);
    float burst=smoothstep(.52,.84,pulse);
    float lifetime=.045+.64*pow(ignition,.7)*(.28+.72*localStrength)+.30*ignition*burst;
    float strength=.012+ignition*ignition*(.20+1.8*localStrength+.8*burst);
    return vec2(strength,lifetime);
}
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0. || ubuf.intensity<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),p=v_uv*res;
    float height=clamp(ubuf.height,4.,96.),width=clamp(ubuf.width,.5,4.);
    float clock=fxClock(),seed=clamp(ubuf.seed,0.,65535.),turbulence=clamp(ubuf.turbulence,0.,1.);
    float wind=clamp(ubuf.wind,-48.,48.),gust=clamp(ubuf.gust,0.,1.);
    EdgeWind windHistory=EdgeWind(vec3(0.),vec3(0.),vec3(0.),vec3(0.));
    if(gust>0.)windHistory=edgeWind(clock,seed,ubuf.gust_frequency,ubuf.gust_duration);
    float gustReach=height*.95*gust/.94;
    vec2 flow=p/vec2(25.,height*.7)+vec2(-clock*.12,clock*2.);
    // Carry the reaction field with the same wind as the back-traced gas.
    if(gust>0.)flow.x-=gustReach*edgeWindTravel(windHistory,.415)/25.;
    vec2 roll=vec2(backgroundFbm(flow,seed),backgroundFbm(flow+29.,seed+11.))-.5;
    // Stretch the moving reaction field into ribbons. Shared displacement
    // bends their hot interiors and translucent surfaces together.
    vec2 advected=flow+vec2(roll.x,roll.y*.6)*turbulence*1.7;
    float billow=backgroundFbm(advected*vec2(1.25,.95),seed+23.);
    float filament=backgroundFbm(advected*vec2(3.2,1.4)+7.,seed+41.);
    float surface=billow*.65+filament*.35;
    float core=smoothstep(.3,.76,filament*.8+billow*.2);
    float remaining=1.,opticalDepth=0.,heat=0.;
    // Backtrace through the rising fluid to the first contributing contour.
    // Front-to-back weights avoid turning a vertical edge into many stacked
    // opaque emitters, and retain partially transparent/narrow source features.
    for(int i=0;i<48;++i) {
        float age=(float(i)+.5)/48.;
        float curl=sin(age*5.8-clock*2.+p.x*.045+roll.y*3.5);
        float sway=(roll.x*height*.24+curl*(height*.065+3.)*smoothstep(0.,.65,age))*turbulence;
        vec2 offset=vec2((-wind+sway)*age,height*age);
        // Rising gas remembers when it left the source. The concave travel
        // time accelerates older packets, allowing a tongue to keep rising
        // while its root weakens instead of fading the whole extrusion.
        float travelTime=age*(.94-.22*age);
        if(gust>0.)offset.x-=gustReach*edgeWindTravel(windHistory,travelTime);
        vec2 fuel=fireFuel(p+offset,clock-travelTime,seed);
        float spent=clamp(age/fuel.y,0.,1.),consumed=1.-spent;
        float pockets=smoothstep(.18+spent*.20,.78+spent*.10,surface+consumed*.10);
        float reaction=pow(consumed,.72)*pockets*(.55+.65*billow)*fuel.x;
        float temperature=clamp(pow(consumed,.65)*(.4+.5*core+.1*min(fuel.x,1.)),0.,1.);
        float boundary=edgeBoundary(v_uv+offset/res,width*(1.+age*.2));
        float hit=remaining*boundary;
        opticalDepth+=hit*reaction;
        heat+=hit*reaction*temperature;
        remaining*=1.-boundary;
    }
    float temperature=heat/max(opticalDepth,.000001);
    float intensity=clamp(ubuf.intensity,0.,2.);
    float coverage=1.-exp(-opticalDepth*3.4*intensity);
    vec3 tint=clamp(ubuf.color,0.,1.);
    vec3 cool=tint*vec3(1.,.42,.14),warm=pow(tint,vec3(.6));
    // Normalize against the original ivory core so default colors stay exact,
    // while authored core colors also tint the broader hot flame interiors.
    vec3 coreTint=clamp(ubuf.core_color,0.,1.);
    vec3 hot=pow(tint,vec3(.3,.2,.65))*(coreTint/vec3(1.,.98,.86));
    vec3 color=mix(cool,warm,smoothstep(.06,.42,temperature));
    color=mix(color,hot,smoothstep(.42,.88,temperature));
    color=mix(color,coreTint,smoothstep(.9,.995,temperature)*.65);
    float ember=edgeBoundary(v_uv,width+1.5)*(.035+.07*billow)*intensity*min(fireFuel(p,clock,seed).x,1.);
    vec4 lit=edgeOver(original,tint,ember);
    fragColor=fxFinish(original,edgeOver(lit,color,coverage));
}
