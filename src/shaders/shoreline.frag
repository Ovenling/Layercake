#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float width; float wave_height; float foam; float turbulence; float wash;
    vec3 color; vec3 foam_color; float seed; float speed; float phase; float time_offset;
} ubuf;
#include "living_border.glsl"

// Embed the closed arc in a circle before sampling noise: neither the wash
// nor the foam pattern can acquire a seam at the contour's arbitrary root.
vec2 tidalLoop(LivingBorder b,float scale,float offset) {
    float angle=b.contour.along/b.contour.perimeter*2.*fxPi+offset;
    return vec2(cos(angle),sin(angle))*max(.6,b.contour.perimeter/(2.*fxPi*scale));
}

float tidalCells(LivingBorder b,float front,float turbulence,float surge) {
    float pitch=livingPitch(b,max(5.5,b.halfWidth*.57));
    float cells=max(1.,floor(b.contour.perimeter/pitch+.5));
    float height=max(3.2,b.halfWidth*.38);
    vec2 field=vec2(b.contour.along/pitch-b.clock*.72,
        (b.band.distance-front)/height+b.clock*.27);
    field.y+=sin(field.x/cells*2.*fxPi*min(cells,7.)+b.clock*1.3)*turbulence*.24;
    vec2 cell=floor(field),fraction=fract(field);
    float froth=0.;
    for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x) {
        vec2 index=cell+vec2(x,y);
        float id=mod(index.x,cells),row=index.y;
        float random=livingRandom(b,id,137.+row*7.);
        vec2 center=vec2(.23+.54*random,.24+.52*livingRandom(b,id,149.+row*7.));
        vec2 q=(fraction-vec2(x,y)-center)*vec2(pitch,height);
        // A patch stretches during the retreat and breaks into softly
        // fading cells; its identity never changes while it is visible.
        float stretch=1.+turbulence*.55*(.5+.5*sin(b.clock*1.9+random*6.));
        vec2 radius=vec2(pitch*(.22+.15*random)*stretch,height*(.3+.12*random)/stretch);
        float distance=(length(q/radius)-1.)*min(radius.x,radius.y);
        float life=.5+.5*sin(b.clock*(1.1+random*.8)+random*19.+row*1.7);
        float breakup=smoothstep(.18,.72,life+.18*surge);
        froth=max(froth,borderStroke(distance,.52+.2*random,b.aa)*breakup);
    }
    return froth;
}

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    LivingBorder b=livingBorder(v_uv*fxResolution(),clamp(ubuf.width,4.,28.));
    if(b.band.strength<=.001 || b.contour.id==contourInvalid) {
        fragColor=original*ubuf.layercake_opacity;return;
    }
    float waveHeight=clamp(ubuf.wave_height,0.,1.),foam=clamp(ubuf.foam,0.,1.);
    float turbulence=clamp(ubuf.turbulence,0.,1.),wash=clamp(ubuf.wash,0.,1.);
    vec2 shore=tidalLoop(b,24.,b.clock*.025);
    float broad=backgroundNoise(shore+vec2(b.clock*.23,-b.clock*.31),b.seed+173.);
    float broken=backgroundNoise(shore*2.3+vec2(-b.clock*.44,b.clock*.17),b.seed+179.);
    float episode=b.clock*(2.4+.6*broken)+broad*5.8+turbulence*(broken-.5)*3.;
    float surge=.5+.5*sin(episode);
    float chop=sin(episode*1.71+broken*4.1)*sin(episode*.63+broad*3.);
    float front=b.halfWidth*(.08+waveHeight*((surge-.42)*1.08+chop*turbulence*.17));
    float shoreWater=borderFill(b.band.distance-front,b.aa*1.4);
    float wet=borderStroke(b.band.distance+b.halfWidth*.12,b.halfWidth*.7,b.aa);
    float waterAlpha=clamp(.17*wash*wet+shoreWater*(.42+.34*wash),0.,.94);
    vec3 tint=clamp(ubuf.color,0.,1.),foamTint=clamp(ubuf.foam_color,0.,1.);
    float across=clamp(b.band.distance/b.halfWidth,-1.,1.);
    vec3 water=tint*(.59+.24*surge+.2*across);
    float reflection=borderStroke(b.band.distance-front+b.halfWidth*.3,
        .6+.4*waveHeight,b.aa)*( .23+.37*broken);
    water=mix(water,mix(tint,vec3(1.),.55),reflection);
    vec4 paint=fxPaint(water,waterAlpha);

    float wake=1.-smoothstep(b.halfWidth*.2,b.halfWidth*(.45+.3*wash),abs(b.band.distance-front));
    float foamPatch=smoothstep(.22,.72,broken+.18*surge);
    float crest=borderStroke(b.band.distance-front,.65+.52*waveHeight,b.aa)
        *(.3+.7*foamPatch);
    float cells=tidalCells(b,front,turbulence,surge)*wake*(.35+.65*foamPatch);
    float foamAlpha=foam*clamp(crest*.9+cells*.83,0.,.98);
    paint=fxPaint(foamTint,foamAlpha)+paint*(1.-foamAlpha);
    fragColor=livingComposite(original,paint,b);
}
