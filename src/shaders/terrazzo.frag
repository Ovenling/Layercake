#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float size; float density; float polish;
    vec3 accent_color;
    float speed; float seed; float phase; float time_offset;
} ubuf;
#include "surface_cells.glsl"

vec3 aggregate(vec3 base, vec4 original, vec2 pixel, float angle, float size, float seed, float light) {
    vec2 p=fxRotate(pixel,angle)/size;
    vec2 cell=floor(p);
    float h=backgroundHash(cell,seed);
    float variant=backgroundHash(cell,seed+1.);
    vec2 offset=vec2(backgroundHash(cell,seed+2.),backgroundHash(cell,seed+3.))-.5;
    vec2 q=fxRotate(fract(p)-.5-.21*offset,h*2.*fxPi);
    // Clip a slanted face and two unlike corners off a little stone.
    float radius=.18+.13*variant;
    float d=max(abs(q.x)-radius,abs(q.y)-radius*.72);
    d=max(d,dot(q,vec2(.75,.66))-radius*.67);
    d=max(d,dot(q,vec2(-.84,.54))-radius*.84);
    d=max(d,dot(q,vec2(.17,-.98))-radius*.54);
    float chip=1.-smoothstep(-.6,.6,d*size);
    float density=clamp(ubuf.density,0.,1.);
    chip*=smoothstep(h,h+.05,density*1.05);
    if(chip<=0.) return base;
    vec2 site=fxRotate((cell+.5+.21*offset)*size,-angle);
    vec3 dye=surfaceDye(site,vec2(.1*size,0.),vec2(0.,.1*size),original);
    vec3 stone=mix(dye*.36,dye*.37+vec3(.62,.60,.54),step(.4,variant));
    if(variant>.76) stone=mix(dye,clamp(ubuf.accent_color,0.,1.),.88);
    stone+=light*(.25+.75*variant);
    return mix(base,stone,chip);
}

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0. || original.a<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float size=clamp(ubuf.size,10.,120.), seed=clamp(ubuf.seed,0.,65535.);
    vec2 pixel=v_uv*fxResolution();
    float t=fxClock()*2.*fxPi;
    float ray=dot(v_uv,vec2(.72,.28))-.5-.54*sin(t);
    float light=exp(-48.*ray*ray)*clamp(ubuf.polish,0.,1.)*.38;
    vec3 dye=fxStraight(original);
    float speckles=backgroundHash(pixel,seed)-.5;
    vec3 base=dye*.79+vec3(.15,.12,.1)+speckles*.08+light*.36;
    vec3 color=aggregate(base,original,pixel,0.,size,seed+1.,light);
    color=aggregate(color,original,pixel,.8,size*.48,seed+5.,light);
    color=aggregate(color,original,pixel,-.5,size*.27,seed+9.,light);
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
