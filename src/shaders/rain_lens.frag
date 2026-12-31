#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float drop_size; float density; float refraction; float highlight; float trail;
    float phase; float speed; float time_offset; float seed;
} ubuf;
#include "source_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float size=clamp(ubuf.drop_size,2.,96.),spacing=size*3.2,seed=clamp(ubuf.seed,0.,65535.);
    vec2 p=v_uv*fxResolution()/spacing-vec2(0,fxClock()),cell=floor(p);
    vec2 offset=vec2(0);float shine=0.;
    for(int j=-1;j<=1;++j) for(int i=-1;i<=1;++i) {
        vec2 id=cell+vec2(i,j);
        if(backgroundHash(id,seed)>=clamp(ubuf.density,0.,1.))continue;
        vec2 center=id+.5+.5*(vec2(backgroundHash(id,seed+1.),backgroundHash(id,seed+2.))-.5);
        vec2 v=(p-center)*3.2;
        vec2 oval=v*vec2(1.,.85);float r2=dot(oval,oval);
        float body=1.-smoothstep(.65,1.,r2);
        float tail=exp(-v.x*v.x*80.)*smoothstep(-2.5,-1.,v.y)*(1.-smoothstep(-1.,-.5,v.y))*clamp(ubuf.trail,0.,1.);
        offset-=v*body*(1.-min(r2,1.))*size*clamp(ubuf.refraction,0.,1.);
        offset.x+=sin(v.y*8.)*tail*size*.08;
        shine+=body*exp(-dot(oval-vec2(-.35,-.4),oval-vec2(-.35,-.4))*45.)+tail*.12;
    }
    vec4 refracted=fxRead(v_uv+offset/fxResolution());
    vec3 color=fxStraight(refracted)+vec3(.85,.94,1)*shine*clamp(ubuf.highlight,0.,1.);
    fragColor=fxFinish(original,fxPaint(color,refracted.a));
}
