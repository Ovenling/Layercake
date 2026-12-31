// Original Layercake geometry kernels. Keep formulas and style order aligned
// with Kernel::spatial in engine/src/effects/paired/spatial.rs. Time is absolute.
vec2 pairRotate(vec2 p,float angle) {
    float c=cos(angle),s=sin(angle);
    return vec2(c*p.x-s*p.y,s*p.x+c*p.y);
}
vec2 pairOrient(vec2 p,int direction) {
    return direction==1?vec2(1.0-p.x,p.y):direction==2?vec2(1.0-p.y,p.x):direction==3?p.yx:p;
}
vec2 pairUnorient(vec2 p,int direction) {
    return direction==1?vec2(1.0-p.x,p.y):direction==2?vec2(p.y,1.0-p.x):direction==3?p.yx:p;
}
float pairCoverage(float distance,float edge){return smoothstep(-edge,edge,distance);}
vec4 spatialSceneTransition(vec2 uv,int style,float p,int direction,float aspect) {
    float ease=smoothstep(0.0,1.0,p),envelope=sin(pairPi*p);
    float seed=u.transitionC.x,frequency=u.transitionC.y,intensity=u.transitionC.z;
    float stagger=u.transitionE.x,perspective=u.transitionE.y;
    vec2 grid=u.transitionD.xy,g=uv*grid;
    float pixel=max(grid.x/u.canvasSize.x,grid.y/u.canvasSize.y);
    vec4 a=pairFrom(uv),b=pairTo(uv);
    if(style==12) { // triangles flying away from their original positions
        vec2 origin=u.transitionB.xy*grid;
        float expansion=1.0+2.8*intensity*ease*ease;
        vec2 base=origin+(g-origin)/expansion;
        vec4 result=b;float depth=-1.0;
        for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x)for(int triangle=0;triangle<2;++triangle) {
            vec2 c=floor(base)+vec2(x,y);
            if(any(lessThan(c,vec2(0)))||any(greaterThanEqual(c,grid)))continue;
            float key=pairHash(vec2(c.x*2.0+float(triangle),c.y),seed),delay=stagger*key;
            float t=smoothstep(0.0,1.0,clamp((p-delay)/(1.0-delay),0.0,1.0)),scale=1.0-t;
            if(scale<.0001)continue;
            vec2 pivotOffset=vec2(triangle==1?2.0/3.0:1.0/3.0),pivot=origin+(c+pivotOffset-origin)*expansion;
            vec2 jitter=.15*intensity*envelope*(2.0*vec2(key,pairHash(c,seed+3.0))-1.0);
            float angle=(2.0*key-1.0)*pairPi*t*intensity;
            vec2 q=pivotOffset+pairRotate(g-pivot-jitter,-angle)/scale;
            float distance=triangle==1?min(min(1.0-q.x,1.0-q.y),(q.x+q.y-1.0)*.707107):
                min(min(q.x,q.y),(1.0-q.x-q.y)*.707107);
            float edge=max(.00001,pixel*.4*envelope);
            float mask=pairCoverage(distance*scale,edge)*min(1.0,scale*scale/(edge*edge));
            if(mask>0.0&&key>depth) {
                vec4 fragment=pairFrom((c+q)/grid);
                result=mix(b,pairShade(fragment,.55+.45*abs(cos(angle))),mask);depth=key;
            }
        }
        return result;
    }
    vec2 q=pairOrient(uv,direction);
    float canonicalAspect=direction>=2?1.0/aspect:aspect;
    if(style==13) { // individually eroding, moving grains
        float density=frequency*8.0;
        vec2 point=q*vec2(canonicalAspect,1)*density;
        vec2 drift=vec2(.9,-.12)*ease*ease*density*intensity,base=point-drift;
        float pixels=direction>=2?u.canvasSize.x:u.canvasSize.y;
        vec4 result=b;float depth=-1.0;
        for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x) {
            vec2 c=floor(base)+vec2(x,y);
            if(any(lessThan(c,vec2(0)))||any(greaterThanEqual(c,vec2(canonicalAspect,1)*density)))continue;
            float key=pairHash(c,seed),delay=stagger*key;
            float t=smoothstep(0.0,1.0,clamp((p-delay)/(1.0-delay),0.0,1.0)),scale=1.0-t;
            if(scale<.0001)continue;
            vec2 jitter=.6*intensity*ease*(1.0-ease)*(2.0*vec2(key,pairHash(c,seed+1.0))-1.0);
            vec2 local=(point-c-.5-drift-jitter)/scale;
            float shape=mix(max(abs(local.x),abs(local.y)),length(local),t);
            float edge=max(.00001,density/pixels*.35*envelope);
            float mask=pairCoverage((.5-shape)*scale,edge)*min(1.0,scale*scale/(edge*edge));
            if(mask>0.0&&key>depth) {
                vec2 source=(c+.5+local)/(vec2(canonicalAspect,1)*density);
                result=mix(b,pairFrom(pairUnorient(source,direction)),mask);depth=key;
            }
        }
        return result;
    }
    if(style==14) { // staggered curling ribbons
        float strip=floor(q.y*grid.x),across=fract(q.y*grid.x);
        float delay=stagger*(.6*strip/max(1.0,grid.x-1.0)+.4*pairHash(vec2(strip,0),seed));
        float t=smoothstep(0.0,1.0,clamp((p-delay)/(1.0-delay),0.0,1.0)),r=u.transitionD.w;
        float front=mix(-r,1.0+r,t)+.07*intensity*sin(pairPi*across)*sin(pairPi*t),d=q.x-front;
        if(d>=r)return a;
        vec4 background=pairShade(b,1.0-.18*exp(-abs(d)/r*3.0)*sin(pairPi*t));
        if(d<=0.0)return background;
        float bend=acos(clamp(d/r,0.0,1.0));
        vec4 ribbon=pairFrom(pairUnorient(vec2(front+r+bend*r,q.y),direction));
        float underside=.45*sin(bend);
        ribbon.rgb=mix(ribbon.rgb,vec3(ribbon.a),underside);
        ribbon=pairShade(ribbon,.55+.45*d/r);
        float edge=1.0/(direction>=2?u.canvasSize.y:u.canvasSize.x);
        return mix(background,ribbon,smoothstep(0.0,edge,d));
    }
    if(style==15) { // interlacing image strips, alternating over and under
        vec2 c=floor(q*grid),fibre=fract(q*grid);
        bool horizontalReverse=int(c.y)%2!=0,verticalReverse=int(c.x)%2!=0;
        float dh=stagger*pairHash(vec2(c.y,0),seed),dv=stagger*pairHash(vec2(c.x,1),seed);
        float ph=smoothstep(0.0,1.0,clamp((p-dh)/(1.0-dh),0.0,1.0));
        float pv=smoothstep(0.0,1.0,clamp((p-dv)/(1.0-dv),0.0,1.0));
        float h=horizontalReverse?1.0-q.x:q.x,v=verticalReverse?1.0-q.y:q.y;
        float edge=1.0/min(u.canvasSize.x,u.canvasSize.y),halfWidth=.5-.12*envelope;
        float mh=pairCoverage(ph-h,edge)*pairCoverage(halfWidth-abs(fibre.y-.5),edge*grid.y)
            /max(.00001,pairCoverage(.5-abs(fibre.y-.5),edge*grid.y));
        float mv=pairCoverage(pv-v,edge)*pairCoverage(halfWidth-abs(fibre.x-.5),edge*grid.x)
            /max(.00001,pairCoverage(.5-abs(fibre.x-.5),edge*grid.x));
        vec4 hc=pairTo(pairUnorient(vec2(q.x+(horizontalReverse?-1.0:1.0)*(1.0-ph),q.y),direction));
        vec4 vc=pairTo(pairUnorient(vec2(q.x,q.y+(verticalReverse?-1.0:1.0)*(1.0-pv)),direction));
        float shadow=1.0-.22*envelope;
        return int(c.x+c.y)%2!=0?mix(mix(a,pairShade(hc,shadow),mh),vc,mv):mix(mix(a,pairShade(vc,shadow),mv),hc,mh);
    }
    if(style==16) { // toothed seam and outward-bending panels
        float opening=.65*smoothstep(0.0,1.1,2.2*ease-q.x);
        float side=q.y<.5?-1.0:1.0,teeth=sin(q.x*frequency*8.0*pairPi+side*pairPi*.5);
        float edge=opening+.012*envelope*teeth,d=abs(q.y-.5)-edge;
        float pixel=1.0/min(u.canvasSize.x,u.canvasSize.y);
        vec2 source=vec2(q.x+.06*intensity*envelope*sin(pairPi*q.x),q.y-side*opening);
        vec4 panel=pairShade(pairFrom(pairUnorient(source,direction)),1.0-.2*envelope*exp(-abs(d)*35.0));
        float tooth=.55*envelope*(1.0-smoothstep(.002,.012,abs(d)));
        panel.rgb=mix(panel.rgb,vec3(panel.a),tooth);
        return mix(b,panel,pairCoverage(d,pixel));
    }
    if(style==17) { // broad sequential brush strokes with individual bristles
        float mask=0.0,row=floor(q.y*grid.y);
        float feather=mix(.001,.18,u.transitionA.z*u.transitionA.z);
        for(int i=-1;i<=1;++i) {
            float stroke=row+float(i);if(stroke<0.0||stroke>=grid.y)continue;
            float along=int(stroke)%2!=0?1.0-q.x:q.x;
            float wobble=.06*intensity*sin(along*7.0+pairHash(vec2(stroke,0),seed)*2.0*pairPi);
            float across=abs(q.y*grid.y-(stroke+.5+wobble));
            float bristle=pairHash(vec2(floor(q.y*grid.y*frequency*8.0),stroke),seed);
            float threshold=.75*along+.15*(across/.7)*(across/.7)+.1*bristle;
            float delay=stagger*stroke/max(1.0,grid.y-1.0),local=clamp((p-delay)/(1.0-delay),0.0,1.0);
            float strokeMask=pairReveal(threshold,local,feather)*(1.0-smoothstep(.62,.7,across));
            mask=max(mask,strokeMask);
        }
        return mix(a,b,mask);
    }
    if(style==18) { // perspective ray intersections with two adjacent cube faces
        float theta=ease*pairPi*.5,c=cos(theta),s=sin(theta);
        float camera=mix(8.0,2.5,perspective),ox=camera*s,oz=-camera*c;
        float rx=2.0*q.x-1.0,ry=(2.0*q.y-1.0)/canonicalAspect;
        float dx=c*rx-s*(camera-1.0),dz=s*rx+c*(camera-1.0);
        vec4 result=pairShade(mix(a,b,ease),1.0-.35*envelope);float nearest=100000.0;
        if(abs(dz)>.000001) {
            float t=(-1.0-oz)/dz,x=ox+t*dx,y=t*ry;
            if(t>0.0&&abs(x)<=1.0&&abs(y)*canonicalAspect<=1.0) {
                result=pairShade(pairFrom(pairUnorient(vec2(x+1.0,y*canonicalAspect+1.0)*.5,direction)),.65+.35*c);nearest=t;
            }
        }
        if(abs(dx)>.000001) {
            float t=(1.0-ox)/dx,z=oz+t*dz,y=t*ry;
            if(t>0.0&&t<nearest&&abs(z)<=1.0&&abs(y)*canonicalAspect<=1.0)
                result=pairShade(pairTo(pairUnorient(vec2(z+1.0,y*canonicalAspect+1.0)*.5,direction)),.65+.35*s);
        }
        return result;
    }
    return b;
}
