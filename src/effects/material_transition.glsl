// Original material and assembly kernels; keep aligned with Kernel::material.
float materialSegmentDistance(vec2 p,vec2 a,vec2 b) {
    vec2 edge=b-a;
    return length(p-a-edge*clamp(dot(p-a,edge)/max(.000001,dot(edge,edge)),0.0,1.0));
}
float materialPuzzleDistance(vec2 p,vec2 cell,vec2 grid,float seed,float radius) {
    float distance=min(min(p.x,1.0-p.x),min(p.y,1.0-p.y));
    if(radius<=0.0)return distance;
    if(cell.x>0.0) {
        float s=pairHash(cell,seed)>.5?1.0:-1.0,circle=radius-length(p-vec2(s*.45*radius,.5));
        distance=s<0.0?max(distance,circle):min(distance,-circle);
    }
    if(cell.x<grid.x-1.0) {
        float s=pairHash(cell+vec2(1,0),seed)>.5?1.0:-1.0,circle=radius-length(p-vec2(1.0+s*.45*radius,.5));
        distance=s>0.0?max(distance,circle):min(distance,-circle);
    }
    if(cell.y>0.0) {
        float s=pairHash(cell,seed+1.0)>.5?1.0:-1.0,circle=radius-length(p-vec2(.5,s*.45*radius));
        distance=s<0.0?max(distance,circle):min(distance,-circle);
    }
    if(cell.y<grid.y-1.0) {
        float s=pairHash(cell+vec2(0,1),seed+1.0)>.5?1.0:-1.0,circle=radius-length(p-vec2(.5,1.0+s*.45*radius));
        distance=s>0.0?max(distance,circle):min(distance,-circle);
    }
    return distance;
}
vec4 materialCard(vec2 q,float ease,float envelope,int direction,bool incoming,vec4 under) {
    float intensity=u.transitionC.z,perspective=u.transitionE.y;
    float side=incoming?1.0:-1.0,scale=incoming?.55+.45*ease:1.0-.45*ease;
    vec2 middle=vec2(.5+side*.55*envelope,.5+side*.035*envelope);
    vec2 local=pairRotate(q-middle,-side*.15*intensity*envelope);
    float yaw=side*.6*intensity*envelope,c=cos(yaw),s=sin(yaw),denominator=scale*c-perspective*s*local.x;
    if(denominator<=.00001)return under;
    float x=local.x/denominator;
    vec2 source=vec2(x+.5,local.y*(1.0+perspective*s*x)/scale+.5);
    float distance=min(min(source.x,source.y),min(1.0-source.x,1.0-source.y))*scale;
    float edge=.5/min(u.canvasSize.x,u.canvasSize.y),mask=pairCoverage(distance,edge);
    vec2 original=pairUnorient(source,direction);
    vec4 face=pairShade(incoming?pairTo(original):pairFrom(original),.75+.25*c);
    under=pairShade(under,1.0-.18*envelope*exp(-abs(distance)*40.0));
    return mix(under,face,mask);
}
vec4 materialFilm(vec2 point,float ease,float envelope,int direction,vec4 backdrop) {
    float border=u.transitionF.x*envelope,gap=.08*envelope,pitch=1.0+gap,frequency=u.transitionC.y;
    float along=point.x-ease*pitch;bool incoming=along<0.0;if(incoming)along+=pitch;
    vec2 source=vec2(along,(point.y-border)/max(.1,1.0-2.0*border));
    vec2 pixels=direction>=2?u.canvasSize.yx:u.canvasSize;
    float picture=pairCoverage(along,.5/pixels.x)*pairCoverage(1.0-along,.5/pixels.x)
        *pairCoverage(point.y-border,.5/pixels.y)*pairCoverage(1.0-border-point.y,.5/pixels.y);
    vec2 original=pairUnorient(source,direction);
    vec4 result=mix(pairShade(backdrop,.025),incoming?pairTo(original):pairFrom(original),picture);
    float perforation=min(.22*border-abs(min(point.y,1.0-point.y)-border*.5),(.26-abs(fract(along*frequency)-.5))/frequency);
    float holes=pairCoverage(perforation,.5/min(pixels.x,pixels.y))*smoothstep(0.0,.005,border);
    return mix(result,pairShade(backdrop,.65),holes);
}
void materialPut(vec2 cell,vec2 local,vec2 grid,float mask,float shade,inout vec4 paint,inout float opacity,inout float total) {
    if(mask<=0.0)return;
    vec4 piece=pairShade(pairTo((cell+local)/grid),shade);
    paint=mix(paint,piece,mask);opacity=mix(opacity,1.0,mask);total+=mask;
}
vec4 materialSceneTransition(vec2 uv,int style,float p,int direction,float aspect) {
    float ease=smoothstep(0.0,1.0,p),envelope=sin(pairPi*p);
    vec4 a=pairFrom(uv),b=pairTo(uv);
    vec2 q=pairOrient(uv,direction),pixels=direction>=2?u.canvasSize.yx:u.canvasSize;
    float edge=.5/min(pixels.x,pixels.y),seed=u.transitionC.x,frequency=u.transitionC.y,intensity=u.transitionC.z;
    float roughness=u.transitionE.z,glow=u.transitionE.w,stagger=u.transitionE.x;
    if(style==19) { // torn paper, with a traveling rip and exposed fibres
        float seam=.5+roughness*(.12*(pairNoise(vec2(q.x*frequency,1),seed)-.5)
            +.035*(pairNoise(vec2(q.x*frequency*8.0,3),seed)-.5));
        float opening=.75*smoothstep(0.0,1.0,2.2*ease-q.x),side=q.y<seam?-1.0:1.0;
        float d=abs(q.y-seam)-opening;
        vec2 source=vec2(q.x+.035*intensity*opening*sin(pairPi*q.x),q.y-side*opening);
        float torn=smoothstep(.01,.06,opening)*envelope;
        vec4 paper=pairShade(pairFrom(pairUnorient(source,direction)),1.0-.18*torn*exp(-abs(d)*40.0));
        float fibre=.004+.01*roughness*pairHash(vec2(floor(q.x*frequency*80.0),0),seed);
        float white=torn*(1.0-smoothstep(fibre,fibre+.004,abs(d)));
        paper.rgb=mix(paper.rgb,vec3(paper.a),white);
        float mask=pairCoverage(d,edge)/max(.00001,pairCoverage(abs(q.y-seam),edge));
        return mix(b,paper,mask);
    }
    if(style==20) { // fabric gathers at both sides, with shaded pleats
        float width=.5*(1.0-ease),inward=min(q.x,1.0-q.x);
        if(width<.00001)return b;
        vec2 source=vec2(q.x<.5?q.x/(2.0*width):1.0-(1.0-q.x)/(2.0*width),q.y);
        float phase=source.x*frequency*2.0*pairPi+pairHash(vec2(q.x<.5?0.0:1.0,7),seed)*2.0*pairPi;
        source.x+=.025*intensity*envelope*sin(phase);
        source.y+=.035*intensity*envelope*(.5+.5*cos(phase))*sin(pairPi*q.y);
        vec4 fabric=pairShade(pairFrom(pairUnorient(source,direction)),1.0-.4*envelope*(.5+.5*sin(phase)));
        float pixel=.5/pixels.x;
        float mask=pairCoverage(width-inward,pixel)/max(.00001,pairCoverage(.5-inward,pixel))*min(1.0,width/pixel);
        return mix(pairShade(b,1.0-.18*envelope*exp(-abs(inward-width)*30.0)),fabric,mask);
    }
    if(style==21) { // six-armed branching crystals, followed by a complete thaw
        float cellSize=u.transitionB.z;
        vec2 center=u.transitionB.xy*vec2(aspect,1),pos=uv*vec2(aspect,1),grid=pos/cellSize,base=floor(grid);
        float farthest=length(max(center,vec2(aspect,1)-center)),growth=2.0*min(p,1.0-p),pixel=.5/(u.canvasSize.y*cellSize);
        float mask=0.0,highlight=0.0;
        for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x) {
            vec2 c=base+vec2(x,y);float key=pairHash(c,seed);
            vec2 site=c+vec2(.3)+.4*vec2(key,pairHash(c,seed+1.0));
            float delay=.3*length(site*cellSize-center)/(farthest+cellSize)+.15*key;
            float grow=clamp((growth-delay)/(1.0-delay),0.0,1.0),arm=.8*grow;
            vec2 v=pairRotate(grid-site,key*2.0*pairPi);
            float sector=pairPi/3.0,polar=dot(v,v)>0.0?atan(v.y,v.x):0.0;
            float angle=floor(polar/sector+.5)*sector;
            v=pairRotate(v,-angle);v.y=abs(v.y);
            float distance=materialSegmentDistance(v,vec2(0),vec2(arm,0));
            for(int branch=1;branch<=4;++branch) {
                float start=.16*float(branch);if(arm<=start)continue;
                float size=(arm-start)*.7;
                distance=min(distance,materialSegmentDistance(v,vec2(start,0),vec2(start+size*.5,size*.8660254)));
            }
            float width=.006+.012*roughness+.55*smoothstep(.28,1.0,grow);
            mask=max(mask,pairCoverage(width-distance,pixel)*smoothstep(0.0,.05,grow));
            highlight=max(highlight,exp(-distance*8.0)*grow);
        }
        mask=max(mask,1.0-smoothstep(.04,.06,abs(p-.5)));
        vec4 baseColor=mix(a,b,smoothstep(.47,.53,p));
        float grain=roughness*pairNoise(pos*(frequency*3.0),seed);
        vec4 ice=vec4(vec3(.65+.16*highlight+.1*grain,.8+.1*highlight+.07*grain,.9+.07*highlight+.03*grain)*baseColor.a,baseColor.a);
        return mix(baseColor,ice,mask);
    }
    if(style==22) { // rising waterline, with refraction concentrated at the surface
        float phase=pairHash(vec2(2,7),seed)*2.0*pairPi;
        float wave=intensity*envelope*(.025*sin(2.0*pairPi*(q.y*frequency-p)+phase)
            +.012*sin(2.0*pairPi*(q.y*frequency*.43+p*.7)));
        float d=mix(-.1,1.1,ease)+wave-q.x;
        float bend=.025*intensity*envelope*sin(q.y*frequency*2.0*pairPi-p*4.0)*exp(-abs(d)*25.0);
        vec4 dry=pairFrom(pairUnorient(vec2(q.x-bend,q.y),direction));
        vec4 wet=pairTo(pairUnorient(vec2(q.x+bend*.4,q.y+.005*intensity*envelope*sin(q.x*16.0)),direction));
        float tint=.08*intensity*envelope;
        wet.rgb=mix(wet.rgb,vec3(.25,.65,.8)*wet.a,tint);
        vec4 result=mix(dry,wet,pairCoverage(d,.003+.015*u.transitionA.z));
        float shine=.15*intensity*envelope*exp(-d*d*8000.0);
        return vec4(mix(result.rgb,vec3(result.a),shine),result.a);
    }
    if(style==23) { // television collapse, phosphor line, then incoming expansion
        float height=smoothstep(0.0,1.0,abs(1.0-2.0*p)),pixel=.5/pixels.y,line=u.transitionB.y;
        vec2 source=vec2(q.x,(q.y-line)/max(.00001,height)+line);
        source.x+=.003*intensity*envelope*sin(q.y*frequency*10.0+p*2.0*pairPi);
        source.x=.5+(source.x-.5)*(1.0+.04*intensity*envelope*(q.y-.5)*(q.y-.5));
        float mask=pairCoverage(min(source.y,1.0-source.y)*height,pixel)*min(1.0,height/pixel);
        vec4 background=pairShade(mix(a,b,ease),0.0);
        float scan=1.0-.15*intensity*envelope*(.5+.5*cos(q.y*frequency*32.0*pairPi));
        vec2 original=pairUnorient(source,direction);
        vec4 result=mix(background,pairShade(p<.5?pairFrom(original):pairTo(original),scan),mask);
        float radius=.004+.012*envelope*glow,z=(q.y-line)/radius;
        float light=clamp(glow*envelope*.95*exp(-z*z),0.0,1.0);
        return vec4(mix(result.rgb,vec3(.85,1,.9)*result.a,light),result.a);
    }
    if(style==24) {
        float travel=4.0*ease*(1.0-ease);
        vec4 background=pairShade(mix(a,b,ease),1.0-.65*travel);
        return p<.5?materialCard(q,ease,travel,direction,false,materialCard(q,ease,travel,direction,true,background)):
            materialCard(q,ease,travel,direction,true,materialCard(q,ease,travel,direction,false,background));
    }
    if(style==25) {
        vec4 result=vec4(0);float blur=.035*intensity*envelope*envelope;
        for(int tap=-4;tap<=4;++tap)
            result+=materialFilm(vec2(q.x+blur*float(tap)*.25,q.y),ease,envelope,direction,mix(a,b,ease))/9.0;
        return result;
    }
    vec2 grid=u.transitionD.xy,g=uv*grid;
    float pixel=max(.00001,.35*envelope*max(grid.x/u.canvasSize.x,grid.y/u.canvasSize.y));
    vec4 paint=vec4(0);float opacity=0.0,total=0.0;
    { // four groups of complementary jigsaw pieces
        const vec2 directions[4]=vec2[4](vec2(1,0),vec2(-1,0),vec2(0,-1),vec2(0,1));
        for(int group=0;group<4;++group) {
            float delay=stagger*float(group)*.2,t=smoothstep(0.0,1.0,clamp((p-delay)/(1.0-delay),0.0,1.0));
            float travel=(group<2?grid.x:grid.y)+.5;
            vec2 offset=directions[group]*(travel*(1.0+.04*intensity*envelope)*(1.0-t)),base=g-offset;
            for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x) {
                vec2 c=floor(base)+vec2(x,y);
                if(any(lessThan(c,vec2(0)))||any(greaterThanEqual(c,grid)))continue;
                float key=pairHash(c,seed);
                int arrival=c.x==0.0?0:c.x==grid.x-1.0?1:c.y==0.0?3:c.y==grid.y-1.0?2:int(key*4.0);
                if(arrival!=group)continue;
                float turn=.22*(1.0-t)*intensity*(2.0*pairHash(c,seed+3.0)-1.0);
                vec2 local=pairRotate(g-c-.5-offset,-turn)+.5;
                float distance=materialPuzzleDistance(local,c,grid,seed,u.transitionF.y),mask=pairCoverage(distance,pixel);
                float rim=1.0-.35*envelope*(1.0-smoothstep(0.0,.025,abs(distance)));
                materialPut(c,local,grid,mask,rim,paint,opacity,total);
            }
        }
    }
    return opacity>0.0?mix(a,paint/opacity,min(1.0,total)):a;
}
