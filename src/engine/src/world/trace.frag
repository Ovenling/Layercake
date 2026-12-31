#version 440
// The top-level tree selects instances. Each instance points into a separate
// local-space tree, so moving the camera or an object never rebuilds triangles.
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform Viewport {
    mat4 camera;
    vec4 view;
    vec4 screen;
    vec4 background;
    vec4 light;
    uvec4 counts;
} u;
struct Node { vec4 lo; vec4 hi; uvec4 data; };
struct Triangle { vec4 p; vec4 ab; vec4 ac; vec4 na; vec4 nb; vec4 nc; vec4 colors[3]; };
struct Instance {
    mat4 local;
    uvec4 offsets;
    vec4 color; vec4 emissive; vec4 surface;
    uvec4 maps; vec4 uv;
};
struct Light {vec4 position; vec4 direction; vec4 color; vec4 ambient; vec4 settings;};
layout(std430,binding=1) readonly buffer Nodes {Node nodes[];};
layout(std430,binding=2) readonly buffer Geometry {Triangle triangles[];};
layout(std430,binding=3) readonly buffer Objects {Instance objects[];};
layout(std430,binding=4) readonly buffer Lights {Light lamps[];};
layout(std430,binding=5) readonly buffer Images {uint pixels[];};
const float pi=3.14159265359;
const uint invalid=0xffffffffu;

vec3 srgb(vec3 c){
    c=clamp(c,0.,1.);
    return mix(12.92*c,1.055*pow(c,vec3(1./2.4))-.055,greaterThan(c,vec3(.0031308)));
}
vec3 linearize(vec3 c){
    return mix(c/12.92,pow((c+.055)/1.055,vec3(2.4)),greaterThan(c,vec3(.04045)));
}
vec4 fetchPixel(uint start,ivec2 pos,ivec2 size,bool hdr,bool panorama){
    pos.x=(pos.x%size.x+size.x)%size.x;
    pos.y=panorama?clamp(pos.y,0,size.y-1):(pos.y%size.y+size.y)%size.y;
    uint bits=pixels[start+uint(pos.y*size.x+pos.x)];
    vec4 c=unpackUnorm4x8(bits);
    if(hdr)c=vec4(c.rgb*(255./256.)*exp2(float(bits>>24u)-128.),1.);
    return c;
}
vec4 imageAt(uint address,vec2 uv,bool color,bool panorama){
    if(address==0u)return vec4(1.);
    ivec2 size=ivec2(pixels[address],pixels[address+1u]);
    bool hdr=pixels[address+2u]!=0u;
    vec2 p=(panorama?uv:fract(uv))*vec2(size)-.5;
    ivec2 at=ivec2(floor(p));
    vec2 t=fract(p);
    uint first=address+4u;
    vec4 a=fetchPixel(first,at,size,hdr,panorama);
    vec4 b=fetchPixel(first,at+ivec2(1,0),size,hdr,panorama);
    vec4 c=fetchPixel(first,at+ivec2(0,1),size,hdr,panorama);
    vec4 d=fetchPixel(first,at+ivec2(1),size,hdr,panorama);
    vec4 value=mix(mix(a,b,t.x),mix(c,d,t.x),t.y);
    if(!hdr&&color)value.rgb=linearize(value.rgb);
    return value;
}
vec3 env(vec3 d){
    vec2 uv=vec2(.5+atan(d.z,d.x)/(2.*pi),.5-asin(clamp(d.y,-1.,1.))/pi);
    return imageAt(u.counts.w,uv,true,true).rgb*u.light.x;
}

