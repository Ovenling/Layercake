#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float width; float lettering; float stripe_scale; float stripe_width; float wear;
    vec3 color; vec3 ink_color; float seed; float speed; float phase; float time_offset;
} ubuf;
#include "border_ribbons.glsl"
#include "border_letters.glsl"
#include "contour_print.glsl"

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float width=clamp(ubuf.width,10.,28.),halfWidth=width*.5;
    vec2 p=v_uv*fxResolution();
    WaterEdgeBand band=waterBand(p,halfWidth+2.);
    float aa=clamp(.6*fwidth(min(abs(band.distance),halfWidth+2.)),.65,1.);
    if(band.strength<=.001) {fragColor=original*ubuf.layercake_opacity;return;}
    float body=borderRibbonBody(band.distance,halfWidth,aa);
    if(body<=0.) {fragColor=original*ubuf.layercake_opacity;return;}

    float seed=clamp(ubuf.seed,0.,65535.),clock=fxClock();
    float lettering=clamp(ubuf.lettering,0.,1.),wear=clamp(ubuf.wear,0.,1.);
    float stripeScale=clamp(ubuf.stripe_scale,8.,48.);
    float stripeWidth=clamp(ubuf.stripe_width,.12,.65);
    float pixelSize=max(.7,width*.068);
    float letteringMask=0.,stripe=0.,across=-band.distance;
    PrintContour contour=printContour(p-band.normal*band.distance,p);
    if(contour.id!=contourInvalid && contour.perimeter>.01) {
        float count=max(1.,floor(contour.perimeter/(6.*pixelSize)+.5)),pitch=contour.perimeter/count;
        float origin=backgroundHash(vec2(8.,2.),seed+7.)*contour.perimeter;
        float shift=mod(clock*20.+origin,contour.perimeter);
        float cell=floor((contour.along-shift)/pitch+.5);
        if(lettering>0.)for(int neighbor=-1;neighbor<=1;++neighbor) {
            if(count<3. && (neighbor<0 || float(neighbor)>=count))continue;
            float id=mod(cell+float(neighbor),count);
            vec2 q=contourPrintCoordinates(contour,p,id*pitch+shift,pixelSize*2.5);
            if(abs(q.x)>3.*pixelSize)continue;
            letteringMask=max(letteringMask,borderPoliceText(q.x+(mod(id,23.)*6.+2.5)*pixelSize,q.y,pixelSize));
        }
        float stripePitch=contour.perimeter/max(1.,floor(contour.perimeter/stripeScale+.5));
        float stripePhase=borderWrap(contour.along-shift-across,stripePitch);
        stripe=1.-smoothstep(stripePitch*stripeWidth*.5-.6,stripePitch*stripeWidth*.5+.6,abs(stripePhase));
    }
    letteringMask=clamp(letteringMask,0.,1.)*lettering;
    vec2 gradient=borderGradient(p,max(5.,width*.65));
    float textLane=1.-smoothstep(width*.255,width*.31,abs(across));
    float ink=max(stripe*(1.-textLane*lettering),letteringMask);
    float scuff=backgroundNoise(p*vec2(.37,1.6),seed+17.);
    float scratch=smoothstep(.62,.84,scuff)*wear*.75;
    ink*=1.-scratch;

    vec3 yellow=clamp(ubuf.color,0.,1.),black=clamp(ubuf.ink_color,0.,1.);
    float roll=pow(clamp(abs(across)/halfWidth,0.,1.),3.);
    float light=.5+.5*dot(gradient,normalize(vec2(-.5,-.85)))/max(length(gradient),.5);
    vec3 tape=yellow*(1.-roll*.18+light*.035);
    tape=mix(tape,mix(yellow,vec3(1.),.45),scratch*.28);
    tape=mix(tape,black,ink);
    float seam=borderStroke(abs(across)-halfWidth*.92,.28,.45);
    tape=mix(tape,yellow*.51,seam*.65);
    fragColor=fxFinish(original,edgeOver(original,tape,body*band.strength*.99));
}
