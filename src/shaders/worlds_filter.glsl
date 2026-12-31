#include "themed_filter.glsl"
float worldsStroke(float d,float width,float aa) {return 1.-smoothstep(width,width+aa,d);}
float worldsAngle(vec2 p) {return dot(p,p)>1e-12?atan(p.y,p.x):0.;}
float worldsPolygon(vec2 p,float sides,float radius) {
    float sector=2.*fxPi/sides,angle=worldsAngle(p);
    return length(p)*cos(mod(angle+sector*.5,sector)-sector*.5)-radius;
}
float worldsRune(vec2 p,float code) {
    float d=atelierSegment(p,vec2(0,-.32),vec2(0,.32));
    for(int i=0;i<4;++i) {
        float bit=mod(floor(code/pow(2.,float(i))),2.);
        float y=-.24+float(i)*.16,side=mod(float(i),2.)*2.-1.;
        if(bit>.5)d=min(d,atelierSegment(p,vec2(0,y),vec2(side*.23,y-.15)));
        else d=min(d,atelierSegment(p,vec2(side*.23,y),vec2(0,y+.12)));
    }
    return d;
}
