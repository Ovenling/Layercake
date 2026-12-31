#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float spacing; float width; float angle; float depth; float progress; float light_angle;
    float phase; float speed; float time_offset;
} ubuf;
#include "source_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0. || ubuf.progress<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float spacing=clamp(ubuf.spacing,2.,32.);
    vec2 p=fxRotate(v_uv*res,radians(ubuf.angle))/spacing;
    float tone=fxLuma(original),width=clamp(ubuf.width,.05,1.);
    float thickness=width*mix(.45,.1,tone),aa=min(.2,.65/spacing);
    float distance=abs(fract(p.y)-.5);
    float hatch=1.-smoothstep(max(0.,thickness-aa),thickness+aa,distance);
    float crossDistance=abs(fract(p.x*.866+p.y*.5)-.5);
    float crossHatch=(1.-smoothstep(.08,.08+aa,crossDistance))*(1.-smoothstep(.15,.55,tone));
    float groove=max(hatch,crossHatch);
    float light=radians(ubuf.light_angle)+fxClock()*2.*fxPi;
    float rim=exp(-pow((distance-thickness)/max(aa,.02),2.))*cos(light-radians(ubuf.angle));
    float depth=clamp(ubuf.depth,0.,1.);
    vec3 color=fxStraight(original)*(1.-groove*(.35+.5*depth))+vec3(rim*.24*depth);
    float progress=clamp(ubuf.progress,0.,1.);
    float drawn=progress>=1.?1.:1.-smoothstep(progress-.025,progress+.025,v_uv.x);
    float resolved=smoothstep(1.,3.,spacing);
    fragColor=fxFinish(original,mix(original,fxPaint(color,original.a),drawn*resolved));
}
