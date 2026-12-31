#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float size;
    float height;
    float bevel;
    float light_angle;
    float shade;
    float perspective;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "worlds_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    vec2 res=fxResolution(),pixel=v_uv*res;
    float size=clamp(ubuf.size,8.,64.),perspective=clamp(ubuf.perspective,.15,1.);
    float height=clamp(ubuf.height,0.,1.),shade=clamp(ubuf.shade,0.,1.5);
    float bevel=clamp(ubuf.bevel,0.,.3),clock=fxClock()*2.*fxPi;
    float rowStep=size*.48,baseRow=floor(pixel.y/rowStep),baseColumn=floor(pixel.x/size);
    vec2 light=craftDirection(clamp(ubuf.light_angle,-180.,180.)+sin(clock)*12.);
    vec4 result=vec4(0);
    // Draw overlapping projected rows from far to near. Evaluate every possible
    // neighbor rather than clipping a column at a rectangular cell boundary.
    for(int y=-2;y<=2;++y)for(int x=-1;x<=1;++x) {
        float row=baseRow+float(y),column=baseColumn+float(x);
        vec2 center=vec2((column+.5+mod(row,2.)*.5)*size,row*rowStep+size*.2);
        vec4 sampled=fxRead(center/res);
        vec3 sourceColor=fxStraight(sampled);
        float luma=fxLuma(sampled),halfWidth=size*.48,depth=size*(.11+.18*perspective);
        float extrusion=size*height*(.12+.18*luma)*perspective;
        vec2 q=pixel-center;
        float diamond=(abs(q.x)/halfWidth+abs(q.y)/depth-1.)*min(halfWidth,depth);
        float top=1.-smoothstep(0.,.8,diamond);
        float sideY=q.y-depth*(1.-abs(q.x)/halfWidth);
        float vertical=smoothstep(-.6,.6,sideY)*(1.-smoothstep(extrusion-.6,extrusion+.6,sideY));
        vertical*=step(.001,extrusion);
        float left=smoothstep(-halfWidth-.6,-halfWidth+.6,q.x)*(1.-smoothstep(-.6,.6,q.x))*vertical;
        float right=smoothstep(-.6,.6,q.x)*(1.-smoothstep(halfWidth-.6,halfWidth+.6,q.x))*vertical;
        float leftLight=clamp(.7+shade*(-.3+light.x*.24-light.y*.1),.12,1.3);
        float rightLight=clamp(.7+shade*(-.3-light.x*.24-light.y*.1),.12,1.3);
        vec3 sides=sourceColor*(left*leftLight+right*rightLight)/max(left+right,.000001);
        vec4 sidePaint=fxPaint(sides,sampled.a*clamp(left+right,0.,1.));
        float rim=(1.-smoothstep(0.,max(bevel*size,.001),max(-diamond,0.)))*step(.0001,bevel);
        float topLight=.94+shade*.1*sin(clock*.65+center.x/size*.19+center.y/size*.11);
        vec3 topColor=sourceColor*topLight+rim*shade*.2*vec3(.85,.92,1.);
        vec4 topPaint=fxPaint(topColor,sampled.a*top);
        result=kineticOver(kineticOver(topPaint,sidePaint),result);
    }
    fragColor=fxFinish(original,result);
}
