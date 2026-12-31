#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float width; float glow; float pulse; float flicker; float glass;
    vec3 color; float seed; float speed; float phase; float time_offset;
} ubuf;
#include "border_ribbons.glsl"

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float width=clamp(ubuf.width,2.,18.),halfWidth=width*.5;
    vec2 p=v_uv*fxResolution();
    WaterEdgeBand band=waterBand(p,16.);
    float aa=clamp(.6*fwidth(min(abs(band.distance),16.)),.65,1.);
    if(band.strength<=.001) {fragColor=original*ubuf.layercake_opacity;return;}

    float seed=clamp(ubuf.seed,0.,65535.),clock=fxClock();
    float glow=clamp(ubuf.glow,0.,1.),glass=clamp(ubuf.glass,0.,1.);
    float pulse=clamp(ubuf.pulse,0.,1.),flicker=clamp(ubuf.flicker,0.,1.);
    float breathing=.5+.5*sin(clock*2.7+backgroundHash(vec2(3.,8.),seed)*2.*fxPi);
    float voltage=backgroundNoise(vec2(clock*13.,.7),seed+11.);
    float intensity=(1.-pulse*.45*(1.-breathing))*(1.-flicker*.65*smoothstep(.38,.8,voltage));
    vec3 tint=clamp(ubuf.color,0.,1.);
    float distance=abs(band.distance);
    float halo=exp(-distance*distance/(22.+width*2.7))
        *(1.-smoothstep(13.5,16.,distance))*glow*intensity*.58;
    vec4 result=edgeOver(original,tint,halo*band.strength);

    float body=borderRibbonBody(band.distance,halfWidth,aa);
    float across=clamp(band.distance/halfWidth,-1.,1.);
    float z=sqrt(max(0.,1.-across*across));
    vec3 normal=normalize(vec3(band.normal*across,max(z,.02)));
    vec3 light=normalize(vec3(-.5,-.85,.8));
    float spec=pow(max(dot(normal,normalize(light+vec3(0.,0.,1.))),0.),23.);
    float reflection=borderStroke(across+.37,.075,.09)*(.4+.6*abs(band.normal.y));
    float core=exp(-across*across*8.);
    vec3 tube=tint*(.54+.32*z)*(.58+.42*intensity);
    tube=mix(tube,tint*(.2+.68*z),glass*.48*(1.-core));
    tube=mix(tube,vec3(1.),core*(.38+.5*intensity));
    tube=mix(tube,vec3(1.),clamp((spec*.75+reflection*.62)*glass,0.,1.));
    result=edgeOver(result,tube,body*band.strength*.97);
    fragColor=fxFinish(original,result);
}
