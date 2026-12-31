#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float size; float tilt; float wavelength; float angle; float gloss;
    float phase; float speed; float time_offset; float seed;
} ubuf;
#include "source_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float size=clamp(ubuf.size,2.,96.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*fxResolution()/size,cell=floor(p),local=fract(p)-.5;
    vec2 direction=vec2(cos(radians(ubuf.angle)),sin(radians(ubuf.angle)));
    float delay=dot(cell,direction)/clamp(ubuf.wavelength,1.,64.)+.08*backgroundHash(cell,seed);
    float theta=sin((fxClock()-delay)*2.*fxPi)*clamp(ubuf.tilt,0.,3.14159);
    float c=cos(theta),face=max(abs(c),.03);
    vec2 disc=vec2(local.x/face,local.y);
    float radius=length(disc),aa=.7/(size*face);
    float mask=(1.-smoothstep(.44-aa,.44+aa,radius))*min(1.,face*size);
    vec2 samplePixel=(cell+.5+disc)*size;
    vec4 sampled=fxRead(samplePixel/fxResolution());
    vec3 normal=normalize(vec3(sin(theta)+disc.x*.8,disc.y*.8,abs(c)));
    vec3 light=normalize(vec3(-.45,-.55,1.));
    float gloss=clamp(ubuf.gloss,0.,1.);
    float spec=pow(max(dot(normal,normalize(light+vec3(0,0,1))),0.),mix(12.,80.,gloss));
    vec3 color=mix(fxStraight(original),fxStraight(sampled),smoothstep(.01,.1,sampled.a));
    color*=.35+.65*max(dot(normal,light),0.);
    if(c<0.)color*=.55;
    color+=vec3(.95,.98,1)*spec*gloss;
    // The original coverage clips the mosaic; a reflection never fills a hole.
    vec4 sequins=fxPaint(color,original.a*mask);
    fragColor=fxFinish(original,mix(original,sequins,smoothstep(2.,4.,size)));
}
