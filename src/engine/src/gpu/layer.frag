#version 440
// Draw a bounded transformed primitive directly into the destination. Edge
// coverage is evaluated in destination pixels, even under nonuniform scale.
#include "paint.glsl"
layout(binding=1) uniform sampler2D layer;
void main(){
    vec3 point=vec3(gl_FragCoord.xy,1.);
    vec2 pos=vec2(dot(p.xAxis.xyz,point),dot(p.yAxis.xyz,point));
    vec2 size=vec2(p.xAxis.w,p.yAxis.w);
    float kind=p.settings.x,radius=p.settings.y,opacity=p.settings.z;
    float d=field(pos,size,radius,kind);
    // Each straight side clips a pixel independently. Differentiating the
    // distance to a corner can leak alpha outside integer-aligned textures.
    vec2 box=abs(pos-size*.5)-size*.5;
    float straight=edge(box.x)*edge(box.y);
    vec4 color=vec4(0.);
    if(kind<.5){
        color=texture(layer,pos/size)*(opacity*straight);
    }else{
        if(p.shadow.a>0.){
            float distance=field(pos-p.shadowStyle.xy,size,radius,kind);
            float sigma=p.shadowStyle.z;
            float coverage=sigma>0.?1.-smoothstep(-sigma,sigma,distance):edge(distance);
            color=premultiply(p.shadow)*(opacity*coverage);
        }
        float coverage=kind<1.5 && radius==0. ? straight : edge(d);
        vec4 base=paintAt(pos)*(opacity*coverage);
        color=base+color*(1.-base.a);
        if(p.settings.w>0.){
            float halfWidth=.5*p.settings.w;
            float coverage=max(0.,edge(d-halfWidth)-edge(d+halfWidth));
            vec4 line=premultiply(p.stroke)*(opacity*coverage);
            color=line+color*(1.-line.a);
        }
    }
    result=color*maskAt(point);
}
