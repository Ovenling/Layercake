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
    float exposure;
    float gamma;
    float dither;
    float invert;
    float speed;
    float seed;
    float phase;
    float time_offset;
} ubuf;
#include "atelier_filter.glsl"
#include "ascii_glyphs.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution();float size=clamp(ubuf.size,8.,64.);
    vec2 cellSize=vec2(size*.75,size),p=v_uv*res/cellSize,cell=floor(p),local=fract(p);
    vec4 sampled=vec4(0);
    vec2 cellOrigin=cell*cellSize,footprint=min(cellSize,res-cellOrigin);
    // Coverage contributes to character density; the original silhouette never clips a glyph.
    // Sample only the visible footprint of cells cut by the capture boundary.
    for(int y=0;y<4;++y)for(int x=0;x<4;++x)
        sampled+=fxRead((cellOrigin+(vec2(x,y)+.5)/4.*footprint)/res)/16.;
    float tone=clamp((dot(sampled.rgb,vec3(.2126,.7152,.0722))*clamp(ubuf.exposure,.1,4.)-.5)*clamp(ubuf.contrast,.2,3.)+.5,0.,1.);
    tone=pow(tone,clamp(ubuf.gamma,.2,3.));
    float modulation=sin(fxClock()*2.*fxPi+backgroundHash(cell,clamp(ubuf.seed,0.,65535.))*2.*fxPi);
    float brightestGlyph = float(asciiGlyphCount - 1);
    float density = tone * brightestGlyph + modulation * clamp(ubuf.dither, 0., 1.) * .49;
    int glyph = int(clamp(floor(density + .5), 0., brightestGlyph));
    vec2 q=local*vec2(6,8)-.5;float ink=0.;
    if(all(greaterThanEqual(q,vec2(0))) && all(lessThan(q,vec2(5,7)))) {
        ivec2 pixel=ivec2(floor(q));
        ink=asciiGlyphInk(glyph,pixel);
    }
    // Source brightness changes only the glyph index, never the glyph color.
    float white=ubuf.invert>=.5?1.-ink:ink;
    // Opaque pictures keep their paper background. Shape edges are formed by
    // complete ink glyphs, without adding a box around a partially covered cell.
    float coverage=sampled.a>=.999999?1.:ink*(sampled.a>1e-6?1.:0.);
    fragColor=fxFinish(original,fxPaint(vec3(white),coverage));
}
