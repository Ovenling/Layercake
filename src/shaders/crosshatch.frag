#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float spacing;
    float width;
    float layers;
    float angle;
    float contrast;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "workshop_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 pixel=v_uv*fxResolution();float spacing=clamp(ubuf.spacing,4.,40.);
    float dark=1.-pow(clamp(fxLuma(original),0.,1.),clamp(ubuf.contrast,.2,3.));
    int layers=int(clamp(floor(ubuf.layers+.5),1.,4.));float ink=0.;
    for(int i=0;i<4;++i)if(i<layers) {
        float a=radians(clamp(ubuf.angle,-3600.,3600.)+float(i)*45.);
        float p=dot(pixel,vec2(cos(a),sin(a)))/spacing+fxClock()*(i%2==0?1.:-.7);
        float dist=abs(fract(p)-.5)*spacing;
        float strength=clamp(dark*float(layers)-float(i)*.65,0.,1.);
        float width=clamp(ubuf.width,.15,1.5)*strength*spacing*.42;
        ink=max(ink,(1.-smoothstep(max(0.,width-.7),width+.7,dist))*step(.01,strength));
    }
    fragColor=fxFinish(original,fxPaint(mix(vec3(.97,.96,.93),vec3(.04,.035,.03),ink),original.a));
}
