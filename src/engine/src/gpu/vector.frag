#version 440
// Signed area coverage, in destination pixels. The table groups transformed
// edges in horizontal bands and never contains references to other bands.
#include "paint.glsl"
layout(std430,binding=1) readonly buffer Table { uvec4 values[]; } table;

float contribution(vec4 e,vec2 pixel){
    float lo=max(pixel.y,min(e.y,e.z));
    float hi=min(pixel.y+1.,max(e.y,e.z));
    if(lo>=hi)return 0.;
    float a=fma(e.w,lo-e.y,e.x)-pixel.x;
    float b=fma(e.w,hi-e.y,e.x)-pixel.x;
    float l=min(a,b),r=max(a,b);
    if(r<=0.)return 0.;
    float average=1.;
    if(l<1.){
        if(l>=0.&&r<=1.)average=.5*(l+r);
        else{
            float u=max(0.,l),v=min(1.,r);
            average=(.5*(v-u)*(v+u)+max(r-1.,0.))/(r-l);
        }
    }
    return average*(e.z>e.y?hi-lo:lo-hi);
}

float area(uint start,uint end,vec2 pixel){
    float sum=0.;
    for(uint i=start;i<end;i++)sum+=contribution(uintBitsToFloat(table.values[i]),pixel);
    return min(1.,abs(sum));
}

void main(){
    vec3 point=vec3(gl_FragCoord.xy,1.);
    vec2 pos=vec2(dot(p.xAxis.xyz,point),dot(p.yAxis.xyz,point));
    vec2 pixel=floor(point.xy);
    uvec3 header=table.values[0].xyz;
    uint row=uint(pixel.y)/header.y;
    // Derivatives used by maskAt must be evaluated even for helper lanes at
    // a scissor boundary. Those lanes do not have an edge table entry.
    float mask=maskAt(point);
    if(row<header.x || row-header.x>=header.z){result=vec4(0.);return;}
    uvec3 bins=table.values[1u+row-header.x].xyz;
    float opacity=p.settings.z;
    vec4 fill=paintAt(pos)*(opacity*area(bins.x,bins.y,pixel));
    vec4 line=premultiply(p.stroke)*(opacity*area(bins.y,bins.z,pixel));
    result=(line+fill*(1.-line.a))*mask;
}
