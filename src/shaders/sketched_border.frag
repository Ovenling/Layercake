#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float width; float strokes; float roughness; float grain; float wobble;
    vec3 color; float seed; float speed; float phase; float time_offset;
} ubuf;
#include "border_ribbons.glsl"

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float width=clamp(ubuf.width,2.,28.),halfWidth=width*.5;
    vec2 p=v_uv*fxResolution();
    WaterEdgeBand band=waterBand(p,halfWidth+2.);
    float aa=clamp(.6*fwidth(min(abs(band.distance),halfWidth+2.)),.65,1.);
    if(band.strength<=.001) {fragColor=original*ubuf.layercake_opacity;return;}

    float seed=clamp(ubuf.seed,0.,65535.),epoch=floor(fxClock()*8.);
    float roughness=clamp(ubuf.roughness,0.,1.),grain=clamp(ubuf.grain,0.,1.);
    float wobble=clamp(ubuf.wobble,0.,1.);
    int count=int(floor(clamp(ubuf.strokes,1.,5.)+.5));
    float coverage=0.;
    for(int i=0;i<5;++i) {
        if(i>=count)break;
        float index=float(i),strokeSeed=seed+index*19.;
        // Hold each drawing for one epoch, then snap to independently seeded
        // stroke offsets. Wobble controls their amplitude; seeking is stateless.
        vec2 redrawKey=vec2(epoch,index);
        vec2 orbit=(vec2(backgroundHash(redrawKey,seed+41.),
            backgroundHash(redrawKey,seed+43.))*2.-1.)*wobble*.8;
        float center=(index-float(count-1)*.5)/max(float(count-1),1.)*width*.65;
        float broad=backgroundNoise(p/max(12.,width*2.3)+orbit+index*3.7,strokeSeed+5.);
        float fine=backgroundNoise(p*.13+orbit*.7+index*5.1,strokeSeed+7.);
        float wander=(broad-.5)*width*(.12+.22*wobble)
            +(fine-.5)*width*.14*roughness;
        float pressure=.62+.38*backgroundNoise(p*.055+orbit,strokeSeed+11.);
        float radius=(.45+width*.028)*pressure*(1.+roughness*.7);
        float line=borderStroke(band.distance-center-wander,radius,aa*.67);
        float dust=backgroundNoise(p*1.12+vec2(index*9.4),strokeSeed+13.);
        float fiber=backgroundNoise(vec2(p.x*.31+p.y*.1,p.y*2.3),strokeSeed+17.);
        float dry=1.-grain*smoothstep(.3,.76,dust*.72+fiber*.28)*.85;
        line*=dry*(.72+.22*pressure);
        coverage=1.-(1.-coverage)*(1.-line);
    }
    float body=borderRibbonBody(band.distance,halfWidth,aa);
    vec3 graphite=clamp(ubuf.color,0.,1.);
    float paperGrain=backgroundNoise(p*.7,seed+103.);
    graphite*=1.+grain*(paperGrain-.5)*.28;
    fragColor=fxFinish(original,edgeOver(original,graphite,coverage*body*band.strength));
}
