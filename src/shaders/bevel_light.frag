#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float width; float depth; float gloss; float detail; float light_angle;
    float phase; float speed; float time_offset;
} ubuf;
#include "source_filter.glsl"
float heightAt(vec2 uv) {
    vec4 c=fxRead(uv);return c.a*(.75+.25*clamp(ubuf.detail,0.,1.)*fxLuma(c));
}
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 d=vec2(clamp(ubuf.width,1.,32.))/fxResolution();
    vec2 slope=vec2(heightAt(v_uv+vec2(d.x,0))-heightAt(v_uv-vec2(d.x,0)),
                    heightAt(v_uv+vec2(0,d.y))-heightAt(v_uv-vec2(0,d.y)));
    float depth=clamp(ubuf.depth,0.,2.),angle=radians(ubuf.light_angle)+fxClock()*2.*fxPi;
    vec3 n=normalize(vec3(-slope*depth*1.6,1.));
    vec3 light=normalize(vec3(cos(angle),sin(angle),.8));
    float edge=clamp(length(slope)*3.,0.,1.);
    float shine=pow(max(dot(n,normalize(light+vec3(0,0,1))),0.),mix(4.,24.,clamp(ubuf.gloss,0.,1.)));
    vec3 color=fxStraight(original)*(1.+.65*depth*(dot(n,light)-light.z));
    color+=vec3(1)*shine*edge*clamp(ubuf.gloss,0.,1.)*depth;
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
