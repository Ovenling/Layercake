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
    float registration;
    float grain;
    float grain_scale;
    float ink_density;
    float paper;
    float phase;
    float speed;
    float time_offset;
    float seed;
} ubuf;
#include "background_noise.glsl"
vec3 colorAt(vec2 uv, vec3 fallback) {
    vec2 halfPixel=.5/max(ubuf.layercake_resolution,vec2(1));
    vec4 sampleColor=texture(source,clamp(uv,halfPixel,1.-halfPixel));
    return sampleColor.a>.000001 ? sampleColor.rgb/sampleColor.a : fallback;
}
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 resolution=max(ubuf.layercake_resolution,vec2(1));
    vec3 base=original.rgb/max(original.a,.000001);
    float t=6.2831853*(ubuf.phase+(ubuf.layercake_time+ubuf.time_offset)*ubuf.speed);
    float shift=clamp(ubuf.registration,0.,24.);
    // Independent ink plates register imperfectly; motion moves plates, not grain.
    vec2 c=vec2(cos(t),sin(t)) * shift/resolution;
    vec2 m=vec2(cos(t+2.094),sin(t+2.094)) * shift/resolution;
    vec2 y=vec2(cos(t+4.189),sin(t+4.189)) * shift/resolution;
    vec3 ink=1.-vec3(colorAt(v_uv+c,base).r,colorAt(v_uv+m,base).g,colorAt(v_uv+y,base).b);
    vec2 p=v_uv*resolution/max(ubuf.grain_scale,.5);
    float rough=clamp(ubuf.grain,0.,1.);
    float speckle=backgroundNoise(p*.75,ubuf.seed);
    float fleck=backgroundNoise(p*.55,ubuf.seed+3.);
    float cloud=backgroundFbm(p*.045,ubuf.seed+1.)-.5;
    float resolved=1.-smoothstep(1.,2.,max(fwidth(p.x),fwidth(p.y)));
    vec3 plateGrain=vec3(backgroundNoise(p*.075,ubuf.seed+3.),
                        backgroundNoise(p*.075+19.7,ubuf.seed+4.),
                        backgroundNoise(p*.075+41.3,ubuf.seed+5.));
    // Fine texture is shared by the stock; plate density varies gently at a
    // larger scale so dark colors do not acquire multicolored digital static.
    vec3 pigment=1.+rough*(cloud*.35+(speckle-.5)*.45*resolved+(plateGrain-.5)*.08);
    ink=clamp(ink*clamp(ubuf.ink_density,0.,1.5)*pigment,0.,1.);
    // Sparse uninked paper flecks reveal a warm stock under the print.
    float dropout=smoothstep(.75,.96,fleck)*rough*.5*resolved;
    ink*=1.-dropout;
    vec3 stock=mix(vec3(1),vec3(.97,.91,.79),clamp(ubuf.paper,0.,1.));
    vec3 printColor=stock*(1.-ink);
    float fiber=backgroundNoise(p*vec2(.8,.6),ubuf.seed+7.);
    float paperFiber=smoothstep(.87,.97,fiber);
    printColor*=1.+rough*((speckle-.5)*.10-paperFiber*.16)*resolved;
    fragColor=vec4(mix(original.rgb,clamp(printColor,0.,1.)*original.a,
                       clamp(ubuf.amount,0.,1.)),original.a)*ubuf.layercake_opacity;
}
