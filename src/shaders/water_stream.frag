#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float width; float ripples; float foam; float turbulence; float depth;
    vec3 color; vec3 foam_color; float seed; float speed; float phase; float time_offset;
} ubuf;
#include "water_edge.glsl"

// Surface fields use world coordinates stretched across the ribbon. This
// leaves long connected streaks along its tangent, including around holes.
// A curl is contained inside its cell, so cell changes cannot cut its stroke.
vec4 waterSurface(vec2 q,float scale,float turbulence,float seed) {
    vec2 coarse=q/(scale*1.9);
    vec2 warp=vec2(backgroundNoise(coarse,seed+11.),
        backgroundNoise(coarse+vec2(7.2,3.4),seed+23.))-.5;
    vec2 surface=q/scale+warp*(.15+1.15*turbulence);
    float broad=backgroundNoise(surface,seed+31.);
    float fine=backgroundNoise(surface*2.7+vec2(5.3,2.1),seed+37.);
    float ridge=1.-smoothstep(.045,.16,abs(broad+.16*(fine-.5)-.53));
    float broken=backgroundNoise(surface*.61+vec2(3.7,8.2),seed+41.);

    vec2 cell=floor(surface*.59),local=fract(surface*.59)-.5;
    float random=backgroundHash(cell,seed+47.);
    local-=vec2(backgroundHash(cell,seed+53.),backgroundHash(cell,seed+59.))*.12-.06;
    local=fxRotate(local,random*2.*fxPi);
    float radius=length(local);
    float angle=radius>.0001?atan(local.y,local.x)+fxPi:0.;
    float spiralRadius=.065+.032*angle;
    float curlDistance=abs(radius-spiralRadius);
    float curl=(1.-smoothstep(.013,.035,curlDistance))
        *smoothstep(.22,.7,angle)*(1.-smoothstep(5.5,6.1,angle))
        *(1.-smoothstep(.28,.34,radius))*smoothstep(.61,.83,random);
    return vec4(broad,ridge,broken,curl);
}

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float width=clamp(ubuf.width,2.,28.),halfWidth=width*.5;
    vec2 p=v_uv*fxResolution();
    // The ribbon is centered on the contour. The extra two pixels cover its
    // antialiasing and find borders without growing the nominal water width.
    WaterEdgeBand band=waterBand(p,halfWidth+2.);
    // Evaluate derivatives before branching so neighbouring empty fragments
    // still contribute finite pixel footprints at the outer antialiased bank.
    float aa=clamp(.6*fwidth(min(abs(band.distance),halfWidth+2.)),.65,1.);
    if(band.strength<=.001) {fragColor=original*ubuf.layercake_opacity;return;}
    float body=1.-smoothstep(halfWidth-aa,halfWidth+aa,abs(band.distance));
    if(body<=0.) {fragColor=original*ubuf.layercake_opacity;return;}

    float ripples=clamp(ubuf.ripples,0.,1.),foam=clamp(ubuf.foam,0.,1.);
    float turbulence=clamp(ubuf.turbulence,0.,1.),depth=clamp(ubuf.depth,0.,1.);
    float seed=clamp(ubuf.seed,0.,65535.),clock=fxClock();
    vec2 normal=band.normal,tangent=vec2(-normal.y,normal.x);
    float across=clamp(band.distance/halfWidth,-1.,1.);

    // Two smoothly cross-faded local advections prevent a wrapped texture
    // jump and keep texture coordinates bounded for arbitrary clock seeking.
    // Each sample moves along the local contour, never down the canvas.
    float cycle=fract(clock*.65+backgroundHash(vec2(3.,7.),seed+61.));
    float secondCycle=fract(cycle+.5);
    float blend=.5-.5*cos(cycle*2.*fxPi);
    float travel=max(20.,width*4.);
    float scale=max(7.,width*1.5);
    vec2 field=p+normal*band.distance*2.6;
    vec4 first=waterSurface(field-tangent*(cycle-.5)*travel,scale,turbulence,seed);
    vec4 second=waterSurface(field-tangent*(secondCycle-.5)*travel,scale,turbulence,seed);
    vec4 surface=mix(second,first,blend);

    vec3 tint=clamp(ubuf.color,0.,1.),foamTint=clamp(ubuf.foam_color,0.,1.);
    float shallow=pow(abs(across),.75);
    vec3 water=tint*(1.-depth*.48*(1.-shallow));
    // A darker central channel and two fine menisci give the filled ribbon
    // volume even with ripples and foam disabled.
    float bank=1.-smoothstep(.06,.23,abs(abs(across)-.79));
    float light=.55+.45*dot(normal,normalize(vec2(-.55,-.85)));
    vec3 reflection=mix(tint,vec3(1.),.5);
    water=mix(water,reflection,bank*depth*(.18+.13*light));
    water*=1.+ripples*(surface.x-.5)*(.25+.35*depth);
    float crest=surface.y*ripples*(.16+.19*shallow);
    water=mix(water,reflection,crest);

    // Broken edge froth and rare open curls ride the same field as the
    // ripples. They change the surface color, never punch gaps in the water.
    float foamPatch=smoothstep(.66-.22*foam,.85-.12*foam,surface.z);
    float bankFoam=bank*foamPatch*(.25+.35*turbulence);
    float crestFoam=surface.y*foamPatch*smoothstep(.54,.78,surface.x)*.55;
    float eddy=surface.w*(.35+.65*turbulence);
    float froth=foam*clamp(bankFoam+crestFoam+eddy,0.,1.);
    water=mix(water,foamTint,froth);

    // Adding water preserves all source coverage. Only alpha differences
    // can create a band, so empty inputs and internal RGB edges stay empty.
    float coverage=body*band.strength*.96;
    fragColor=fxFinish(original,edgeOver(original,water,coverage));
}
