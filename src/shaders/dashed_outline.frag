#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float stroke_width; float dash_width; float dash_length; float gap_length; float dash_offset;
    vec3 color; vec3 dash_color; float speed; float phase; float time_offset;
} ubuf;
#include "water_edge.glsl"
#include "contour_print.glsl"

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float strokeWidth=clamp(ubuf.stroke_width,1.,24.),halfWidth=strokeWidth*.5;
    float requestedDash=ubuf.dash_width>0.?ubuf.dash_width:min(3.,strokeWidth*.4);
    float dashHalf=clamp(requestedDash,.25,strokeWidth-.5)*.5;
    vec2 p=v_uv*fxResolution();
    WaterEdgeBand band=waterBand(p,halfWidth+1.);
    if(band.strength<=.001 || abs(band.distance)>halfWidth+1.) {
        fragColor=original*ubuf.layercake_opacity;return;
    }
    PrintContour contour=printContour(p-band.normal*band.distance,p);
    if(contour.id==contourInvalid || contour.perimeter<=.01) {
        fragColor=original*ubuf.layercake_opacity;return;
    }
    vec4 segment=contourSegment(contour.id);
    float segmentLength=max(length(segment.zw-segment.xy),.00001);
    vec2 nearest=mix(segment.xy,segment.zw,clamp(contour.offset/segmentLength,0.,1.));
    float across=length(p-nearest);
    float dash=clamp(ubuf.dash_length,1.,256.),gap=clamp(ubuf.gap_length,0.,256.);
    // Keep local spacing independent of the current island perimeter. Fitting
    // an integer count rephases every dash when another child moves.
    float pitch=dash+gap,dashSpan=dash;
    float along=mod(contour.along-fxClock()-ubuf.dash_offset,pitch);
    float endDistance=along<=dashSpan?0.:min(along-dashSpan,pitch-along);
    if(gap<=0.)endDistance=0.;
    float dashDistance=length(vec2(across,endDistance));
    float marks=1.-smoothstep(dashHalf-.65,dashHalf+.65,dashDistance);
    // The band is continuous. Only its interior color moves; the dashes never
    // cut holes in it or expand its alpha coverage.
    float coverage=(1.-smoothstep(halfWidth-.7,halfWidth+.7,across))*band.strength;
    vec3 ink=mix(clamp(ubuf.color,0.,1.),clamp(ubuf.dash_color,0.,1.),marks);
    fragColor=fxFinish(original,edgeOver(original,ink,coverage));
}
