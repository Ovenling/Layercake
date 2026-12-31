#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount;
    float spacing;
    float synapse;
    float branching;
    float activation;
    float retention;
    vec3 tint;
    float seed;
    float speed;
    float phase;
    float time_offset;
} ubuf;
#include "aicolor_filter.glsl"
void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    float spacing=clamp(ubuf.spacing,20.,120.),seed=clamp(ubuf.seed,0.,65535.);
    float radius=clamp(ubuf.synapse,.6,6.),branching=clamp(ubuf.branching,0.,1.);
    vec2 p=v_uv*fxResolution()/spacing,base=floor(p);
    float clock=fxClock(),network=0.,light=0.;
    // Directed layers have diagonal branches rather than a rectangular wire grid.
    for(int x=-1;x<=1;++x)for(int y=-2;y<=2;++y) {
        vec2 id=base+vec2(x,y),a=aicolorNode(id,seed);
        float h=backgroundHash(id+7.,seed);
        float nodeDistance=length(p-a)*spacing;
        float nodeMask=1.-smoothstep(radius,radius+.85,nodeDistance);
        float nodePulse=.35+.65*pow(.5+.5*cos(clock*2.*fxPi-id.x*1.4+h*3.),4.);
        network=max(network,nodeMask);
        light=max(light,nodeMask*nodePulse);
        for(int branch=0;branch<3;++branch) {
            vec2 other=id+vec2(1,float(branch)-1.),b=aicolorNode(other,seed);
            vec2 middle=mix(a,b,.5)+vec2(0,(h-.5)*.22);
            float distance=min(atelierSegment(p,a,middle),atelierSegment(p,middle,b))*spacing;
            float weight=branch==1?1.:branching;
            float line=(1.-smoothstep(max(.35,radius*.22),max(.35,radius*.22)+.8,distance))*weight;
            float along=clamp(dot(p-a,b-a)/max(dot(b-a,b-a),.0001),0.,1.);
            float pulse=pow(.5+.5*cos((along+id.x*.22-clock)*2.*fxPi+h),12.);
            network=max(network,line*.55);
            light=max(light,line*pulse);
        }
    }
    vec3 sourceColor=fxStraight(original);
    vec3 tint=clamp(ubuf.tint,vec3(0),vec3(1));
    vec3 color=sourceColor*(.08+.7*clamp(ubuf.retention,0.,1.));
    color+=mix(sourceColor,tint,.7)*network*.6;
    color+=mix(tint,vec3(1),.2)*light*clamp(ubuf.activation,0.,2.);
    fragColor=fxFinish(original,fxPaint(color,original.a));
}
