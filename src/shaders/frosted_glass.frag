#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    float layercake_time;
    vec2 layercake_resolution;
    float amount;
    float diffusion;
    float grain_scale;
    float frost;
    float drift;
    float speed;
    float time_offset;
    float seed;
} ubuf;
#include "background_noise.glsl"
vec4 readSource(vec2 uv) {
    // Outside the child capture is transparent, rather than repeated edge color.
    vec2 pixel=.5/max(ubuf.layercake_resolution,vec2(1));
    float inside=step(0.,uv.x)*step(uv.x,1.)*step(0.,uv.y)*step(uv.y,1.);
    return texture(source,clamp(uv,pixel,1.-pixel))*inside;
}
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 resolution=max(ubuf.layercake_resolution,vec2(1));
    float t=(ubuf.layercake_time+ubuf.time_offset)*ubuf.speed;
    vec2 p=v_uv*resolution;
    float grain=max(ubuf.grain_scale,.5);
    vec2 drift=vec2(t,-t*.73)*max(ubuf.drift,0.);
    vec2 cell=p/grain+drift;
    float n=backgroundNoise(cell,ubuf.seed);
    vec2 jitter=vec2(n-.5,backgroundNoise(cell+31.7,ubuf.seed+1.)-.5);
    float radius=clamp(ubuf.diffusion,0.,96.);
    vec2 center=v_uv+jitter*radius*.8/resolution;
    // Premultiplied accumulation prevents dark/colored fringes at alpha edges.
    vec4 scattered=vec4(0);
    for(int i=0;i<16;++i) {
        float f=float(i)+.5;
        float a=f*2.39996323+n*6.2831853;
        vec2 offset=vec2(cos(a),sin(a))*sqrt(f/16.)*radius;
        scattered+=readSource(center+offset/resolution);
    }
    scattered/=16.;
    float density=clamp(ubuf.frost,0.,1.);
    vec3 color=scattered.rgb/max(scattered.a,.000001);
    float luminance=dot(color,vec3(.2126,.7152,.0722));
    color=mix(color,vec3(luminance),density*.12);
    float surface=(n-.5)*.22* density;
    color=color*(1.-density*.08)+vec3(.84,.91,1.)*(density*.065+surface);
    scattered.rgb=clamp(color,0.,1.)*scattered.a;
    fragColor=mix(original,scattered,clamp(ubuf.amount,0.,1.))*ubuf.layercake_opacity;
}
