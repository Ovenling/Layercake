#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float curl;
    float radius;
    float angle;
    float shading;
    float backside;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "workshop_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float curl=clamp(ubuf.curl,0.,.9);
    if(curl<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),axis=craftDirection(ubuf.angle),perp=vec2(-axis.y,axis.x),p=(v_uv-.5)*res;
    float extent=dot(abs(axis),res)*.5,roll=2.*extent*curl*(.65+.35*sin(fxClock()*2.*fxPi));
    float r=min(clamp(ubuf.radius,.015,.3)*min(res.x,res.y),roll/(fxPi+1.));
    float hinge=extent-roll,d=dot(p,axis)-hinge,s=0.,facing=1.;
    vec4 result=d<=0.?original:vec4(0);bool onBack=false;
    if(d>=0. && d<r) {
        float a=asin(clamp(d/max(r,.0001),0.,1.));
        s=hinge+(fxPi-a)*r;facing=sqrt(max(0.,1.-d*d/max(r*r,.0001)));onBack=true;
        // Transparent parts of the back still reveal the front arc below it.
        vec2 frontPixel=axis*(hinge+a*r)+perp*dot(p,perp);
        vec4 front=fxRead(.5+frontPixel/res);
        float shade=mix(1.,.45+.55*facing,clamp(ubuf.shading,0.,1.));
        result=fxPaint(fxStraight(front)*shade,front.a);
    } else if(d<0. && d>-(roll-fxPi*r)) {s=hinge+fxPi*r-d;onBack=true;}
    if(onBack) {
        vec2 samplePixel=axis*s+perp*dot(p,perp);
        vec4 sampled=fxRead(.5+samplePixel/res);
        vec3 color=mix(fxStraight(sampled),vec3(.96,.94,.89),clamp(ubuf.backside,0.,1.));
        color*=mix(1.,.45+.55*facing,clamp(ubuf.shading,0.,1.));
        result=kineticOver(fxPaint(color,sampled.a),result);
    } else if(d<0.) {
        float shadow=exp(-abs(d)/max(r*.3,1.))*clamp(ubuf.shading,0.,1.)*.45;
        result.rgb*=1.-shadow;
    }
    fragColor=fxFinish(original,result);
}
