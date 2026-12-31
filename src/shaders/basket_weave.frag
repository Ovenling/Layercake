#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float size; float angle; float relief; float warmth;
    float speed; float seed; float phase; float time_offset;
} ubuf;
#include "surface_cells.glsl"

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0. || original.a<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float angle=radians(clamp(ubuf.angle,-3600.,3600.));
    float size=clamp(ubuf.size,7.,100.);
    vec2 p=fxRotate(v_uv*fxResolution(),-angle)/size;

    // Each pair of flat reeds passes over two opposing pairs, then under
    // two more. Stagger the crossings by one pair on each successive row.
    float stepIndex=mod(floor(p.x)-floor(p.y),4.);
    bool vertical=stepIndex>=2.;
    vec2 q=vertical?p.yx:p;
    float halfIndex=vertical?3.-stepIndex:stepIndex;
    float along=(fract(q.x)+halfIndex)*.5;
    // Both tiles of a visible run use the same midpoint. The two reeds
    // beside one another have distinct centers a half tile apart.
    vec2 center=vec2(floor(q.x)-halfIndex+1.,(floor(q.y*2.)+.5)*.5);
    vec2 site=fxRotate((vertical?center.yx:center)*size,angle);
    vec2 axis=fxRotate(vertical?vec2(0.,1.):vec2(1.,0.),angle)*size;
    vec3 fiberColor=surfaceDye(site,axis*.7,vec2(-axis.y,axis.x)*.16,original);
    float side=fract(q.y*2.)*2.-1.;
    float aa=2./size;
    float coverage=1.-smoothstep(.88-aa,.88+aa,abs(side));
    float crest=sin(along*fxPi);
    float seed=clamp(ubuf.seed,0.,65535.);
    float straw=backgroundHash(vec2(floor(q.y*2.),vertical?1.:0.),seed);
    float fiber=backgroundNoise(vec2(q.x*.7,q.y*size*.66),seed+1.);
    float t=fxClock()*2.*fxPi+(vertical?.5*fxPi:0.);
    vec3 normal=normalize(vec3(-.44*cos(along*fxPi),.46*side,1.));
    vec3 light=normalize(vec3(cos(t),sin(t),1.6));
    float diffuse=max(0.,dot(normal,light));
    float shade=.34+.48*diffuse+.17*crest+.16*straw+.15*(fiber-.5);
    float relief=clamp(ubuf.relief,0.,1.);
    shade=mix(1.,mix(.28,shade,coverage),relief);
    float tone=dot(fiberColor,vec3(.2126,.7152,.0722));
    vec3 strawColor=mix(vec3(.20,.08,.034),vec3(1.,.84,.52),tone);
    vec3 dye=mix(fiberColor,strawColor,clamp(ubuf.warmth,0.,1.));
    vec3 color=dye*shade+vec3(1.,.81,.43)*pow(diffuse,12.)*.22*coverage*relief;
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
