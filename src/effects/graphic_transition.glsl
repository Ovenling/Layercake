// Original graphic and organic kernels; keep aligned with Kernel::graphic.
vec4 graphicSceneTransition(vec2 uv,int style,float aspect) {
    float p=u.transitionA.y,ease=smoothstep(0.0,1.0,p),envelope=sin(pairPi*p);
    int direction=int(u.transitionA.w);
    float frequency=u.transitionC.y,intensity=u.transitionC.z,seed=u.transitionC.x;
    float roughness=u.transitionE.z,glow=u.transitionE.w,stagger=u.transitionE.x;
    float feather=mix(.001,.18,u.transitionA.z*u.transitionA.z);
    vec2 q=pairOrient(uv,direction),center=u.transitionB.xy*vec2(aspect,1);
    float farthest=length(max(center,vec2(aspect,1)-center));
    float along=direction>=2?u.canvasSize.y:u.canvasSize.x,pixel=.5/along;
    vec4 a=pairFrom(uv),b=pairTo(uv);
    if(style==35) {
        float grain=pairFbm(q*frequency,seed),d=mix(-.16,1.16,p)+.2*roughness*(grain-.5)-q.x;
        float heat=exp(-abs(d)*30.0);
        vec2 source=vec2(q.x,q.y+.01*intensity*envelope*heat*sin(q.y*frequency*20.0+p*12.0));
        vec4 charred=pairShade(pairFrom(pairUnorient(source,direction)),1.0-.85*envelope*heat);
        vec4 base=mix(charred,b,pairCoverage(d,.002+.012*u.transitionA.z));
        float fire=clamp(glow*envelope*exp(-abs(d)*70.0)*(.5+.5*grain),0.0,1.0);
        return vec4(mix(base.rgb,vec3(1,.25+.4*grain,.03)*base.a,fire),base.a);
    }
    if(style==36) {
        float y=q.y*frequency+p*.8,cell=floor(y);
        float jag=mix(pairHash(vec2(cell,0),seed),pairHash(vec2(cell+1.0,0),seed),fract(y));
        float d=mix(-.12,1.12,p)+.08*intensity*envelope*(2.0*jag-1.0)-q.x;
        float fork=abs(d-.1*intensity*envelope*sin(pairPi*fract(q.y*3.0)));
        float light=clamp(glow*envelope*(exp(-d*d*70000.0)+.35*exp(-fork*fork*70000.0)+.3*exp(-abs(d)*80.0)),0.0,1.0);
        vec4 base=mix(a,b,pairCoverage(d,.001+.01*u.transitionA.z));
        return vec4(mix(base.rgb,vec3(.65,.85,1)*base.a,light),base.a);
    }
    if(style==37) {
        vec2 v=uv*vec2(aspect,1)-center;
        float radius=length(v)/max(.001,farthest),angle=dot(v,v)>0.0?atan(v.y,v.x):0.0;
        float phase=fract(angle/(2.0*pairPi)+.5-u.transitionB.w/360.0);
        if(phase<.00001||phase>.99999)phase=0.0;
        float mask=pairReveal(phase,p,feather),distance=min(abs(phase-p),1.0-abs(phase-p));
        float ring=fract(radius*frequency)-.5,trail=exp(-fract(p-phase)*12.0);
        vec2 source=center+v*(1.0+.015*intensity*envelope*sin(radius*frequency*2.0*pairPi-p*4.0));
        vec4 base=mix(a,pairTo(source/vec2(aspect,1)),mask);
        float light=clamp(glow*envelope*(.6*exp(-distance*120.0)+.25*exp(-ring*ring*600.0)*trail*mask),0.0,1.0);
        return vec4(mix(base.rgb,vec3(.18,1,.45)*base.a,light),base.a);
    }
    if(style==38) {
        float strip=q.y*u.transitionD.x,cell=floor(strip),delay=stagger*pairHash(vec2(cell,0),seed);
        float t=clamp((p-delay)/(1.0-delay),0.0,1.0),travel=(1.0+.3*intensity)*t;
        float ragged=.02*roughness*envelope*(pairNoise(vec2(q.y*frequency,2),seed)-.5);
        vec2 source=vec2(q.x-travel-ragged,q.y+.008*intensity*envelope*sin(cell+p*4.0));
        float mask=clamp(pairCoverage(source.x,pixel)/max(.00001,pairCoverage(q.x,pixel)),0.0,1.0);
        float crease=exp(-min(fract(strip),1.0-fract(strip))*80.0);
        vec4 paper=pairShade(pairFrom(pairUnorient(source,direction)),1.0-.15*intensity*envelope-.12*envelope*crease);
        return mix(b,paper,mask);
    }
    if(style==39) {
        float slope=.25+.75*intensity,reach=1.0+slope*max(u.transitionB.y,1.0-u.transitionB.y);
        float d=mix(-.04,reach+.04,p)-q.x-slope*abs(q.y-u.transitionB.y);
        vec4 base=mix(a,b,pairCoverage(d,.001+.03*u.transitionA.z));
        float stripe=fract(d*frequency)-.5;
        float light=clamp(.18*glow*envelope*exp(-stripe*stripe*300.0)*smoothstep(0.0,.1,d)*exp(-max(0.0,d)*4.0),0.0,1.0);
        return vec4(mix(base.rgb,vec3(base.a),light),base.a);
    }
    if(style==40) {
        vec2 pos=uv*vec2(aspect,1)*frequency;
        float x=pairFbm(pos+vec2(p*2.0,-p),seed),y=pairFbm(pos+vec2(-p,p*1.5),seed+9.0);
        float curl=pairFbm(pos+2.0*roughness*vec2(x,y),seed+4.0);
        vec2 offset=(vec2(x,y)-.5)*(.32*intensity*envelope*envelope)/vec2(aspect,1);
        return mix(pairFrom(uv+offset),pairTo(uv-offset),smoothstep(.2,.8,p+.25*(curl-.5)*envelope));
    }
    if(style==41) {
        float cellSize=u.transitionB.z,angle=u.transitionB.w*pairPi/180.0;
        float edge=.5/(u.canvasSize.y*cellSize)+.04*u.transitionA.z;
        vec2 pos=uv*vec2(aspect,1),g=(center+pairRotate(pos-center,-angle))/cellSize;
        vec2 cell=floor(g),local=g-cell-.5;
        vec2 site=center+pairRotate((cell+.5)*cellSize-center,angle);
        vec4 tone=pairTo(site/vec2(aspect,1));
        float luma=clamp(dot(tone.rgb,vec3(.2126,.7152,.0722))/max(.00001,tone.a),0.0,1.0);
        float delay=stagger*clamp(.5+.5*intensity*(luma-.5),0.0,1.0);
        float radius=1.1*clamp((p-delay)/(1.0-delay),0.0,1.0);
        float mask=edge>.25?clamp(pairPi*radius*radius,0.0,1.0):
            pairCoverage(radius-length(local),edge)*min(1.0,radius*radius/(edge*edge));
        vec4 ink=mix(pairShade(tone,1.0-.12*intensity*envelope),b,smoothstep(.35,.95,p));
        return mix(a,ink,mask);
    }
    vec2 v=uv*vec2(aspect,1)-center;
    float angle=(dot(v,v)>0.0?atan(v.y,v.x):0.0)-u.transitionB.w*pairPi/180.0-.4*intensity*ease;
    float lobes=clamp(floor(frequency+.5),3.0,12.0),amplitude=.15+.125*intensity;
    float threshold=length(v)*(1.0-amplitude)/(max(.001,farthest)*(1.0+amplitude*cos(lobes*angle)));
    vec4 base=mix(a,b,pairReveal(threshold,p,feather));
    float light=clamp(.12*glow*envelope*exp(-abs(threshold-p)*90.0),0.0,1.0);
    return vec4(mix(base.rgb,vec3(base.a),light),base.a);
}
