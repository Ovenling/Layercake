layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 result;
layout(std140,binding=0) uniform Paint {
    vec4 xAxis;
    vec4 yAxis;
    vec4 settings;      // kind, corner radius, opacity, stroke width
    vec4 fill;
    vec4 stroke;
    vec4 shadow;
    vec4 shadowStyle;   // displacement, softness, clip count
    vec4 gradient;      // endpoints, or center and radius
    vec4 stops[4];
    vec4 palette[16];
    vec4 ramp;          // stop count, radial
    vec4 clips[32];     // two inverse rows, shape, operation per clip
} p;
float field(vec2 coord,vec2 size,float radius,float kind){
    vec2 ext=max(.5*size,vec2(.00001));
    vec2 v=abs(coord-ext);
    if(kind>1.5){
        vec2 n=v/ext;
        return (length(n)-1.)*min(ext.x,ext.y);
    }
    float r=clamp(radius,0.,min(ext.x,ext.y));
    vec2 q=v-ext+r;
    return min(max(q.x,q.y),0.)+length(max(q,vec2(0.)))-r;
}
float edge(float d){
    vec2 g=abs(vec2(dFdx(d),dFdy(d)));
    float span=max(max(g.x,g.y),.00001);
    float shortAxis=min(g.x,g.y);
    float t=abs(d);
    // Integrate a linear edge against a square pixel. A diagonal has a
    // trapezoidal density and cannot be sampled as a constant width ramp.
    float coverage=.5-t/span;
    if(t>.5*(span-shortAxis)){
        float z=max(.5*(span+shortAxis)-t,0.);
        coverage=z*z/(2.*max(shortAxis,.00001)*span);
    }
    return d>0.?coverage:1.-coverage;
}
vec4 premultiply(vec4 color){return vec4(color.rgb*color.a,color.a);}
vec4 paintAt(vec2 local){
    if(p.ramp.x<.5)return premultiply(p.fill);
    vec2 offset=local-p.gradient.xy;
    vec2 delta=p.gradient.zw-p.gradient.xy;
    float t=p.ramp.y>.5?length(offset)/max(p.gradient.z,.0001):
        dot(offset,delta)/max(dot(delta,delta),1.e-20);
    vec4 color=premultiply(p.palette[0]);
    float prev=p.stops[0].x;
    for(int i=1;i<int(p.ramp.x);i++){
        float next=p.stops[i/4][i%4];
        float a=clamp((t-prev)/max(.00001,next-prev),0.,1.);
        color=mix(color,premultiply(p.palette[i]),a);
        prev=next;
    }
    return color;
}
float maskAt(vec3 point){
    float coverage=1.;
    for(int i=0;i<int(p.shadowStyle.w);i++){
        vec4 a=p.clips[i*4],b=p.clips[i*4+1],details=p.clips[i*4+2],operation=p.clips[i*4+3];
        vec2 local=vec2(dot(a.xyz,point),dot(b.xyz,point));
        float d=field(local,vec2(a.w,b.w),details.x,details.z)-details.w;
        float alpha=edge(d);
        if(operation.y>0.){
            float radius=max(.4,operation.y*.3)*max(length(vec2(dFdx(d),dFdy(d))),.0001);
            alpha=1.-smoothstep(-radius,radius,d);
        }
        alpha*=details.y;
        if(i==0)coverage=alpha;
        else if(operation.x<.5)coverage*=alpha;
        else if(operation.x<1.5)coverage=max(coverage,alpha);
        else if(operation.x<2.5)coverage*=1.-alpha;
        else coverage=abs(coverage-alpha);
    }
    return coverage;
}
