// Original optical geometry. Keep aligned with Kernel::optical.
float shardKey(float cell,float salt,float columns) {
    int index=(int(cell)+int(columns))%int(columns);
    return pairHash(vec2(float(index),salt),u.transitionC.x);
}
float shardEdge(float cell,float columns) {
    return cell+.25+.5*shardKey(cell,11.0,columns);
}
float luminousRim(float distance,float width) {
    float d=abs(distance);
    return .78*(1.0-smoothstep(.25*width,1.2*width,d))+.22*(1.0-smoothstep(width,4.0*width,d));
}
// Keep the projection and matte geometry aligned with Kernel::framed_optical.
vec4 framedOptical(vec2 uv,vec4 a,vec4 b,int style,float aspect) {
    float p=u.transitionA.y,pixel=.5/u.canvasSize.y,softness=u.transitionA.z;
    float edge=pixel+.014*softness*softness;
    float unit=min(1.0,aspect),angle=u.transitionB.w*pairPi/180.0;
    float intensity=u.transitionC.z,glow=u.transitionE.w,borderWidth=u.transitionF.x;
    vec2 canvas=vec2(aspect,1.0),center=u.transitionB.xy*canvas;
    vec2 delta=uv*canvas-center,extent=max(center,canvas-center);
    float timeToCut=min(p,1.0-p);
    if(style==52) { // Blink Cut
        vec2 local=pairRotate(delta,-angle);
        float c=abs(cos(angle)),s=abs(sin(angle));
        float wide=c*extent.x+s*extent.y,high=s*extent.x+c*extent.y;
        float lateral=clamp(abs(local.x)/max(pixel,.96*wide),0.0,1.0);
        float curve=high*(.24+.23*intensity);
        float open=1.0-smoothstep(0.0,.44,timeToCut);
        float profile=sqrt(max(0.0,1.0-lateral*lateral));
        float gap=(high+curve+2.0*edge)*open-2.0*edge-curve*(1.0-profile);
        vec4 scene=mix(a,b,smoothstep(.46,.54,p));
        return pairShade(scene,pairCoverage(gap-abs(local.y),edge));
    }
    float appear=smoothstep(.015,.22,p);
    // Triangle Tunnel
    vec2 local=pairRotate(delta,-angle);
    float side=max(local.y,.8660254*abs(local.x)-.5*local.y);
    float ease=smoothstep(0.0,1.0,p),radius=mix(.045*unit,length(extent)+2.0*edge,smoothstep(.12,.94,p));
    float distance=radius-side,phase=appear*(1.0-smoothstep(.72,.99,p));
    vec4 base=mix(pairShade(a,1.0-.58*phase),b,appear*pairCoverage(distance,edge));
    if(borderWidth<=0.0 || glow<=0.0)return base;
    float width=pixel+.08*borderWidth,light=glow*phase;
    float middle=distance+unit*(.065+.13*intensity*ease);
    float outer=distance+unit*(.18+.30*intensity*ease*ease);
    vec4 cyan=vec4(vec3(.18,.88,1.0)*base.a,base.a);
    vec4 violet=vec4(vec3(.77,.49,1.0)*base.a,base.a);
    vec4 pale=vec4(vec3(.51,.78,1.0)*base.a,base.a);
    vec4 lit=mix(mix(base,cyan,clamp(light*luminousRim(distance,width),0.0,1.0)),
        violet,clamp(.8*light*luminousRim(middle,width),0.0,1.0));
    return mix(lit,pale,clamp(.62*light*luminousRim(outer,width),0.0,1.0));
}
vec4 opticalTint(vec4 scene,vec3 color) {
    return vec4(color*scene.a,scene.a);
}
vec2 opticalCaptureUv(vec2 local,float angle,vec2 canvas,vec2 center) {
    return (center+pairRotate(local,angle))/canvas;
}
float opticalCaptureCoverage(vec2 uv,vec2 canvas,float pixel) {
    vec2 inside=min(uv,1.0-uv)*canvas;
    return pairCoverage(min(inside.x,inside.y),pixel);
}
// Keep the screen-height geometry and premultiplied lighting aligned with Kernel::motion_optical.
vec4 motionOptical(vec2 uv,vec4 a,vec4 b,int style,int direction,float aspect) {
    float p=u.transitionA.y,pixel=.5/u.canvasSize.y,unit=min(1.0,aspect);
    float intensity=u.transitionC.z,glow=u.transitionE.w,borderWidth=u.transitionF.x;
    float softness=u.transitionA.z,edge=pixel+.018*unit*softness*softness;
    float heading=direction==1?pairPi:direction==2?-.5*pairPi:direction==3?.5*pairPi:0.0;
    bool slash=style==54;
    float angle=(u.transitionB.w-(slash?31.0:0.0))*pairPi/180.0+heading;
    vec2 canvas=vec2(aspect,1.0),center=u.transitionB.xy*canvas;
    vec2 local=pairRotate(uv*canvas-center,-angle),extent=max(center,canvas-center);
    float c=abs(cos(angle)),s=abs(sin(angle));
    float wide=c*extent.x+s*extent.y,high=s*extent.x+c*extent.y;

    if(!slash) { // Ribbon Thread
        float halfWidth=(.155+.065*intensity)*unit;
        float wave=2.0*pairPi*(.72*local.y/unit-.62*(p-.5));
        float amplitude=(.085+.07*intensity)*unit,detail=.045*intensity*unit;
        float bend=amplitude*sin(wave)+detail*sin(1.8*wave+.9);
        float travel=wide+1.28*halfWidth+amplitude+detail+2.0*edge;
        float distance=local.x-mix(-travel,travel,p)-bend;
        float cover=pairCoverage(halfWidth-abs(distance),edge);
        vec4 base=mix(a,b,pairCoverage(-distance,edge+.5*halfWidth));
        float across=clamp(.5+.5*distance/halfWidth,0.0,1.0);
        float silk=.5+.5*cos(2.0*pairPi*(2.7*across+.14*sin(wave+3.0*across)));
        vec4 ribbon=opticalTint(base,mix(vec3(.32,.008,.23),vec3(.77,.045,.64),silk));
        if(borderWidth<=0.0 || glow<=0.0)return mix(base,ribbon,cover);
        float width=.014+.19*borderWidth+.25*pixel/halfWidth;
        float first=across-(.21+.047*sin(wave+.4));
        float middle=across-(.49+.065*sin(.83*wave+1.4));
        float last=across-(.78+.058*sin(1.12*wave-.9));
        float strands=max(max(luminousRim(first,width),luminousRim(middle,width)),luminousRim(last,width));
        vec4 lit=mix(ribbon,opticalTint(base,vec3(1.0,.40,.81)),clamp(1.09*glow*strands,0.0,1.0));
        float filament=distance-(1.13+.05*sin(wave))*halfWidth;
        return mix(mix(base,lit,cover),opticalTint(base,vec3(.98,.29,.70)),
            clamp(.78*glow*luminousRim(filament,pixel+.042*borderWidth),0.0,1.0));
    }

    // Slash Split
    float open=smoothstep(.5,.98,p);
    float separation=open*(high+3.0*edge);
    float seam=abs(local.y)-separation;
    vec4 base=a;
    if(open>0.0) {
        float tangent=open*(wide+.20*unit)*(.39+.20*intensity);
        float side=local.y<0.0?-1.0:1.0;
        vec2 source=opticalCaptureUv(local-vec2(tangent,separation)*side,angle,canvas,center);
        float plate=pairCoverage(seam+edge,edge)*opticalCaptureCoverage(source,canvas,pixel);
        base=mix(b,pairFrom(source),plate);
    }
    if(borderWidth<=0.0 || glow<=0.0)return base;
    float tip=mix(-wide-.10*unit,wide+.10*unit,smoothstep(.03,.5,p));
    float strike=smoothstep(.05,.43,p)*(1.0-smoothstep(.5,.74,p))*pairCoverage(tip-local.x,edge);
    float width=pixel+.13*borderWidth;
    float rim=luminousRim(seam,2.0*width);
    float core=1.0-smoothstep(.28*width,1.15*width,abs(seam));
    vec4 lit=mix(base,opticalTint(base,vec3(.97,.18,.61)),clamp(.56*glow*strike*rim,0.0,1.0));
    return mix(lit,opticalTint(base,vec3(1.0,.90,.98)),clamp(.95*glow*strike*core,0.0,1.0));
}
// Keep these material kernels aligned with their software counterparts.
vec4 paperBloom(vec2 uv,vec4 a,vec4 b,float aspect) {
    float unit=min(1.0,aspect),pixel=.5/u.canvasSize.y;
    float edge=pixel+.013*unit*u.transitionA.z*u.transitionA.z;
    float fringe=u.transitionF.x*.23*unit;
    float amplitude=unit*u.transitionE.z*(.23+.10*u.transitionC.z);
    vec2 canvas=vec2(aspect,1.0),pos=uv*canvas,center=u.transitionB.xy*canvas;
    float farthest=length(max(center,canvas-center));
    vec2 grainPos=pos*(u.transitionC.y*1.8);
    float seed=u.transitionC.x,tear=amplitude*(pairFbm(grainPos,seed)-.5);
    float pad=.5*amplitude+4.5*fringe+2.0*edge;
    float front=mix(-pad,farthest+pad,smoothstep(.035,.965,u.transitionA.y));
    float distance=front-length(pos-center)+tear;
    float opening=pairCoverage(distance,edge);
    vec4 base=mix(a,b,opening);
    float alpha=u.materialColor.a;
    if(fringe<=0.0 || alpha<=0.0)return base;
    float fibers=pairNoise(grainPos*6.0,seed+27.0);
    float width=fringe*(.55+1.05*fibers);
    float paper=pairCoverage(distance+width,edge)-opening;
    float shadow=pairCoverage(distance+2.8*width,edge)-pairCoverage(distance+width,edge);
    vec4 fiber=opticalTint(base,u.materialColor.rgb);
    return mix(pairShade(base,1.0-.30*shadow*alpha),pairShade(fiber,.73+.27*fibers),paper*alpha);
}
vec4 flutedWipe(vec2 uv,vec4 a,vec4 b,int direction) {
    vec2 q=pairOrient(uv,direction);
    float pixel=.5/(direction>=2?u.canvasSize.y:u.canvasSize.x);
    float intensity=u.transitionC.z,halfWidth=.19+.055*intensity;
    float position=mix(-halfWidth-.16,1.0+halfWidth+.16,u.transitionA.y);
    float skew=.26*sin(u.transitionB.w*pairPi/180.0)*(q.y-.5);
    float distance=q.x-position-skew;
    float glass=1.0-smoothstep(.20*halfWidth,halfWidth,abs(distance));
    float edge=pixel+.14*halfWidth*u.transitionA.z;
    float incoming=pairCoverage(-distance,edge);
    if(glass<=0.0)return mix(a,b,incoming);
    float wave=2.0*pairPi*fract(distance*u.transitionD.x+.13*sin(2.0*pairPi*q.y));
    vec2 bend=vec2(.042*sin(wave),.044*cos(wave)*sin(pairPi*q.y));
    vec2 source=pairUnorient(q+bend*(glass*intensity),direction);
    vec4 image=mix(pairFrom(source),pairTo(source),incoming);
    float shade=1.0-.32*glass*(.5-.5*cos(wave));
    float gleam=.5+.5*cos(wave-1.3);
    float light=clamp(.60*glass*u.transitionE.w*pow(gleam,12.0),0.0,1.0);
    return mix(pairShade(image,shade),opticalTint(image,vec3(.72,.87,1.0)),light);
}
vec4 panelCascade(vec2 uv,vec4 outgoing,vec4 incoming,int direction) {
    vec2 q=pairOrient(uv,direction);
    float columns=u.transitionD.x,coordinate=q.y*columns;
    float pair=floor(coordinate*.5);
    int panel=min(int(columns)-1,int(2.0*pair)+(coordinate-2.0*pair>=.68?1:0));
    float stagger=columns>1.0?u.transitionE.x:0.0;
    float delay=stagger*float(panel)/max(1.0,columns-1.0);
    float travel=smoothstep(delay,delay+1.0-stagger,u.transitionA.y);
    if(travel<=0.0)return outgoing;
    if(travel>=1.0)return incoming;
    if(panel%2!=0)q.x=1.0-q.x;
    float pixel=.5/(direction>=2?u.canvasSize.y:u.canvasSize.x);
    float softness=u.transitionA.z,edge=pixel+.018*softness*softness;
    float front=mix(-edge,1.0+edge,travel),distance=front-q.x;
    float mask=pairCoverage(distance,edge);
    if(mask<=0.0)return outgoing;
    vec2 source=vec2(q.x+max(0.0,1.0-front),q.y);
    if(panel%2!=0)source.x=1.0-source.x;
    incoming=pairTo(pairUnorient(source,direction));
    float rim=.16*u.transitionE.w*luminousRim(distance,edge)*sin(pairPi*travel);
    return mix(outgoing,mix(incoming,opticalTint(incoming,vec3(.84,.93,1.0)),rim),mask);
}
vec4 crossPushBand(vec2 q,int direction,float directionSign,float edge) {
    float p=u.transitionA.y,along=directionSign>0.0?q.x:1.0-q.x;
    vec2 outgoing=pairUnorient(vec2(q.x-directionSign*p,q.y),direction);
    vec2 incoming=pairUnorient(vec2(q.x+directionSign*(1.0-p),q.y),direction);
    return mix(pairFrom(outgoing),pairTo(incoming),pairCoverage(p-along,edge));
}
vec4 crossPush(vec2 uv,int direction) {
    vec2 q=pairOrient(uv,direction),size=direction>=2?u.canvasSize.yx:u.canvasSize;
    float softness=u.transitionA.z,edge=.5/size.x+.018*softness*softness;
    float lower=pairCoverage(q.y-u.transitionB.y,.5/size.y);
    if(lower<=0.0)return crossPushBand(q,direction,1.0,edge);
    if(lower>=1.0)return crossPushBand(q,direction,-1.0,edge);
    return mix(crossPushBand(q,direction,1.0,edge),crossPushBand(q,direction,-1.0,edge),lower);
}
vec4 stepWipe(vec2 uv,vec4 outgoing,vec4 incoming,int direction) {
    vec2 q=pairOrient(uv,direction),size=direction>=2?u.canvasSize.yx:u.canvasSize;
    float softness=u.transitionA.z,pixel=.5/size.x,edge=pixel+.018*softness*softness;
    float rows=u.transitionD.y,rise=rows>1.0?.30*u.transitionC.z:0.0;
    float lastRow=rows-1.0,risePerRow=rise/max(1.0,lastRow);
    float front=mix(-edge,1.0+rise+edge,u.transitionA.y)-q.x;
    float boundary=floor(q.y*rows+.5);
    float before=front-risePerRow*clamp(boundary-1.0,0.0,lastRow);
    float after=front-risePerRow*clamp(boundary,0.0,lastRow);
    float seam=q.y-boundary/rows,rowEdge=min(.5/size.y,.5/rows);
    float lower=pairCoverage(seam,rowEdge),first=pairCoverage(before,edge),second=pairCoverage(after,edge);
    vec4 base=mix(outgoing,incoming,mix(first,second,lower));
    float glow=u.transitionE.w;
    if(glow<=0.0)return base;
    float width=pixel+.004;
    float tread=mix(luminousRim(before,width),luminousRim(after,width),lower);
    float riser=(first-second)*(1.0-smoothstep(0.0,min(3.0*rowEdge,.5/rows),abs(seam)));
    float light=.16*glow*sin(pairPi*u.transitionA.y)*max(tread,riser);
    return mix(base,opticalTint(base,vec3(.93,.97,1.0)),light);
}
vec4 tailLightWipe(vec2 uv,vec4 outgoing,vec4 incoming,float aspect) {
    float p=u.transitionA.y,unit=min(aspect,1.0),intensity=u.transitionC.z;
    vec2 canvas=vec2(aspect,1.0),center=u.transitionB.xy*canvas;
    vec2 delta=pairRotate(uv*canvas-center,-u.transitionB.w*pairPi/180.0);
    float spread=(.105+.07*intensity)*unit;
    vec2 lens=vec2((.62+.10*intensity)*(abs(delta.x)-spread),1.64*delta.y);
    float metric=length(lens),farthest=length(max(center,canvas-center));
    float pixel=.5/u.canvasSize.y,edge=pixel+.029*unit*u.transitionA.z;
    float front=mix(-edge,1.64*(farthest+spread)+edge,p);
    float distance=front-metric;
    vec4 base=mix(outgoing,incoming,pairCoverage(distance,edge));
    float wave=sin(pairPi*p),width=pixel+unit*.022;
    float rim=luminousRim(distance,width);
    float filament=(1.0-smoothstep(0.0,width*2.4,abs(delta.y)))
        *(1.0-smoothstep(.12*unit,.86*unit,abs(delta.x)));
    float hot=1.0-smoothstep(0.0,width*1.8,metric);
    float strength=u.transitionE.w*u.materialColor.a*wave;
    vec4 lit=mix(base,opticalTint(base,u.materialColor.rgb),clamp(strength*(.72*rim+.48*filament),0.0,1.0));
    return mix(lit,opticalTint(base,vec3(1.0,.90,.96)),clamp(strength*(.24*rim+.83*hot),0.0,1.0));
}
vec4 tunnelRush(vec2 uv) {
    float p=u.transitionA.y,pulse=sin(pairPi*p);
    vec2 delta=uv-u.transitionB.xy;
    float depth=abs(delta.y);
    float speed=u.transitionC.z*pulse*pulse*smoothstep(.025,.48,max(abs(delta.x),depth));
    vec2 stretch=vec2(.42*delta.x,.16*delta.y);
    vec4 outgoing=mix(pairFrom(uv-stretch*speed),pairFrom(uv-stretch*(.55*speed)),.32);
    vec4 incoming=mix(pairTo(uv+stretch*(1.08*speed)),pairTo(uv+stretch*(.45*speed)),.28);
    float feather=.065+.115*u.transitionA.z;
    vec4 base=mix(outgoing,incoming,smoothstep(.5-feather,.5+feather,p));
    float road=abs(delta.x)/(depth+.075);
    float rail=abs(2.0*fract(.92*road)-1.0);
    float passing=.5+.5*cos(2.0*pairPi*(.21*u.transitionC.y*depth-2.5*p+.18*road));
    float lines=smoothstep(.72,.98,rail)*smoothstep(.065,.46,abs(delta.x));
    float light=clamp(u.transitionE.w*u.materialColor.a*pulse*pulse*lines*(.10+.54*passing),0.0,1.0);
    return mix(base,opticalTint(base,u.materialColor.rgb),light);
}
vec4 magentaFlame(vec2 uv,vec4 outgoing,vec4 incoming,int direction) {
    float p=u.transitionA.y;
    vec2 q=pairOrient(uv,direction);
    float phase=mod(u.transitionC.x,1001.0)*.013,frequency=.72*sqrt(u.transitionC.y)+1.9;
    float curl=sin(frequency*q.y+phase+.55*p);
    float thread=frequency*(q.x-.32*q.y)+phase+(.40+.38*u.transitionE.z)*curl
        +.35*u.transitionC.z*sin(2.0*pairPi*q.y-.45*p);
    float lobe=.5+.5*cos(thread);
    float threshold=.32*q.x+.68*lobe;
    float edge=.005+.04*u.transitionA.z;
    float distance=mix(-edge,1.0+edge,p)-threshold;
    vec4 base=mix(outgoing,incoming,pairCoverage(distance,edge));
    float width=.012+.23*u.transitionF.x;
    float halo=1.0-smoothstep(width,width*4.8,abs(distance));
    float light=u.transitionE.w*u.materialColor.a*sin(pairPi*p);
    vec4 lit=mix(base,opticalTint(base,u.materialColor.rgb),clamp(.8*light*halo,0.0,1.0));
    return mix(lit,opticalTint(base,vec3(1.0,.68,.84)),clamp(.58*light*luminousRim(distance,width),0.0,1.0));
}
vec4 opticalSceneTransition(vec2 uv,int style,int direction,float aspect) {
    if(style==58)return crossPush(uv,direction);
    if(style==61)return tunnelRush(uv);
    float p=u.transitionA.y,ease=smoothstep(0.0,1.0,p),envelope=sin(pairPi*p);
    float intensity=u.transitionC.z,glow=u.transitionE.w;
    vec4 a=pairFrom(uv),b=pairTo(uv);
    if(style==55)return paperBloom(uv,a,b,aspect);
    if(style==56)return flutedWipe(uv,a,b,direction);
    if(style==57)return panelCascade(uv,a,b,direction);
    if(style==59)return stepWipe(uv,a,b,direction);
    if(style==60)return tailLightWipe(uv,a,b,aspect);
    if(style==62)return magentaFlame(uv,a,b,direction);
    if(style>=53)return motionOptical(uv,a,b,style,direction,aspect);
    if(style>=51)return framedOptical(uv,a,b,style,aspect);
    if(style==50) {
        vec2 center=u.transitionB.xy*vec2(aspect,1.0),delta=uv*vec2(aspect,1.0)-center;
        float radius=length(delta),angle=u.transitionB.w*pairPi/180.0;
        float theta=radius>0.0?atan(delta.y,delta.x):0.0;
        float columns=u.transitionD.x,angleStep=2.0*pairPi/columns;
        float coordinate=fract((theta-angle)/(2.0*pairPi))*columns;
        float cell=floor(coordinate);
        if(coordinate<shardEdge(cell,columns))cell-=1.0;
        float lo=shardEdge(cell,columns),hi=shardEdge(cell+1.0,columns);
        float heading=angle+.5*(lo+hi)*angleStep;
        vec2 axis=vec2(cos(heading),sin(heading)),normal=vec2(-axis.y,axis.x);
        float key=shardKey(cell,19.0,columns),tilt=shardKey(cell,23.0,columns),stagger=u.transitionE.x;
        float local=clamp((ease-stagger*key)/(1.0-stagger),0.0,1.0);
        float wave=max(0.0,sin(pairPi*local)),bend=intensity*wave;
        vec2 reflected=axis*(2.0*dot(delta,axis))-delta;
        vec2 warped=pairRotate(mix(delta,reflected,clamp(.92*bend,0.0,1.0)),(tilt-.5)*.66*bend)
          +axis*(.12*bend*(.55+key))+normal*(.08*bend*(2.0*tilt-1.0));
        vec2 source=(center+warped)/vec2(aspect,1.0);
        vec4 image=mix(pairFrom(source),pairTo(source),smoothstep(.34,.66,local));
        float edge=radius*sin(angleStep*min(coordinate-lo,hi-coordinate));
        float width=.5/u.canvasSize.y+.065*u.transitionF.x;
        float rim=u.transitionF.x>0.0?1.0-smoothstep(.2*width,2.4*width,edge):0.0;
        float shade=clamp(1.0-bend*(.18+.22*key+.18*rim),0.0,1.0);
        float glint=clamp(glow*bend*(.05+.58*rim)*(.55+.45*tilt),0.0,1.0);
        return mix(pairShade(image,shade),vec4(vec3(image.a),image.a),glint);
    }
    if(style==49) {
        vec2 q=pairOrient(uv,direction);
        float halfWidth=.30+.13*intensity;
        float angle=u.transitionB.w*pairPi/180.0;
        float position=mix(-halfWidth-.46,1.0+halfWidth+.46,ease);
        float bend=intensity*(.105*sin(2.0*pairPi*(.58*q.y-.6*p)+angle)
          +.045*sin(2.0*pairPi*(1.4*q.y+.25*p))+.05*sin(angle)*(2.0*q.y-1.0));
        float distance=q.x-position-bend;
        float edge=.5/(direction>=2?u.canvasSize.y:u.canvasSize.x)+.016*u.transitionA.z;
        float cover=pairCoverage(halfWidth-abs(distance),edge);
        vec4 base=mix(a,b,smoothstep(-halfWidth*.65,halfWidth*.65,-distance));
        float across=clamp(.5+.5*distance/halfWidth,0.0,1.0);
        float fold=2.0*pairPi*(across*(1.0+.65*sqrt(u.transitionC.y))
          +.48*sin(q.y*5.6-p*7.0+.55*across)+.22*sin(q.y*10.5+p*5.0-across*4.0))+angle;
        float crease=.5+.5*cos(fold);
        float light=.18+.63*crease*(.65+.35*crease);
        float glint=clamp(.56*glow*pow(crease,8.0)*(.65+.35*cos(q.y*7.0-p*8.0)),0.0,1.0);
        vec4 satin=vec4(u.materialColor.rgb*base.a,base.a);
        vec4 cloth=mix(pairShade(satin,light),vec4(vec3(base.a),base.a),glint);
        return mix(base,cloth,cover*u.materialColor.a);
    }
    if(style==48) {
        vec2 q=pairOrient(uv,direction);
        float columns=u.transitionD.x,stagger=u.transitionE.x;
        float band=min(columns-1.0,floor(q.x*columns)),f=q.x*columns-band;
        float local=clamp((ease-stagger*band/max(1.0,columns-1.0))/(1.0-stagger),0.0,1.0);
        float wave=max(0.0,sin(pairPi*local)),sign=mod(band,2.0)<1.0?1.0:-1.0;
        float mirror=(band+1.0-f)/columns;
        vec2 warped=pairUnorient(vec2(mix(q.x,mirror,clamp(.8*intensity*wave,0.0,1.0))+.12*sign*intensity*wave,
          q.y+.08*intensity*wave*(2.0*f-1.0)),direction);
        vec4 image=mix(pairFrom(warped),pairTo(warped),smoothstep(.2,.8,local));
        float shade=clamp(1.0-.4*intensity*wave*abs(2.0*f-1.0),0.0,1.0);
        float light=clamp(.4*glow*intensity*wave*exp(-abs(f-.16)*22.0),0.0,1.0);
        return mix(pairShade(image,shade),vec4(vec3(image.a),image.a),light);
    }
    if(style==46) {
        vec2 origin=u.transitionB.xy,center=origin*vec2(aspect,1),delta=(uv-origin)*vec2(aspect,1);
        float farthest=length(max(center,vec2(aspect,1)-center));
        float distance=length(delta),radius=mix(.001,farthest+.03,ease);
        float inside=pairCoverage(radius-distance,.5/u.canvasSize.y+.012*u.transitionA.z);
        float ratio=clamp(distance/max(.001,radius),0.0,1.0),dome=sqrt(max(0.0,1.0-ratio*ratio));
        float magnification=1.0+.85*intensity*envelope*dome;
        vec4 lens=pairTo(origin+(uv-origin)/magnification);
        float edge=u.transitionF.x>0.0?exp(-abs(radius-distance)/max(.001,u.transitionF.x*.5)):0.0;
        float light=clamp(.4*glow*envelope*edge*(.65+.35*dome),0.0,1.0);
        lens=mix(lens,vec4(vec3(lens.a),lens.a),light);
        return mix(pairShade(a,1.0-.2*envelope*edge),lens,inside);
    }
    vec2 q=pairOrient(uv,direction);
    float halfWidth=.18+.1*intensity,position=mix(-halfWidth-.2,1.0+halfWidth+.2,ease);
    float phase=u.transitionB.w*pairPi/180.0;
    float curve=intensity*envelope*((.025+.1*u.transitionE.z)*sin(q.y*pairPi*(1.0+u.transitionC.y*.25)+phase)
      +.2*sin(phase)*(q.y-.5));
    float distance=q.x-position-curve,pixel=.5/(direction>=2?u.canvasSize.y:u.canvasSize.x);
    float cover=pairCoverage(halfWidth-abs(distance),pixel);
    vec4 base=mix(a,b,pairCoverage(-distance,pixel));
    float across=clamp((distance/halfWidth+1.0)*.5,0.0,1.0),t=2.0*across-1.0;
    float normal=sqrt(max(0.0,1.0-t*t));
    vec2 reflected=pairUnorient(vec2(fract(.5+across*1.7+.12*sin(q.y*pairPi*2.0)),q.y),direction);
    vec4 reflection=mix(pairFrom(reflected),pairTo(reflected),ease);
    reflection*=base.a/max(.000001,reflection.a);reflection.a=base.a;
    vec4 silver=vec4(vec3(.38,.4,.44)*base.a,base.a);
    vec4 metal=pairShade(mix(silver,reflection,.55),.3+.7*normal);
    float shineA=(across-.28)/.055,shineB=(across-.8)/.12;
    float glint=clamp(glow*(.8*exp(-shineA*shineA)+.3*exp(-shineB*shineB)),0.0,1.0);
    metal=mix(metal,vec4(vec3(base.a),base.a),glint);
    return mix(base,metal,cover);
}