struct Ray{vec3 origin;vec3 direction;vec3 inv;};
Ray ray(vec3 origin,vec3 dir){
    return Ray(origin,dir,1./mix(dir,vec3(1e-20),lessThan(abs(dir),vec3(1e-20))));
}
struct Hit {float t;uint instance;uint face;vec2 uv;};
bool bounds(Node node,Ray r,float nearPlane,float farPlane){
    vec3 a=(node.lo.xyz-r.origin)*r.inv,b=(node.hi.xyz-r.origin)*r.inv;
    vec3 lo=min(a,b),hi=max(a,b);
    return max(max(lo.x,lo.y),max(lo.z,nearPlane))<=min(min(hi.x,hi.y),min(hi.z,farPlane));
}
bool intersect(Ray r,uint index,bool twoSided,float minimum,inout Hit hit){
    vec3 ab=triangles[index].ab.xyz,ac=triangles[index].ac.xyz;
    vec3 p=cross(r.direction,ac);
    float det=dot(ab,p);
    if((twoSided?abs(det):det)<1e-12)return false;
    vec3 dp=r.origin-triangles[index].p.xyz;
    float v=dot(dp,p)/det;
    if(v<0.||v>1.)return false;
    vec3 q=cross(dp,ab);
    float w=dot(r.direction,q)/det;
    if(w<0.||v+w>1.)return false;
    float t=dot(ac,q)/det;
    if(t<=minimum||t>=hit.t)return false;
    hit.t=t;hit.face=index;hit.uv=vec2(v,w);
    return true;
}
bool localTrace(uint objectIndex,Ray world,float minimum,bool shadow,inout Hit hit){
    uvec4 offsets=objects[objectIndex].offsets;
    uint flags=offsets.z;
    if(shadow&&((flags&1u)==0u||objects[objectIndex].color.a<=.001))return false;
    bool both=shadow||(flags&4u)!=0u;
    mat4 inv=objects[objectIndex].local;
    Ray r=ray((inv*vec4(world.origin,1.)).xyz,mat3(inv)*world.direction);
    uint root=offsets.x,end=nodes[root].data.x;
    uint i=0u;
    while(i<end){
        Node node=nodes[root+i];
        if(!bounds(node,r,minimum,hit.t)){i=node.data.x;continue;}
        i++;
        uint start=offsets.y+node.data.y;
        for(uint j=start;j<start+node.data.z;j++){
            if(intersect(r,j,both,minimum,hit)){
                hit.instance=objectIndex;
                if(shadow)return true;
            }
        }
    }
    return false;
}
Hit traceRay(Ray r,float minimum,float maximum,bool shadow){
    Hit hit=Hit(maximum,invalid,invalid,vec2(0.));
    if(u.counts.y==0u)return hit;
    uint root=u.counts.x,end=nodes[root].data.x;
    uint i=0u;
    while(i<end){
        Node node=nodes[root+i];
        if(!bounds(node,r,minimum,hit.t)){i=node.data.x;continue;}
        i++;
        for(uint j=node.data.y;j<node.data.y+node.data.z;j++){
            if(localTrace(j,r,minimum,shadow,hit))return hit;
        }
    }
    return hit;
}
float schlickWeight(float v){
    float k=clamp(1.-v,0.,1.);
    return k*k*k*k*k;
}
vec3 fresnel(vec3 F0,float v){
    return F0+(1.-F0)*schlickWeight(v);
}
vec3 shade(vec3 base,vec3 normal,vec3 point,vec3 eye,float rough,float metal,float specular,uint flags){
    float nv=max(dot(normal,eye),.0001);
    float alpha=max(rough*rough,.0025);
    float a2=alpha*alpha;
    vec3 F0=mix(vec3(.04),base,metal);
    // The authored material attenuates diffuse energy at the incident and
    // exit surfaces. A pure metal receives no diffuse ambient lighting.
    vec3 diffuse=base*(1.-metal)*(1.-metal);
    vec3 lit=vec3(0.);
    for(uint i=0u;i<u.counts.z;i++){
        Light lamp=lamps[i];
        bool pointLight=lamp.position.w>.5;
        vec3 delta=pointLight?lamp.position.xyz-point:-lamp.direction.xyz;
        float distanceToLight=pointLight?length(delta):1e20;
        vec3 l=normalize(delta);
        float nl=dot(normal,l);
        lit+=diffuse*lamp.ambient.rgb;
        if(nl<=0.)continue;
        // Light distances are expressed in hundreds of scene units.
        float distanceUnits=distanceToLight*.01;
        float brightness=pointLight?1./(1.+distanceUnits*distanceUnits):1.;
        if(lamp.position.w>1.5){
            brightness*=smoothstep(lamp.settings.x,max(lamp.settings.y,lamp.settings.x+1e-6),dot(-l,lamp.direction.xyz));
        }
        if(brightness<=.0001)continue;
        if((flags&2u)!=0u&&lamp.direction.w>0.){
            float bias=max(.0002,length(point)*.000002);
            Hit occluder=traceRay(ray(point+normal*bias,l),bias,distanceToLight-bias,true);
            if(occluder.face!=invalid)brightness*=1.-lamp.direction.w;
        }
        vec3 irradiance=lamp.color.rgb*nl*brightness;
        if(specular==0.){
            lit+=irradiance*diffuse;
            continue;
        }
        // GGX normal distribution, Smith visibility and Schlick Fresnel.
        vec3 h=normalize(eye+l);
        float nh=max(dot(normal,h),0.);
        vec3 f=fresnel(F0,max(dot(eye,h),0.));
        float den=nh*nh*(a2-1.)+1.;
        float distribution=a2/max(1e-10,pi*den*den);
        float visibility=.5/max(1e-5,nl*sqrt(nv*nv*(1.-a2)+a2)+nv*sqrt(nl*nl*(1.-a2)+a2));
        // Burley diffuse includes retroreflection on rough surfaces.
        float lh=max(dot(l,h),0.);
        float grazing=2.*rough*lh*lh-.5;
        float response=(1.+grazing*schlickWeight(nl))*(1.+grazing*schlickWeight(nv));
        lit+=irradiance*(diffuse*response+distribution*visibility*f*specular);
    }
    if(u.counts.w!=0u&&u.light.x>0.){
        vec3 r=reflect(-eye,normal);
        vec3 f=fresnel(F0,nv);
        vec3 ambient=env(normal);
        vec3 axis=normalize(cross(r,abs(r.y)<.99?vec3(0.,1.,0.):vec3(1.,0.,0.)));
        vec3 up=cross(axis,r);
        vec3 radiance=env(r)*.25;
        for(int i=0;i<6;i++){
            float a=float(i)*(2.*pi/6.);
            radiance+=env(normalize(r+alpha*(cos(a)*axis+sin(a)*up)))*.125;
        }
        lit+=ambient*diffuse+radiance*f*(1.-.45*rough)*specular;
    }
    return lit;
}
vec4 surface(Ray r,Hit hit){
    Instance obj=objects[hit.instance];
    Triangle tri=triangles[hit.face];
    vec3 weight=vec3(1.-hit.uv.x-hit.uv.y,hit.uv);
    vec2 a=vec2(tri.p.w,tri.na.w),b=vec2(tri.ab.w,tri.nb.w),c=vec2(tri.ac.w,tri.nc.w);
    vec2 uv=(a*weight.x+b*weight.y+c*weight.z)*obj.uv.zw;
    float cs=cos(obj.surface.z),sn=sin(obj.surface.z);
    uv=obj.uv.xy+mat2(cs,sn,-sn,cs)*uv;
    vec4 color=obj.color*imageAt(obj.maps.x,uv,true,false)*
        (tri.colors[0]*weight.x+tri.colors[1]*weight.y+tri.colors[2]*weight.z);
    if(color.a<obj.emissive.w)return vec4(0.);
    vec3 lit=color.rgb;
    if((obj.offsets.z&8u)==0u){
        vec3 n=normalize(tri.na.xyz*weight.x+tri.nb.xyz*weight.y+tri.nc.xyz*weight.z);
        if(obj.maps.y!=0u){
            vec2 x=b-a,y=c-a;
            float det=x.x*y.y-y.x*x.y;
            if(abs(det)>1e-7){
                vec3 tangent=(tri.ab.xyz*y.y-tri.ac.xyz*x.y)/det;
                tangent=normalize(tangent-n*dot(n,tangent));
                vec3 bitangent=cross(n,tangent)*sign(det);
                vec3 tex=imageAt(obj.maps.y,uv,false,false).rgb*2.-1.;
                n=normalize(mat3(tangent,bitangent,n)*tex);
            }
        }
        n=normalize(transpose(mat3(obj.local))*n);
        if(dot(n,r.direction)>0.)n=-n;
        bool combined=(obj.offsets.z&16u)!=0u;
        vec3 rm=imageAt(obj.maps.z,uv,false,false).rgb;
        vec3 mm=imageAt(obj.maps.w,uv,false,false).rgb;
        float rough=obj.surface.x*(combined?rm.g:rm.r);
        float metal=obj.surface.y*(combined?mm.b:mm.r);
        if(u.light.y>.5){
            float curvature=length(tri.nb.xyz-tri.na.xyz)/max(1.e-5,length(tri.ab.xyz));
            float footprint=2.*u.view.y*(u.screen.z>.5?1.:hit.t)/u.screen.y;
            float variance=curvature*footprint*length(mat3(obj.local)[0]);
            rough=min(1.,sqrt(rough*rough+min(.18,variance*.75)));
        }
        lit=shade(color.rgb,n,r.origin+hit.t*r.direction,normalize(-r.direction),rough,metal,obj.surface.w,obj.offsets.z);
    }
    return vec4(srgb(lit+obj.emissive.rgb)*color.a,color.a);
}
vec4 sampleScene(vec2 uv){
    vec2 p=(uv*vec2(2.,-2.)+vec2(-1.,1.))*u.view.xy;
    bool ortho=u.screen.z>.5;
    vec3 local=vec3(p,0.);
    Ray r=ray(u.camera[3].xyz+mat3(u.camera)*(ortho?local:vec3(0.)),
               mat3(u.camera)*(ortho?vec3(0.,0.,-1.):vec3(p,-1.)));
    float minimum=u.view.z;
    vec4 result=vec4(0.);
    for(int depth=0;depth<12;depth++){
        Hit hit=traceRay(r,minimum,u.view.w,false);
        if(hit.face==invalid)break;
        result+=(1.-result.a)*surface(r,hit);
        if(result.a>=.9999)break;
        minimum=hit.t+max(1e-5,hit.t*1.e-6);
    }
    return result+(1.-result.a)*vec4(u.background.rgb*u.background.a,u.background.a);
}
void main(){
    vec2 inv=1./u.screen.xy;
    vec2 x=u.screen.w>.5?vec2(.25,.25):vec2(.375,.125);
    vec2 y=vec2(-x.y,x.x);
    fragColor=.25*(sampleScene(v_uv+x*inv)+sampleScene(v_uv-x*inv)+sampleScene(v_uv+y*inv)+sampleScene(v_uv-y*inv));
}
