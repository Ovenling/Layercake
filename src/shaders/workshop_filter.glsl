#include "atelier_filter.glsl"
// Nearest center in the two interleaved point-up hexagonal lattices.
vec2 workshopHex(vec2 p) {
    vec2 period=vec2(1.7320508,3.);
    vec2 a=mod(p,period)-period*.5;
    vec2 b=mod(p-period*.5,period)-period*.5;
    return dot(a,a)<dot(b,b)?a:b;
}
float workshopCurve(vec2 p,vec2 a,vec2 b,vec2 c) {
    float result=100.;vec2 previous=a;
    for(int i=1;i<=8;++i) {
        float t=float(i)/8.;vec2 next=mix(mix(a,b,t),mix(b,c,t),t);
        result=min(result,atelierSegment(p,previous,next));previous=next;
    }
    return result;
}
// xy is the vector from the nearest pebble center; z is the gap to its neighbor.
vec3 workshopPebble(vec2 p,float seed) {
    vec2 cell=floor(p),delta=vec2(0);float first=100.,second=100.;
    for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x) {
        vec2 id=cell+vec2(x,y);
        vec2 center=id+.5+.55*(vec2(backgroundHash(id,seed),backgroundHash(id+37.,seed))-.5);
        vec2 q=p-center;float d=dot(q,q);
        if(d<first) {second=first;first=d;delta=q;} else second=min(second,d);
    }
    return vec3(delta,sqrt(second)-sqrt(first));
}
vec2 workshopStar(vec2 id,float seed,float clock,float drift) {
    float h=backgroundHash(id,seed)*6.283185;
    return id+.5+drift*.4*vec2(cos(clock*6.283185+h),sin(clock*6.283185+h*1.7));
}
