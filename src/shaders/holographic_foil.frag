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
    float angle;
    float scale;
    float intensity;
    float roughness;
    float phase;
    float speed;
    float time_offset;
    float seed;
} ubuf;
#include "background_noise.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.0 || ubuf.intensity<=0.0) {
        fragColor=original*ubuf.layercake_opacity; return;
    }
    vec2 resolution=max(ubuf.layercake_resolution,vec2(1));
    vec2 p=(v_uv-.5)*resolution/resolution.y;
    float a=radians(ubuf.angle);
    vec2 normal=vec2(cos(a),sin(a));
    float t=ubuf.phase+(ubuf.layercake_time+ubuf.time_offset)*ubuf.speed;
    float rough=clamp(ubuf.roughness,0.,1.);
    // Fine embossed wrinkles change the reflected direction across the foil.
    float relief=backgroundFbm(p*90.0,ubuf.seed);
    vec2 slope=vec2(dFdx(relief),dFdy(relief));
    float field=dot(p,normal)*max(ubuf.scale,.1)-t
               +(relief-.5)*rough*.22;
    vec3 spectrum=.5+.5*cos(6.2831853*(field+vec3(0.,.33,.67)));
    // A continuous spectrum colors every facet, rather than isolated light bars.
    spectrum=mix(spectrum,vec3(.94,.97,1.),.12);
    float reflection=.92+.08*cos(field*6.2831853);
    float glint=pow(.5+.5*cos((field+.10)*6.2831853),14.);
    float facet=clamp(dot(slope,vec2(-1.2,-1.8))*rough*.9,-.12,.12);
    float microGlint=pow(max(0.,facet/.12),3.);
    vec3 base=original.rgb/max(original.a,.000001);
    float luminance=dot(base,vec3(.2126,.7152,.0722));
    vec3 foil=base*.48+spectrum*(.18+.64*luminance)*reflection;
    foil*=1.+facet;
    foil+=vec3(.88,.96,1.)*(glint*.16+microGlint*.035);
    float blend=clamp(ubuf.amount,0.,1.)*clamp(ubuf.intensity,0.,1.);
    fragColor=vec4(mix(original.rgb,clamp(foil,0.,1.)*original.a,blend),original.a)*ubuf.layercake_opacity;
}
