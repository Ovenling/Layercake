#version 440
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {mat4 layercake_matrix; float layercake_opacity; float layercake_time; vec2 layercake_resolution; float scale; float speed; float strength; float anim; float angle; float radius; float seed; float octaves; float turns; float segments; float depth; float twist;};
float hash(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031+seed*.001);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*f*(f*(f*6.-15.)+10.);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);}
float fbm(vec2 p){float v=0.,a=.5,w=0.;for(int i=0;i<8;i++){if(float(i)>=octaves)break;v+=a*noise(p);w+=a;p=mat2(.8,-.6,.6,.8)*p*2.+13.;a*=.5;}return v/max(w,.001);}
float voronoi(vec2 p){vec2 id=floor(p),f=fract(p);float d=10.;for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){vec2 k=vec2(x,y);vec2 point=vec2(hash(id+k),hash(id+k+71.));d=min(d,length(k+point-f));}return d;}
vec4 ramp(float v){/* RAMP */}
void main(){float t=layercake_time*speed;vec2 p=(v_uv-.5)*vec2(layercake_resolution.x/layercake_resolution.y,1.)*scale; p=mat2(cos(angle),-sin(angle),sin(angle),cos(angle))*p; p+=vec2(anim,0.);float aa=max(length(fwidth(p))*.5,.001);float v=0.;/* GENERATOR */ vec4 c=ramp(clamp(v,0.,1.));fragColor=vec4(c.rgb*c.a,c.a)*layercake_opacity;}
