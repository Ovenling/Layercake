#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    vec4 parameters;
    vec4 transitionA; vec4 transitionB; vec4 transitionC; vec4 transitionD; vec4 transitionE;
    vec2 transitionF;
    vec4 materialColor;
    vec4 paperParameters;
    vec2 canvasSize;
} u;
layout(binding=1) uniform sampler2D foreground;
layout(binding=2) uniform sampler2D backdrop;
layout(binding=3) uniform sampler2D matte;
#include "paired_transition.glsl"
float blend(float b, float s, int mode) {
    if (mode==1) return b*s;
    if (mode==2) return b+s-b*s;
    if (mode==3) return b<=0.5 ? 2*b*s : 1-2*(1-b)*(1-s);
    if (mode==4) return min(b,s);
    if (mode==5) return max(b,s);
    if (mode==6) return b==0 ? 0 : s>=1 ? 1 : min(1,b/(1-s));
    if (mode==7) return b>=1 ? 1 : s==0 ? 0 : 1-min(1,(1-b)/s);
    if (mode==8) return s<=0.5 ? 2*b*s : 1-2*(1-b)*(1-s);
    if (mode==9) {
        float d = b<=0.25 ? ((16*b-12)*b+4)*b : sqrt(b);
        return s<=0.5 ? b-(1-2*s)*b*(1-b) : b+(2*s-1)*(d-b);
    }
    if (mode==10) return abs(b-s);
    if (mode==11) return b+s-2*b*s;
    return s;
}
void main() {
    if (int(u.parameters.x)==15) { fragColor=pairedSceneTransition(v_uv)*u.layercake_opacity; return; }
    vec4 b=texture(backdrop,v_uv);
    vec4 s=texture(foreground,v_uv);
    if (u.parameters.z>0.5) { fragColor=b*u.layercake_opacity; return; }
    if (u.parameters.w>0.5) {
        vec4 m=texture(matte,v_uv);
        float factor=m.a;
        int mode=int(u.parameters.y);
        if (mode>=2) {
            // Match qGray's integer weights and the CPU matte's truncation.
            vec3 rgb=m.a>0 ? floor(clamp(m.rgb/m.a,0,1)*255+0.5) : vec3(0);
            float gray=floor(dot(rgb,vec3(11,16,5))/32);
            factor=floor(gray*floor(m.a*255+0.5)/255)/255;
        }
        if ((mode%2)==1) factor=1-factor;
        float alpha=floor(floor(s.a*255+0.5)*factor+0.0001)/255;
        s=s.a>0 ? vec4(s.rgb*(alpha/s.a),alpha) : vec4(0);
    }
    int mode=int(u.parameters.x);
    if (mode==14) { fragColor=max(s-b,vec4(0))*u.layercake_opacity; return; }
    if (mode>=12) { fragColor=min(s+b,vec4(1))*u.layercake_opacity; return; }
    vec3 bc=b.a>0 ? b.rgb/b.a : vec3(0);
    vec3 sc=s.a>0 ? s.rgb/s.a : vec3(0);
    vec3 mixed=vec3(blend(bc.r,sc.r,mode),blend(bc.g,sc.g,mode),blend(bc.b,sc.b,mode));
    fragColor=vec4((1-s.a)*b.rgb+(1-b.a)*s.rgb+b.a*s.a*mixed,s.a+b.a-s.a*b.a)*u.layercake_opacity;
}
