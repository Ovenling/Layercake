#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float pitch; float radius; float brightness; float glow; float scan; float scan_width;
    float angle; float phase; float speed; float time_offset;
} ubuf;
#include "source_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float pitch=clamp(ubuf.pitch,3.,64.),angle=radians(clamp(ubuf.angle,-3600.,3600.));
    vec2 res=fxResolution(),p=fxRotate((v_uv-.5)*res,-angle)/pitch;
    vec2 local=fract(p)-.5,center=fxRotate((floor(p)+.5)*pitch,angle)/res+.5;
    vec4 sampled=fxRead(center);
    vec3 color=sampled.a>.000001?fxStraight(sampled):fxStraight(original);
    float radius=clamp(ubuf.radius,.12,.48),distance=length(local),aa=.65/pitch;
    float mask=1.-smoothstep(radius-aa,radius+aa,distance);
    float glow=clamp(ubuf.glow,0.,1.);
    float halo=exp(-pow(max(distance-radius,0.)/(.07+glow*.2),2.))*glow*.3;
    float scanDistance=abs(fract(dot(v_uv-.5,vec2(-sin(angle),cos(angle)))-fxClock())-.5);
    float scanWidth=clamp(ubuf.scan_width,.02,1.)*.5;
    float sweep=1.-smoothstep(scanWidth*.65,scanWidth,scanDistance);
    float scan=clamp(ubuf.scan,0.,1.);
    float dome=clamp(1.-distance*distance/(radius*radius),0.,1.);
    float energy=(mask*(.65+.35*dome)+halo)*clamp(ubuf.brightness,0.,3.)*(1.-scan*.45+scan*sweep*1.2);
    fragColor=fxFinish(original,fxPaint(color*(.035+energy),original.a));
}
