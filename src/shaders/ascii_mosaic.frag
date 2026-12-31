#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float contrast;
    float background;
    float change;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "kinetic_filter.glsl"
#include "ascii_glyphs.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,8.,48.),seed=clamp(ubuf.seed,0.,65535.);
    vec2 cellSize=vec2(size*.75,size),cell=floor(v_uv*res/cellSize),local=fract(v_uv*res/cellSize);
    vec4 sampled=fxRead((cell+.5)*cellSize/res);float luma=clamp(fxLuma(sampled)*clamp(ubuf.contrast,.2,3.),0.,1.);
    int brightestGlyph = asciiGlyphCount - 1;
    int glyph = int(luma * float(brightestGlyph));
    float changing=step(backgroundHash(cell,seed),clamp(ubuf.change,0.,1.));
    glyph=clamp(glyph+int(changing)*int(mod(floor(fxClock()*8.)+floor(backgroundHash(cell,seed+1.)*2.),2.)),0,brightestGlyph);
    vec2 q=(local-.1)/.8;float ink=0.;
    if(all(greaterThanEqual(q,vec2(0))) && all(lessThan(q,vec2(1)))) {
        ivec2 pixel=ivec2(floor(q*vec2(5,7)));
        ink=asciiGlyphInk(glyph,pixel);
    }
    float level=mix(clamp(ubuf.background,0.,.6),1.,ink);
    fragColor=fxFinish(original,fxPaint(fxStraight(sampled)*1.2,sampled.a*level));
}
