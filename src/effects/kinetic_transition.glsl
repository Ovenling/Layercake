// Original motion kernels; keep aligned with Kernel::kinetic.
vec4 kineticSceneTransition(vec2 uv,int style,float aspect) {
    float p=u.transitionA.y,ease=smoothstep(0.0,1.0,p),envelope=sin(pairPi*p);
    int direction=int(u.transitionA.w);
    float frequency=u.transitionC.y,intensity=u.transitionC.z,seed=u.transitionC.x,stagger=u.transitionE.x;
    float perspective=u.transitionE.y,cellSize=u.transitionB.z;
    vec2 origin=u.transitionB.xy,center=origin*vec2(aspect,1),q=pairOrient(uv,direction);
    float farthest=length(max(center,vec2(aspect,1)-center));
    vec2 pixels=direction>=2?u.canvasSize.yx:u.canvasSize;
    vec4 a=pairFrom(uv),b=pairTo(uv);
    if(style==27) {
        vec2 v=uv*vec2(aspect,1)-center;
        float angle=dot(v,v)>0.0?atan(v.y,v.x):0.0,blades=clamp(floor(frequency+.5),1.0,24.0);
        float phase=fract((angle/(2.0*pairPi)+u.transitionB.w/360.0+.2*intensity*ease)*blades);
        vec2 source=center+pairRotate(v,.12*intensity*envelope);
        float feather=mix(.001,.18,u.transitionA.z*u.transitionA.z);
        return mix(a,pairTo(source/vec2(aspect,1)),pairReveal(phase,p,feather));
    }
    if(style==28) {
        float width=1.0-ease,edge=.5/pixels.x;
        if(width<.00001||q.x>width+edge)return b;
        float x=q.x/width,fold=fract(x*u.transitionD.x),facet=fold<.5?-1.0:1.0,ridge=1.0-abs(2.0*fold-1.0);
        vec2 source=vec2(x,(q.y-.5)*(1.0+.3*perspective*envelope*ridge)+.5);
        vec4 paper=pairShade(pairFrom(pairUnorient(source,direction)),1.0-intensity*envelope*(facet>0.0?.25:.06));
        float mask=pairCoverage(width-q.x,edge)/max(.00001,pairCoverage(1.0-q.x,edge));
        return mix(b,paper,mask);
    }
    if(style==29) {
        vec2 pos=uv*vec2(aspect,1),g=pos/cellSize,base=floor(g),offset=vec2(0);
        float edge=.5/(u.canvasSize.y*cellSize),best=0.0,rim=0.0,weight=0.0,coverageSum=0.0;
        for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x) {
            vec2 cell=base+vec2(x,y);
            float key=pairHash(cell,seed),delay=stagger*key,t=clamp((p-delay)/(1.0-delay),0.0,1.0);
            float radius=1.25*smoothstep(0.0,1.0,t);
            vec2 site=cell+vec2(.3)+.4*vec2(key,pairHash(cell,seed+1.0)),v=g-site;
            float d=radius-length(v),mask=pairCoverage(d,edge)*min(1.0,radius*radius/(edge*edge));
            float w=max(0.0,d)*mask;
            best=max(best,mask);weight+=w;coverageSum+=mask;
            offset+=v*(-.18*intensity*envelope*cellSize*w);
            rim+=mask*.18*envelope*exp(-abs(d)*35.0);
        }
        offset/=max(.000001,weight);rim/=max(1.0,coverageSum);
        vec4 wet=pairTo(uv+offset/vec2(aspect,1));wet.rgb=mix(wet.rgb,vec3(wet.a),rim);
        return mix(a,wet,best);
    }
    if(style==30) {
        vec2 flow=vec2(q.x*frequency-p*1.7,q.y*frequency+p*.8);
        float warp=pairFbm(flow,seed),n=pairFbm(flow+vec2((1.0+2.0*u.transitionE.z)*warp),seed+7.0);
        float mask=pairCoverage((1.0-abs(2.0*p-1.0))*1.6-.3-n,.12+.08*u.transitionE.z);
        mask=max(mask,1.0-smoothstep(.06,.10,abs(p-.5)));
        vec2 source=pairUnorient(q+vec2(.025*(n-.5),.04*(warp-.5))*intensity*envelope,direction);
        vec4 base=mix(pairFrom(source),pairTo(source),smoothstep(.44,.56,p));
        float light=.25+.5*n;
        return mix(base,vec4(vec3(light,light+.03,light+.06)*base.a,base.a),mask);
    }
    if(style==31) {
        vec4 result=vec4(0);float blend=smoothstep(.2,.8,p),blur=.25*intensity*envelope*envelope;
        for(int tap=0;tap<33;++tap) {
            float offset=blur*(float(tap)/32.0-.5);
            vec2 front=origin+(uv-origin)*(1.0-.5*intensity*ease+offset);
            vec2 back=origin+(uv-origin)*(1.0-.5*intensity*(1.0-ease)+offset);
            result+=mix(pairFrom(front),pairTo(back),blend)/33.0;
        }
        return result;
    }
    if(style==32) {
        float d=mix(-.04,1.04,ease)-q.x,trail=exp(-abs(d)*30.0),scan=.5+.5*cos(q.x*frequency*32.0*pairPi);
        vec2 source=q;source.y+=.008*intensity*envelope*trail*sin(q.x*frequency*12.0);
        vec4 next=pairShade(pairTo(pairUnorient(source,direction)),1.0-.2*intensity*envelope*trail*scan);
        vec4 result=mix(a,next,pairCoverage(d,.001+.012*u.transitionA.z));
        float light=clamp(u.transitionE.w*envelope*.85*exp(-d*d*15000.0),0.0,1.0);
        return vec4(mix(result.rgb,vec3(.45,.95,1)*result.a,light),result.a);
    }
    if(style==33) {
        float radius=cellSize*.6,stepSize=1.7320508*radius,edge=.5/u.canvasSize.y;
        vec2 pos=uv*vec2(aspect,1);float column=floor(pos.x/(1.5*radius)+.5);
        vec4 paint=vec4(0);float opacity=0.0,total=0.0;
        for(int x=-1;x<=1;++x)for(int y=-1;y<=1;++y) {
            float cx=column+float(x),parity=fract(cx*.5)*2.0;
            float cy=floor(pos.y/stepSize-.5*parity)+float(y);
            vec2 middle=vec2(cx*1.5*radius,(cy+.5*parity)*stepSize),v=pos-middle;
            float order=clamp(length(middle-center)/max(.001,farthest),0.0,1.0);
            float delay=stagger*(.6*order+.4*pairHash(vec2(cx,cy),seed));
            float t=smoothstep(0.0,1.0,clamp((p-delay)/(1.0-delay),0.0,1.0)),scale=abs(cos(pairPi*t));
            if(scale<.00001)continue;
            vec2 local=vec2(v.x/scale,v.y);
            float distance=.8660254*radius-max(.8660254*abs(local.x)+.5*abs(local.y),abs(local.y));
            float mask=pairCoverage(distance*scale,edge)*min(1.0,scale*radius/edge);
            vec2 source=(middle+local)/vec2(aspect,1);
            vec4 tile=pairShade(t<.5?pairFrom(source):pairTo(source),1.0-.3*intensity*(1.0-scale));
            paint=mix(paint,tile,mask);opacity=mix(opacity,1.0,mask);total+=mask;
        }
        vec4 background=pairShade(mix(a,b,ease),1.0-.6*envelope);
        return opacity>0.0?mix(background,paint/opacity,min(1.0,total)):background;
    }
    if(style==34) {
        float radius=u.transitionD.w*envelope,front=ease,edge=.5/pixels.x;
        if(radius<.00001)return q.x>=front?a:b;
        float v=clamp((q.x-front+radius)/radius,0.0,1.0),arc=acos(clamp(2.0*v-1.0,-1.0,1.0));
        vec2 source=vec2(front+radius*arc/pairPi,q.y);
        vec4 rolled=pairShade(pairFrom(pairUnorient(source,direction)),1.0-intensity*(.12+.28*(1.0-sin(arc))));
        float roll=pairCoverage(q.x-front+radius,edge)*pairCoverage(front-q.x,edge);
        vec4 result=mix(pairShade(b,1.0-.15*envelope*exp(-abs(q.x-front+radius)*40.0)),a,pairCoverage(q.x-front,edge));
        return mix(result,rolled,roll);
    }
    return b;
}
