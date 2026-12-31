#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float planes;
    float spacing;
    float angle;
    float grid;
    float depth_shade;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "aicolor_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),direction=craftDirection(ubuf.angle);
    float count=floor(clamp(ubuf.planes,2.,8.)+.5),clock=fxClock();
    float spacing=clamp(ubuf.spacing,0.,48.),depth=clamp(ubuf.depth_shade,0.,1.);
    vec4 result=vec4(0);
    // Each source luminance band belongs to one depth region, not a full image copy.
    for(int index=7;index>=0;--index) {
        float layer=float(index);if(layer>=count)continue;
        float level=layer/max(count-1.,1.);
        float shift=(layer-(count-1.)*.5)*spacing*(.78+.22*cos(clock*2.*fxPi+level));
        vec2 uv=v_uv-direction*shift/res;
        vec4 sampled=fxRead(uv);
        // Endpoint-inclusive band centers partition every source tone with
        // weights summing to one, including fully black and white samples.
        float value=clamp(fxLuma(sampled)+.055*sin(clock*2.*fxPi),0.,1.)*(count-1.);
        float mask=max(1.-abs(value-layer),0.);
        vec2 component=abs(fract(uv*res/18.)-.5);
        float divisions=1.-smoothstep(.035,.09,min(component.x,component.y));
        vec3 color=fxStraight(sampled)*(1.-depth*level*.65);
        color=mix(color,color*.35+vec3(.12,.7,.85)*(.2+.8*fxLuma(sampled)),
            divisions*clamp(ubuf.grid,0.,1.));
        // Band weights interpolate the source; they are not layer opacities.
        result+=fxPaint(color,sampled.a*mask);
    }
    // Displaced planes can overlap. Saturate their combined coverage while
    // retaining the normalized premultiplied color of all contributions.
    result/=max(result.a,1.);
    fragColor=fxFinish(original,result);
}
