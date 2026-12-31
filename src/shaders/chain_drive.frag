#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution;
    float amount; float width; float link_size; float thickness; float twist; float shine;
    vec3 color; vec3 accent_color; float seed; float speed; float phase; float time_offset;
} ubuf;
#include "living_border.glsl"
#include "living_objects.glsl"

void main() {
    vec4 original=texture(source,v_uv);
    if(ubuf.amount<=0.) {fragColor=original*ubuf.layercake_opacity;return;}
    LivingBorder b=livingBorder(v_uv*fxResolution(),ubuf.width);
    if(b.band.strength<=.001) {
        fragColor=original*ubuf.layercake_opacity;return;
    }
    float size=clamp(ubuf.link_size,10.,32.),tube=clamp(ubuf.thickness,1.,4.)*.62;
    float twist=clamp(ubuf.twist,0.,1.),shine=clamp(ubuf.shine,0.,1.);
    vec3 metal=clamp(ubuf.color,0.,1.),bright=clamp(ubuf.accent_color,0.,1.);
    vec4 paint=vec4(0.),shadows=vec4(0.),rear=vec4(0.);
    // Complete spatial passes keep links from adjacent contour loops visible.
    // Edge-on rear rails pass under every face link; their front rails cross
    // above it. The atlas supplies an even, closed alternation for each loop.
    for(int pass=0;pass<3;++pass) {
        LivingObjects objects=livingObjects(b.pixel);
        for(int visit=0;visit<livingObjectLimit();++visit) {
            LivingBorder item;float id,pitch,target;
            if(!livingNext(objects,b,item,id,pitch,target))break;
            float turned=mod(id,2.);
            if((pass==1 && turned>.5) || (pass==2 && turned<.5))continue;
            vec4 pose=livingPose(item,target,size);
            vec2 delta=b.pixel-pose.xy;
            vec2 outward=vec2(pose.w,-pose.z);
            vec2 q=vec2(dot(delta,pose.zw),dot(delta,outward));
            float tilt=turned*fxPi*.5+twist*.38*sin(item.clock*1.7+id*.83+livingRandom(item,id,41.));
            float radius=max(.8,min(size*.29,b.halfWidth*.59)*max(.19,abs(cos(tilt)))-tube*.35);
            float straight=max(.3,size*.5-tube-radius);
            vec2 centerline=vec2(q.x-clamp(q.x,-straight,straight),q.y);
            float radial=length(centerline),distance=radial-radius;
            if(pass==0) {
                float shadow=borderStroke(length(vec2(q.x-clamp(q.x,-straight,straight),q.y-1.2))-radius,tube+.6,b.aa);
                shadows=edgeOver(shadows,vec3(.025,.03,.04),shadow*.45);
                if(turned<.5)continue;
            }
            float coverage=borderStroke(distance,tube,b.aa)*.99;
            if(turned>.5) {
                float front=coverage*smoothstep(-b.aa*.45,b.aa*.45,q.y);
                // Complementary premultiplied coverage retains a solid rail
                // where its front and rear halves meet through antialiasing.
                coverage=pass==0?(coverage-front)/max(1.-front,.00001):front;
            }
            if(coverage<=0.)continue;
            vec2 gradient=centerline/max(radial,.0001);
            float across=clamp(distance/tube,-1.,1.);
            vec3 normal=vec3(gradient*across,sqrt(max(0.,1.-across*across)));
            vec2 light2=vec2(dot(normalize(vec2(-.5,-.85)),pose.zw),dot(normalize(vec2(-.5,-.85)),outward));
            vec3 light=normalize(vec3(light2,.95));
            float diffuse=max(dot(normal,light),0.);
            float specular=pow(max(dot(normal,normalize(light+vec3(0.,0.,1.))),0.),15.);
            vec3 steel=metal*(.3+.48*diffuse+.16*normal.z);
            steel=mix(steel,bright,clamp(specular*shine*.92,0.,1.));
            float edge=1.-smoothstep(.55,1.,abs(across));
            steel*=.6+.4*edge;
            if(pass==0)rear=edgeOver(rear,steel,coverage);
            else paint=edgeOver(paint,steel,coverage);
        }
        if(pass==0)paint=rear+shadows*(1.-rear.a);
    }
    fragColor=livingComposite(original,paint,b);
}
