#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float width; float crust; float turbulence; float heat; float bubbles;
    vec3 color; vec3 hot_color; float seed; float speed; float phase; float time_offset;
} ubuf;
#include "border_ribbons.glsl"

vec4 borderLavaSurface(vec2 p,float turbulence,float seed) {
    vec2 warp=vec2(backgroundNoise(p*.8,seed+13.),backgroundNoise(p*.8+7.3,seed+17.))-.5;
    p+=warp*(.2+1.2*turbulence);
    vec2 cell=floor(p),local=fract(p);
    float first=10.,second=10.;vec2 nearest=vec2(0.);float selected=0.;
    for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x) {
        vec2 offset=vec2(float(x),float(y)),key=cell+offset;
        vec2 center=offset+vec2(.18)+vec2(backgroundHash(key,seed+23.),
            backgroundHash(key,seed+29.))*.64-local;
        float distance=dot(center,center);
        if(distance<first) {second=first;first=distance;nearest=center;selected=backgroundHash(key,seed+31.);}
        else second=min(second,distance);
    }
    float gap=sqrt(second)-sqrt(first);
    float grain=backgroundNoise(p*3.4,seed+37.);
    float bubbleRadius=.12+.07*selected;
    float bubble=borderStroke(length(nearest)-bubbleRadius,.035,.028)*smoothstep(.52,.82,selected);
    return vec4(gap,grain,bubble,sqrt(first));
}

vec3 lavaColor(vec4 surface,float crust,float heat,float bubbles,vec3 tint,vec3 hot) {
    float fissure=1.-smoothstep(.045,.19,surface.x);
    float plate=smoothstep(.10,.35,surface.x)*smoothstep(.15,.7,surface.y);
    float cooling=clamp(crust*plate*1.55,0.,.96);
    vec3 molten=mix(tint,hot,heat*(.12+.48*fissure))*(.91+.16*surface.y);
    vec3 basalt=mix(tint*.085,vec3(.065,.045,.035),.6)*(.55+.75*surface.y);
    molten=mix(molten,basalt,cooling);
    return mix(molten,hot,surface.z*bubbles*(.42+.5*heat));
}

vec3 lavaPlane(vec2 p,vec2 direction,float scale,float travel,float cycle,float blend,
    float turbulence,float crust,float heat,float bubbles,float seed,vec3 tint,vec3 hot) {
    vec4 first=borderLavaSurface((p-direction*(cycle-.5)*travel)/scale,turbulence,seed);
    vec4 second=borderLavaSurface((p-direction*(fract(cycle+.5)-.5)*travel)/scale,turbulence,seed);
    return lavaColor(mix(second,first,blend),crust,heat,bubbles,tint,hot);
}

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float width=clamp(ubuf.width,4.,28.),halfWidth=width*.5;
    vec2 p=v_uv*fxResolution();
    WaterEdgeBand band=waterBand(p,halfWidth+2.);
    float aa=clamp(.6*fwidth(min(abs(band.distance),halfWidth+2.)),.65,1.);
    if(band.strength<=.001) {fragColor=original*ubuf.layercake_opacity;return;}
    float body=borderRibbonBody(band.distance,halfWidth,aa);
    if(body<=0.) {fragColor=original*ubuf.layercake_opacity;return;}

    float seed=clamp(ubuf.seed,0.,65535.),clock=fxClock();
    float turbulence=clamp(ubuf.turbulence,0.,1.),crust=clamp(ubuf.crust,0.,1.);
    float heat=clamp(ubuf.heat,0.,1.),bubbles=clamp(ubuf.bubbles,0.,1.);
    float cycle=fract(clock*.33+backgroundHash(vec2(4.,8.),seed+43.));
    float blend=.5-.5*cos(cycle*2.*fxPi);
    float scale=max(7.,width*.68),travel=max(25.,width*3.5);
    vec3 tint=clamp(ubuf.color,0.,1.),hot=clamp(ubuf.hot_color,0.,1.);
    vec2 gradient=borderGradient(p,max(5.,width*.75));
    vec2 flow=vec2(-gradient.y,gradient.x),weights=flow*flow;
    // Each surface is translated rigidly. Blend finished colors at a bend;
    // rotating displacement coordinates would fold the texture at corners.
    vec3 horizontal=lavaPlane(p,vec2(sign(flow.x),0.),scale,travel,cycle,blend,
        turbulence,crust,heat,bubbles,seed,tint,hot);
    vec3 vertical=lavaPlane(p,vec2(0.,sign(flow.y)),scale,travel,cycle,blend,
        turbulence,crust,heat,bubbles,seed,tint,hot);
    vec3 still=lavaColor(borderLavaSurface(p/scale,turbulence,seed),crust,heat,bubbles,tint,hot);
    vec3 molten=(horizontal*weights.x+vertical*weights.y+still*.012)/(weights.x+weights.y+.012);
    float bank=borderStroke(abs(band.distance)-halfWidth*.8,.6,.6);
    molten=mix(molten,mix(tint,hot,.36+.4*heat),bank*(.2+.27*heat));
    float centerHeat=1.-pow(clamp(abs(band.distance)/halfWidth,0.,1.),.7);
    molten=mix(molten,hot,centerHeat*heat*.1);
    fragColor=fxFinish(original,edgeOver(original,molten,body*band.strength*.98));
}
