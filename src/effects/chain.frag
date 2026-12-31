#version 440
#extension GL_GOOGLE_include_directive : require
layout(location=0) in vec2 v_uv;
layout(location=0) out vec4 fragColor;
layout(binding=1) uniform sampler2D source;
layout(binding=2) uniform sampler2D shadow;
layout(binding=3) uniform sampler2D originalSource;
layout(std140,binding=0) uniform buf {
    mat4 layercake_matrix;
    float layercake_opacity;
    vec2 resolution;
    float blurPass;
    vec2 captureOrigin;
    vec2 canvasSize;
    float mode;
    float radius;
    float strength;
    vec4 tint;
    float maskCount;
    vec4 inverse0; vec4 inverse1; vec4 inverse2; vec4 inverse3;
    vec4 bounds0; vec4 bounds1; vec4 bounds2; vec4 bounds3;
    vec4 params0; vec4 params1; vec4 params2; vec4 params3;
    vec4 adjustment;
    vec4 parameters;
    vec4 featherRadii;
    vec4 maskExpansions;
} u;
#include "transition.glsl"
float sharpCoverage(vec2 screenPosition, vec4 inverse, vec4 bounds, vec4 params, float expansion) {
    vec2 p=mat2(inverse.xy,inverse.zw)*screenPosition+bounds.xy;
    vec2 halfSize=bounds.zw*0.5;
    if (min(halfSize.x,halfSize.y)+expansion <= 0.0) return 0.0;
    float distance;
    if (params.z > 1.5) {
        vec2 q=(p-halfSize)/max(halfSize,vec2(0.0001));
        distance=(length(q)-1.0)*min(halfSize.x,halfSize.y);
    } else {
        float r=clamp(params.x,0.0,min(halfSize.x,halfSize.y));
        vec2 q=abs(p-halfSize)-(halfSize-vec2(r));
        distance=length(max(q,vec2(0)))+min(max(q.x,q.y),0.0)-r;
    }
    distance-=expansion;
    return clamp(0.5-distance/max(fwidth(distance),0.001),0.0,1.0)*params.y;
}
float coverage(vec4 inverse, vec4 bounds, vec4 params, float feather, float expansion) {
    vec2 position=u.captureOrigin+v_uv*u.resolution;
    if (feather<=0.0) return sharpCoverage(position,inverse,bounds,params,expansion);
    // Feather each mask in canvas pixels BEFORE combining mask coverages.
    // Same bounded Gaussian approximation used by the GPU blur effect.
    float sigma=max(0.35,feather*0.12), sum=0.0, weights=0.0;
    for (int y=-3;y<=3;++y) for (int x=-3;x<=3;++x) {
        vec2 offset=vec2(x,y);
        float weight=exp(-dot(offset,offset)*0.5);
        vec2 samplePosition=position+offset*sigma;
        float alpha=sharpCoverage(samplePosition,inverse,bounds,params,expansion);
        if (any(lessThan(samplePosition,vec2(0))) || any(greaterThan(samplePosition,u.canvasSize))) alpha=0.0;
        sum+=alpha*weight; weights+=weight;
    }
    return sum/weights;
}
float combine(float current,float next,float mode) {
    if (mode > 2.5) return abs(current-next);
    if (mode > 1.5) return current*(1.0-next);
    if (mode > 0.5) return max(current,next);
    return current*next;
}
vec4 sampleAt(vec2 uv) {
    if (any(lessThan(uv,vec2(0))) || any(greaterThan(uv,vec2(1)))) return vec4(0);
    if (u.mode < 0.5 && u.blurPass < 1.5) {
        vec4 value = texture(shadow,uv);
        return u.parameters.w > 0.5 ? vec4(u.tint.rgb * u.tint.a, u.tint.a) * value.a : value;
    }
    return texture(source,uv);
}
void main() {
    if (u.mode == 70.0) {
        fragColor=sceneTransition((u.captureOrigin+v_uv*u.resolution)/u.canvasSize);
        return;
    }
    vec4 original=u.blurPass > 1.5 ? texture(originalSource,v_uv) : texture(source,v_uv);
    if (u.mode >= 19.0 && u.mode < 27.0) {
        vec2 aspect=vec2(u.resolution.x/u.resolution.y,1.0);
        vec2 q=(v_uv-u.adjustment.xy)*aspect;
        vec4 result=original;
        if (u.mode < 20.5) {
            int count=clamp(int(u.parameters.y),2,32);
            result=vec4(0);
            for(int i=0;i<32;++i) {
                if(i>=count) break;
                float f=(float(i)/float(count-1)-.5)*u.parameters.x;
                vec2 v=u.mode<19.5 ? mat2(cos(f),-sin(f),sin(f),cos(f))*q : q*(1.0+f);
                result+=sampleAt(u.adjustment.xy+v/aspect);
            }
            result/=float(count);
        } else if (u.mode < 21.5) {
            float r=length(q);
            vec2 v=q+q/max(r,.0001)*sin(r*u.parameters.y-u.parameters.z)*u.parameters.x;
            result=sampleAt(u.adjustment.xy+v/aspect);
        } else if (u.mode < 22.5) {
            float a=u.parameters.x*6.2831853*pow(max(0.0,1.0-length(q)/u.parameters.w),2.0);
            result=sampleAt(u.adjustment.xy+mat2(cos(a),-sin(a),sin(a),cos(a))*q/aspect);
        } else if (u.mode < 23.5) {
            result=sampleAt(u.adjustment.xy+q*(1.0+u.parameters.x*dot(q,q))/u.parameters.y/aspect);
        } else if (u.mode < 25.5) {
            vec4 light=vec4(0);
            for(int i=0;i<32;++i) {
                float f=(float(i)+.5)/32.0;
                float a=float(i)*2.39996323;
                vec2 offset=u.mode<24.5 ? vec2(cos(a),sin(a))*sqrt(f) :
                    vec2(cos(u.parameters.w),sin(u.parameters.w))*(f*2.0-1.0);
                vec4 c=sampleAt(v_uv+offset*u.parameters.x/u.resolution);
                vec3 rgb=c.a>0.0 ? c.rgb/c.a : vec3(0);
                float bright=max(max(rgb.r,rgb.g),rgb.b);
                light+=c*smoothstep(u.parameters.z,u.parameters.z+.1,bright);
            }
            light*=u.parameters.y/32.0;
            result=vec4(original.rgb+light.rgb,max(original.a,light.a));
        } else {
            float r=length(q);
            float core=exp(-r*r/max(.00001,pow(u.parameters.x/u.resolution.y,2.0)));
            float halo=exp(-abs(r-.18)*60.0)*.2;
            float a=clamp((core+halo)*u.parameters.y,0.0,1.0);
            result=vec4(original.rgb+vec3(1.0,.8,.55)*a,original.a+a*(1.0-original.a));
        }
        fragColor=result*u.layercake_opacity; return;
    }
    if (u.mode == 27.0 || u.mode == 29.0) {
        vec2 q=v_uv*u.resolution; vec4 c=original; float lum=dot(c.rgb/max(c.a,.0001),vec3(.299,.587,.114));
        if (u.mode<28.0) { vec2 p=v_uv-.5; p*=1.0+u.parameters.x*dot(p,p)*2.0; c=texture(source,clamp(p+.5,vec2(0),vec2(1))); float scan=.92+.08*sin(q.y*3.14159); c*=scan; c*=1.0-u.parameters.z*min(1.0,length(p)*1.4); }
        else { vec2 px=1./u.resolution; float e=length(texture(source,v_uv+vec2(px.x,0)).rgb-texture(source,v_uv-vec2(px.x,0)).rgb)+length(texture(source,v_uv+vec2(0,px.y)).rgb-texture(source,v_uv-vec2(0,px.y)).rgb); c=vec4(vec3(step(u.parameters.y,e))*c.a,c.a); }
        fragColor=c*u.layercake_opacity; return;
    }
    if (u.mode >= 33.0 && u.mode < 38.0) {
        vec4 c=original; vec3 straight=c.rgb/max(c.a,.0001); float lum=dot(straight,vec3(.299,.587,.114));
        if(u.mode<34.0) straight=mix(straight,vec3(1)-straight,u.parameters.x);
        else if(u.mode<35.0) straight=mix(straight,step(vec3(u.parameters.y),straight),u.parameters.x);
        else if(u.mode<36.0) straight=mix(straight,mix(u.tint.rgb,vec3(1),lum),u.parameters.x);
        else if(u.mode<37.0) { vec2 px=u.parameters.z/u.resolution; vec3 dx=texture(source,v_uv+vec2(px.x,0)).rgb-texture(source,v_uv-vec2(px.x,0)).rgb; vec3 dy=texture(source,v_uv+vec2(0,px.y)).rgb-texture(source,v_uv-vec2(0,px.y)).rgb; float edge=length(dx)+length(dy); straight=mix(straight,u.tint.rgb,clamp(edge*u.parameters.x,0.,1.)); }
        else { vec2 off=u.parameters.xy/u.resolution; float a=texture(source,clamp(v_uv-off,vec2(0),vec2(1))).a; c=vec4(u.tint.rgb*a*u.parameters.w,a*u.parameters.w); }
        fragColor=vec4(straight*c.a,c.a)*u.layercake_opacity; return;
    }
    if (u.mode >= 38.0 && u.mode < 42.0) {
        vec2 q=v_uv-.5; float r=length(q); vec2 uv=v_uv;
        if(u.mode<39.0) { float d=abs(r-u.parameters.y-u.parameters.w); float w=max(.001,u.parameters.z); float k=1.-smoothstep(0.,w,d); uv+=q/max(r,.001)*k*u.parameters.x; }
        else if(u.mode<40.0) { float a=atan(q.y,q.x); float w=sin(q.x*cos(u.parameters.w)+q.y*sin(u.parameters.w)*u.parameters.y-u.parameters.z)*u.parameters.x; uv+=vec2(cos(u.parameters.w),sin(u.parameters.w))*w; }
        else { float k=1.+(u.mode<41.0?1.:-1.)*u.parameters.x*(1.-smoothstep(u.parameters.y,u.parameters.y*.2,r)); uv=.5+q*k; }
        fragColor=texture(source,clamp(uv,vec2(0),vec2(1)))*u.layercake_opacity; return;
    }
    if (u.mode >= 42.0 && u.mode < 46.0) {
        vec4 c=original; vec3 rgb=c.rgb/max(c.a,.0001); float l=dot(rgb,vec3(.299,.587,.114));
        if(u.mode<43.0) rgb=mix(rgb,vec3(l+.43,l+.25,l-.05),u.parameters.x);
        else if(u.mode<44.0) { vec3 hi=max(rgb,vec3(0)); rgb=mix(rgb,vec3(l),u.parameters.x); rgb=(rgb-.5)*u.parameters.y+.5; }
        else if(u.mode<45.0) { float n=fract(sin(dot(floor(v_uv*u.resolution),vec2(12.9,78.2)))*43758.5)-.5; rgb=mix(rgb,vec3(l*.35,l*.9,l*.45)+n*u.parameters.z,u.parameters.x); }
        else { rgb=vec3(dot(rgb,vec3(.5,.3,.2)),dot(rgb,vec3(.2,.7,.1)),dot(rgb,vec3(.1,.2,.7))); rgb=(rgb-.5)*u.parameters.y+.5; rgb=mix(c.a>0.0 ? c.rgb/max(c.a,.0001) : vec3(0),rgb,u.parameters.x); }
        fragColor=vec4(clamp(rgb,0.,1.)*c.a,c.a)*u.layercake_opacity; return;
    }
    if (u.mode >= 46.0 && u.mode < 49.0) {
        vec2 px=1.0/u.resolution; vec4 c=original;
        if(u.mode<47.0) { vec2 cell=max(vec2(1),vec2(u.parameters.x)); vec2 base=floor(v_uv*u.resolution/cell)*cell; vec4 sum=vec4(0); for(int i=0;i<2;i++) for(int j=0;j<2;j++) sum+=texture(source,clamp((base+(vec2(i,j)+.5)*cell)/u.resolution,vec2(0),vec2(1))); c=sum*.25; }
        else if(u.mode<48.0) { vec2 d=vec2(cos(u.parameters.z),sin(u.parameters.z))*px*2.; vec3 a=texture(source,v_uv+d).rgb; vec3 b=texture(source,v_uv-d).rgb; vec3 rgb=clamp(vec3(.5)+ (a-b)*u.parameters.y,0.,1.); c=vec4(rgb,original.a); }
        else { vec3 a=texture(source,v_uv+vec2(px.x,0)).rgb, b=texture(source,v_uv-vec2(px.x,0)).rgb, d=texture(source,v_uv+vec2(0,px.y)).rgb, e=texture(source,v_uv-vec2(0,px.y)).rgb; float edge=length(a-b)+length(d-e); float v=1.-smoothstep(u.parameters.w,u.parameters.w+.25,edge); c=vec4(vec3(v)*original.a,original.a); }
        fragColor=c*u.layercake_opacity; return;
    }
    if (u.mode >= 60.0 && u.mode < 65.0) {
        vec2 uv=(u.captureOrigin+v_uv*u.resolution)/u.canvasSize;
        float progress=clamp(u.parameters.x,0.0,1.0);
        float coverage=0.0;
        if (u.mode < 61.0) {
            vec2 corner=uv;
            if (u.parameters.y==1.0 || u.parameters.y==3.0) corner.x=1.0-corner.x;
            if (u.parameters.y>=2.0) corner.y=1.0-corner.y;
            float coordinate=corner.x+corner.y;
            float edge=max(fwidth(coordinate),0.001);
            coverage=smoothstep(-edge,edge,2.0*progress-coordinate);
        } else if (u.mode < 62.0) {
            float radius=length((uv-0.5)*u.canvasSize);
            float edge=max(fwidth(radius),0.5);
            coverage=smoothstep(-edge,edge,progress*length(u.canvasSize)*0.5-radius);
        } else if (u.mode < 63.0) {
            float angle=atan(uv.x-0.5,0.5-uv.y);
            if (angle<0.0) angle+=6.2831853;
            float edge=max(fwidth(angle),0.001);
            coverage=smoothstep(-edge,edge,progress*6.2831853-angle);
        } else if (u.mode < 64.0) {
            float cell=fract((u.parameters.z>0.5 ? uv.y : uv.x)*u.parameters.y);
            float edge=max(fwidth(cell),0.001);
            coverage=smoothstep(-edge,edge,progress-cell);
        } else {
            float position=u.parameters.z==1.0 ? 1.0-uv.x :
                u.parameters.z==2.0 ? 1.0-uv.y :
                u.parameters.z==3.0 ? uv.y : uv.x;
            float softness=max(u.parameters.y,0.001);
            coverage=clamp((progress*(1.0+softness)-position)/softness,0.0,1.0);
        }
        fragColor=original*coverage*u.layercake_opacity; return;
    }
    if (u.mode >= 52.0) {
        vec2 q=v_uv-.5; vec4 c=original; float r=length(q);
        if(u.mode<53.0) { vec2 dir=normalize(-q+vec2(.0001)); vec4 rays=vec4(0); for(int i=1;i<=16;i++){float f=float(i)/16.; rays+=texture(source,clamp(v_uv+dir*f*u.parameters.x,vec2(0),vec2(1)))*pow(u.parameters.y,f*8.); } c=original+rays*(u.parameters.z/16.); }
        else if(u.mode<54.0) { float n=fract(sin(dot(floor(v_uv*u.resolution*.25+u.parameters.z),vec2(12.9,78.2)))*43758.5); c.rgb=mix(c.rgb,u.tint.rgb,u.parameters.x*u.parameters.y*n); }
        else if(u.mode<55.0) { float a=atan(q.y,q.x)-u.parameters.y; float beam=smoothstep(.8,.0,abs(sin(a*2.))); float glow=beam*smoothstep(1.2,.0,r); c.rgb+=u.tint.rgb*glow*u.parameters.x*(.5+.5*sin(u.parameters.z)); }
        else if(u.mode<56.0) { float n=sin(v_uv.y*u.parameters.y+u.parameters.z)*u.parameters.x; c=texture(source,clamp(v_uv+vec2(n,0),vec2(0),vec2(1))); }
        else { vec3 rgb=c.a>0.0 ? c.rgb/max(c.a,.0001) : vec3(0); float b=max(max(rgb.r,rgb.g),rgb.b); float g=smoothstep(u.parameters.z,u.parameters.z+.15,b)*u.parameters.x; c.rgb+=u.tint.rgb*g; }
        fragColor=c*u.layercake_opacity; return;
    }
    if (u.mode >= 49.0 && u.mode < 52.0) {
        vec2 px=1.0/u.resolution; float r=max(1.,u.parameters.x); float base=original.a; float neighbor=0.;
        for(int i=-4;i<=4;i++) for(int j=-4;j<=4;j++) { if(float(i*i+j*j)>r*r) continue; neighbor=(u.mode<50.0)?max(neighbor,texture(source,v_uv+vec2(i,j)*px).a):max(neighbor,1.-texture(source,v_uv+vec2(i,j)*px).a); }
        if(u.mode<50.0) fragColor=vec4(original.rgb, max(base,neighbor))*u.layercake_opacity;
        else if(u.mode<51.0) fragColor=vec4(original.rgb, min(base,1.-neighbor))*u.layercake_opacity;
        else { float edge=clamp(base-texture(source,v_uv+u.parameters.yz*px).a,0.,1.)*u.parameters.w; fragColor=vec4(original.rgb+u.tint.rgb*edge*(1.-base),max(base,edge))*u.layercake_opacity; }
        return;
    }
    // Built-in screen-space post effects. Parameters are intentionally packed
    // into two vec4s to match the shared uniform block.
    if (u.mode > 17.5) {
        vec2 p=floor(v_uv*u.resolution);
        float n=fract(sin(dot(vec2(p.x, floor(p.y/u.parameters.y)),vec2(12.9898,78.233)) + u.parameters.z)*43758.5453)-0.5;
        vec2 uv=clamp(v_uv + vec2(n*u.parameters.x, 0.0), vec2(0), vec2(1));
        vec4 c=texture(source,uv);
        float split=u.parameters.w;
        c.r=texture(source,clamp(uv+vec2(split,0),vec2(0),vec2(1))).r;
        c.b=texture(source,clamp(uv-vec2(split,0),vec2(0),vec2(1))).b;
        fragColor=c*u.layercake_opacity; return;
    }
    if (u.mode > 16.5) {
        float levels=max(2.0,u.parameters.x);
        vec3 rgb=original.a>0.0 ? original.rgb/original.a : vec3(0);
        rgb=floor(clamp(rgb,0,1)*(levels-1.0)+0.5)/(levels-1.0);
        fragColor=vec4(rgb*original.a,original.a)*u.layercake_opacity; return;
    }
    if (u.mode > 15.5) {
        vec2 px=1.0/u.resolution;
        vec4 sharpen=original* (1.0+4.0*u.parameters.x);
        sharpen-=texture(source,v_uv+vec2(px.x,0))*u.parameters.x;
        sharpen-=texture(source,v_uv-vec2(px.x,0))*u.parameters.x;
        sharpen-=texture(source,v_uv+vec2(0,px.y))*u.parameters.x;
        sharpen-=texture(source,v_uv-vec2(0,px.y))*u.parameters.x;
        fragColor=sharpen*u.layercake_opacity; return;
    }
    if (u.mode > 14.5) {
        vec2 q=v_uv-vec2(0.5); q.x*=u.resolution.x/u.resolution.y;
        float v=smoothstep(u.parameters.x-u.parameters.y,u.parameters.x,length(q));
        vec4 c=original; c.rgb*=mix(vec3(1),u.tint.rgb,v*u.parameters.z);
        fragColor=c*u.layercake_opacity; return;
    }
    if (u.mode > 12.5) {
        vec2 q=v_uv-vec2(0.5); q.x*=u.resolution.x/u.resolution.y;
        float radius=length(q); float depth=max(0.05,1.0-radius*u.parameters.x);
        float angle=atan(q.y,q.x)+u.parameters.z*radius;
        vec2 uv=vec2(cos(angle),sin(angle))*radius/depth*u.parameters.y+vec2(0.5);
        fragColor=texture(source,clamp(uv,vec2(0),vec2(1)))*u.layercake_opacity; return;
    }
    if (u.mode > 11.5) {
        vec2 d=vec2(u.parameters.x,0); vec4 l=texture(source,clamp(v_uv-d,vec2(0),vec2(1))); vec4 r=texture(source,clamp(v_uv+d,vec2(0),vec2(1)));
        fragColor=vec4(l.r,original.g,r.b,max(l.a,max(original.a,r.a)))*u.layercake_opacity; return;
    }
    if (u.mode > 10.5) {
        vec2 q=v_uv-vec2(0.5); float r=length(q); float k=1.0+u.parameters.x*r*r;
        vec2 uv=vec2(0.5)+q*k; fragColor=texture(source,clamp(uv,vec2(0),vec2(1)))*u.layercake_opacity; return;
    }
    if (u.mode > 9.5) {
        vec2 cell=max(vec2(1),vec2(u.parameters.x)); vec2 uv=(floor(v_uv*u.resolution/cell)+0.5)*cell/u.resolution;
        fragColor=texture(source,clamp(uv,vec2(0),vec2(1)))*u.layercake_opacity; return;
    }
    if (u.mode > 7.5) {
        fragColor=original*texture(shadow,v_uv).a*u.layercake_opacity;
        return;
    }
    if (u.mode > 6.5) {
        // Split seed halves preserve all 32 bits through float uniforms.
        uvec2 p=uvec2(v_uv*u.resolution);
        uint seed=uint(u.parameters.y)|(uint(u.parameters.z)<<16u);
        uint value=p.x*0x9e3779b1u ^ p.y*0x85ebca77u ^ seed*0xc2b2ae3du;
        value^=value>>16u; value*=0x7feb352du;
        value^=value>>15u; value*=0x846ca68bu; value^=value>>16u;
        float noise=(float(value)/4294967295.0-0.5)*u.parameters.x;
        vec3 rgb=original.a>0.0 ? original.rgb/original.a : vec3(0);
        fragColor=vec4(clamp(rgb+noise,0.0,1.0)*original.a,original.a)*u.layercake_opacity;
        return;
    }
    if (u.mode > 5.5) {
        vec2 p=floor(v_uv*u.resolution);
        vec2 offset=vec2(sin(p.y*u.parameters.z+u.parameters.w),
                         cos(p.x*u.parameters.z+u.parameters.w))*u.parameters.xy;
        ivec2 pixel=ivec2(clamp(floor(p+offset+0.5),vec2(0),u.resolution-1.0));
        fragColor=texelFetch(source,pixel,0)*u.layercake_opacity;
        return;
    }
    if (u.mode > 4.5) {
        int count=int(u.parameters.z);
        vec4 sum=vec4(0);
        for (int i=0;i<count;++i) {
            float progress=count<=1 ? 0.0 : float(i)/float(count-1)-0.5;
            sum+=sampleAt(v_uv-progress*u.parameters.xy/u.resolution);
        }
        fragColor=sum/float(max(count,1))*u.layercake_opacity;
        return;
    }
    if (u.mode > 3.5) {
        // Color math uses straight RGB; re-premultiply only at the output.
        vec3 rgb=original.a > 0.0 ? original.rgb/original.a : vec3(0);
        rgb=(rgb-0.5)*u.adjustment.y+0.5+u.adjustment.x;
        float luminance=dot(rgb,vec3(0.2126,0.7152,0.0722));
        rgb=clamp(mix(vec3(luminance),rgb,u.adjustment.z),0.0,1.0);
        float hi=max(rgb.r,max(rgb.g,rgb.b));
        float lo=min(rgb.r,min(rgb.g,rgb.b));
        float chroma=hi-lo;
        if (chroma > 0.00001 && u.adjustment.w != 0.0) {
            // Rotating HSL hue preserves both chroma and the minimum channel.
            float h=hi==rgb.r ? (rgb.g-rgb.b)/chroma
                  : hi==rgb.g ? (rgb.b-rgb.r)/chroma+2.0 : (rgb.r-rgb.g)/chroma+4.0;
            h=mod(h+u.adjustment.w/60.0,6.0);
            vec3 wheel=clamp(abs(mod(h+vec3(0,4,2),6.0)-3.0)-1.0,0.0,1.0);
            rgb=lo+chroma*wheel;
        }
        fragColor=vec4(rgb*original.a,original.a)*u.layercake_opacity;
        return;
    }
    if (u.mode > 0.5 && u.mode < 1.5) {
        // The first mask initializes coverage; its mode is intentionally ignored.
        float alpha=coverage(u.inverse0,u.bounds0,u.params0,u.featherRadii.x,u.maskExpansions.x);
        if (u.maskCount > 1.5) alpha=combine(alpha,coverage(u.inverse1,u.bounds1,u.params1,u.featherRadii.y,u.maskExpansions.y),u.params1.w);
        if (u.maskCount > 2.5) alpha=combine(alpha,coverage(u.inverse2,u.bounds2,u.params2,u.featherRadii.z,u.maskExpansions.z),u.params2.w);
        if (u.maskCount > 3.5) alpha=combine(alpha,coverage(u.inverse3,u.bounds3,u.params3,u.featherRadii.w,u.maskExpansions.w),u.params3.w);
        fragColor=original*alpha*u.layercake_opacity;
        return;
    }
    vec4 blurred=sampleAt(v_uv);
    if (u.radius > 0.0) {
        float sigma=max(0.35,u.radius*0.12);
        vec4 sum=vec4(0); float weights=0;
        if (u.blurPass > 0.5) {
            for (int i=-3;i<=3;++i) {
                vec2 offset=u.blurPass < 1.5 ? vec2(i,0) : vec2(0,i);
                float weight=exp(-float(i*i)*0.5);
                sum+=sampleAt(v_uv+offset*sigma/u.resolution)*weight;
                weights+=weight;
            }
        } else for(int y=-3;y<=3;++y) for(int x=-3;x<=3;++x) {
            vec2 offset=vec2(x,y);
            float weight=exp(-dot(offset,offset)*0.5);
            sum+=sampleAt(v_uv+offset*sigma/u.resolution)*weight;
            weights+=weight;
        }
        blurred=sum/weights;
    }
    if (u.blurPass > 0.5 && u.blurPass < 1.5) {
        fragColor=blurred*u.layercake_opacity;
        return;
    }
    if (u.mode < 0.5) fragColor=original+blurred*(1.0-original.a);
    else if (u.mode > 2.5) {
        vec4 glow=vec4(u.tint.rgb*u.tint.a,u.tint.a)*blurred.a*u.strength;
        fragColor=original+glow*(1.0-original.a);
    } else fragColor=blurred;
    fragColor*=u.layercake_opacity;
}
