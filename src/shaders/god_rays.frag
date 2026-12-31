#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float reach; float width; float density; float spread; float center_x; float center_y; float intensity; float shimmer;
    vec3 color; float seed; float speed; float phase; float time_offset;
} ubuf;
#include "border_atmosphere.glsl"

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0. || ubuf.intensity<=0. || original.a<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),p=v_uv*res;
    vec2 center=clamp(vec2(ubuf.center_x,ubuf.center_y),vec2(0.),vec2(1.))*res;
    vec2 delta=p-center;
    float radius=length(delta);
    if(radius<=.0001) {fragColor=original*ubuf.layercake_opacity;return;}
    float reach=clamp(ubuf.reach,12.,144.),width=clamp(ubuf.width,3.,24.);
    float density=clamp(ubuf.density,.1,1.),spread=clamp(ubuf.spread,0.,1.);
    float clock=fxClock(),seed=clamp(ubuf.seed,0.,65535.);
    // Every border sends light toward the same center. Spread changes the
    // angular fan width, never the strictly radial direction of its trace.
    vec2 outward=delta/radius;
    float sourceEdge=atmosphereRay(p,outward,reach,.55);
    if(sourceEdge<=.00001) {fragColor=original*ubuf.layercake_opacity;return;}
    float shimmer=clamp(ubuf.shimmer,0.,1.);
    float drift=clock*.38;
    float referenceRadius=max(length(max(center,res-center)),1.);
    float fanWidth=width*mix(1.,2.5,spread);
    // A circular noise domain is continuous through atan's branch cut and
    // constant along each ray. Width is measured at the capture's outer radius.
    vec2 circle=outward*(referenceRadius/fanWidth);
    float broad=backgroundNoise(circle+vec2(drift,drift*.37),seed+17.);
    float narrow=backgroundNoise(circle/.38+vec2(4.7+drift*.71,9.2-drift*.23),seed+31.);
    float shafts=smoothstep(.70-density*.38,.92-density*.3,broad);
    shafts*=.55+.45*narrow;
    float flicker=.72+.28*sin(clock*2.7+dot(circle,vec2(.82,.57))/1.9+seed*.019);
    float coverage=sourceEdge*(.035+shafts*.92)*mix(1.,flicker,shimmer)*clamp(ubuf.intensity,0.,1.5);
    // Fade the final two pixels so the undefined angle at the center cannot
    // leave a bright point or a direction-dependent discontinuity.
    coverage*=smoothstep(0.,2.,radius);
    vec3 tint=mix(clamp(ubuf.color,0.,1.),vec3(1.),shafts*.18);
    fragColor=atmosphereLight(original,tint,coverage);
}
