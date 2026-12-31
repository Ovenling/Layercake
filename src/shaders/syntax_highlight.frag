#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float indent;
    float density;
    float brightness;
    float palette;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "themed_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,8.,48.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 cellSize=vec2(size*.75,size),p=v_uv*res/cellSize,cell=floor(p),q=fract(p);
    float row=backgroundHash(vec2(cell.y,0),seed),h=backgroundHash(cell,seed);
    vec4 sampled=atelierCell((cell+.5)*cellSize/res,cellSize/res);
    float indent=floor(row*clamp(ubuf.indent,0.,1.)*8.);
    float visible=step(indent,cell.x)*float(h<clamp(ubuf.density,0.,1.));
    int glyph=int(mod(floor(fxLuma(sampled)*15.+h*3.),16.));
    float ink=themedGlyph(glyph,q)*visible;
    vec3 syntax=themedSyntax(floor(cell.x/4.)+floor(row*6.));
    vec3 color=mix(fxStraight(sampled),syntax*(.35+.65*fxLuma(sampled)),clamp(ubuf.palette,0.,1.));
    float scan=.55+.45*pow(.5+.5*sin(fxClock()*2.*fxPi-cell.y*.35),3.);
    color*=clamp(ubuf.brightness,.2,3.)*scan;
    fragColor=fxFinish(original,fxPaint(color,sampled.a*ink));
}
