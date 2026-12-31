#include "workshop_filter.glsl"
float themedSquare(float value) {return value*value;}
float themedBox(vec2 p,vec2 extent,float radius) {
    vec2 q=abs(p)-extent+radius;
    return length(max(q,vec2(0)))+min(max(q.x,q.y),0.)-radius;
}
// Compact 5x7 alphanumeric atlas: 0-9 followed by A-F.
const uint themedRows[112]=uint[112](14u,17u,19u,21u,25u,17u,14u,4u,12u,4u,4u,4u,4u,14u,14u,17u,1u,2u,4u,8u,31u,30u,1u,1u,14u,1u,1u,30u,2u,6u,10u,18u,31u,2u,2u,31u,16u,16u,30u,1u,1u,30u,14u,16u,16u,30u,17u,17u,14u,31u,1u,2u,4u,8u,8u,8u,14u,17u,17u,14u,17u,17u,14u,14u,17u,17u,15u,1u,1u,14u,14u,17u,17u,31u,17u,17u,17u,30u,17u,17u,30u,17u,17u,30u,15u,16u,16u,16u,16u,16u,15u,30u,17u,17u,17u,17u,17u,30u,31u,16u,16u,30u,16u,16u,31u,31u,16u,16u,30u,16u,16u,16u);
float themedGlyph(int glyph,vec2 local) {
    vec2 q=local*vec2(6,8)-.5;
    if(any(lessThan(q,vec2(0))) || any(greaterThanEqual(q,vec2(5,7))))return 0.;
    ivec2 pixel=ivec2(floor(q));
    return float((themedRows[clamp(glyph,0,15)*7+pixel.y]>>uint(4-pixel.x))&1u);
}
vec4 themedCell(vec2 p,float seed,float clock,float pulse) {
    vec2 base=floor(p),delta=vec2(0);float first=100.,second=100.,phase=0.;
    for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x) {
        vec2 id=base+vec2(x,y);float h=backgroundHash(id,seed);
        vec2 center=id+.5+(vec2(h,backgroundHash(id+41.,seed))-.5)*.4;
        center+=vec2(cos(clock*6.283185+h*6.28),sin(clock*6.283185+h*4.))*pulse*.15;
        vec2 q=p-center;float d=dot(q,q);
        if(d<first) {second=first;first=d;delta=q;phase=h;} else second=min(second,d);
    }
    return vec4(delta,sqrt(second)-sqrt(first),phase);
}
float themedBayer(vec2 cell) {
    const int values[16]=int[16](0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5);
    ivec2 q=ivec2(mod(cell,4.));
    return (float(values[q.y*4+q.x])+.5)/16.;
}
vec3 themedSyntax(float token) {
    int index=int(mod(token,6.));
    if(index==0)return vec3(.95,.55,.5);
    if(index==1)return vec3(.55,.85,1.);
    if(index==2)return vec3(.85,.65,1.);
    if(index==3)return vec3(.65,.95,.65);
    if(index==4)return vec3(1.,.85,.5);
    return vec3(.8,.85,.95);
}
