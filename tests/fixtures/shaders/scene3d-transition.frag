#version 440
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
 mat4 layercake_matrix; float layercake_opacity; float layercake_time; float layercake_frame;
 float layercake_fps; vec2 layercake_resolution;
} ubuf;
layout(binding=1) uniform sampler2D sourceTexture;
void main(){
 vec2 p=v_uv; float t=ubuf.layercake_time;
 vec3 c=vec3(.025,.017,.10);
 for(int i=0;i<5;i++){
  float f=float(i); float y=.53+.19*sin(p.x*4.+t*.55+f*.57)+.065*sin(p.x*11.-t*.8+f);
  float d=abs(p.y-y); float glow=exp(-d*(18.+f*4.));
  vec3 color=.5+.5*cos(vec3(0.,2.,4.)+f*.8+p.x*3.-t*.2);
  c+=color*glow*.16;
  c+=color*pow(glow,18.)*.4;
 }
 float stars=pow(max(0.,sin(p.x*347.+sin(p.y*98.))*sin(p.y*289.)),48.);
 c+=stars*.24;
 float vignette=1.-.35*length((p-.5)*1.4);
 fragColor=vec4(c*vignette*ubuf.layercake_opacity,ubuf.layercake_opacity);
}
