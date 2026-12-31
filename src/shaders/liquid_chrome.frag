#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float scale; float flow; float relief; float reflectivity; float color_retention;
    float light_angle; vec3 tint; float phase; float speed; float time_offset; float seed;
} ubuf;
#include "source_filter.glsl"
float chromeHeight(vec2 p) {
    float t=fxClock()*2.*fxPi,seed=clamp(ubuf.seed,0.,65535.);
    p+=clamp(ubuf.flow,0.,1.)*2.*vec2(backgroundNoise(p+vec2(t*.12,0),seed),backgroundNoise(p+17.-vec2(0,t*.1),seed+1.));
    return sin(p.x*1.8+t)*.45+sin(p.y*2.1-t*.83)*.35;
}
float sourceHeight(vec2 uv) {vec4 c=fxRead(uv);return c.a*(.7+.3*fxLuma(c));}
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),p=v_uv*res/clamp(ubuf.scale,8.,256.);
    vec2 slope=vec2(chromeHeight(p+vec2(.03,0))-chromeHeight(p-vec2(.03,0)),
                    chromeHeight(p+vec2(0,.03))-chromeHeight(p-vec2(0,.03)))/.06;
    vec2 d=1.5/res;
    slope+=clamp(ubuf.relief,0.,2.)*3.*vec2(sourceHeight(v_uv+vec2(d.x,0))-sourceHeight(v_uv-vec2(d.x,0)),
                    sourceHeight(v_uv+vec2(0,d.y))-sourceHeight(v_uv-vec2(0,d.y)));
    vec3 normal=normalize(vec3(-slope,1.));
    float angle=radians(clamp(ubuf.light_angle,-3600.,3600.))+fxClock()*.7;
    vec3 light=normalize(vec3(cos(angle),sin(angle),1.));
    vec3 reflected=reflect(vec3(0,0,-1),normal);
    float environment=.15+.85*pow(.5+.5*sin(reflected.y*6.+reflected.x*2.),1.6);
    float spec=pow(max(dot(normal,normalize(light+vec3(0,0,1))),0.),32.);
    vec3 sourceColor=fxStraight(original);
    vec3 metal=mix(clamp(ubuf.tint,0.,1.),sourceColor,clamp(ubuf.color_retention,0.,1.))*(.45+environment*.9)+vec3(spec*.7);
    fragColor=fxFinish(original,fxPaint(mix(sourceColor,metal,clamp(ubuf.reflectivity,0.,1.)),original.a));
}
