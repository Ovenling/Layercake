// Original inverse camera geometry; keep aligned with Kernel::camera.
vec4 cameraSceneTransition(vec2 uv,int style,float aspect) {
    float p=u.transitionA.y,ease=smoothstep(0.0,1.0,p),envelope=sin(pairPi*p);
    float intensity=u.transitionC.z,pixel=.5/u.canvasSize.y;
    if(style==45) {
        int direction=int(u.transitionA.w+.5);
        vec2 travel=direction==1?vec2(-1,0):direction==2?vec2(0,-1):direction==3?vec2(0,1):vec2(1,0);
        vec4 result=vec4(0);float total=0.0;
        for(int i=-6;i<=6;++i) {
            float weight=7.0-float(abs(i)),trail=float(i)/6.0*.18*intensity*envelope*envelope;
            vec2 front=uv+travel*(trail-ease*ease*intensity);
            vec2 back=uv+travel*(trail+(1.0-ease)*(1.0-ease)*intensity);
            result+=mix(pairFrom(front),pairTo(back),smoothstep(.38,.62,ease))*weight;
            total+=weight;
        }
        return result/total;
    }
    vec2 origin=u.transitionB.xy,center=origin*vec2(aspect,1),delta=uv*vec2(aspect,1)-center;
    float farthest=length(max(center,vec2(aspect,1)-center));
    if(style==43) {
        float blades=u.transitionD.z,rotation=u.transitionB.w*pairPi/180.0+.48*(1.0-ease),metric=-1000.0;
        for(int i=0;i<int(blades);++i) {
            float theta=rotation+2.0*pairPi*float(i)/blades;
            metric=max(metric,dot(delta,vec2(cos(theta),sin(theta))));
        }
        float radius=ease*(farthest+.03);
        float mask=pairCoverage(radius-metric,pixel+.01*u.transitionA.z);
        vec2 front=pairRotate(delta,-.08*intensity*ease)/(1.0+.65*intensity*ease);
        vec2 back=delta/(1.0+.7*intensity*(1.0-ease));
        float theta=dot(delta,delta)>0.0?atan(delta.y,delta.x):0.0;
        float phase=fract((theta-rotation)*blades/(2.0*pairPi));
        float seam=exp(-min(phase,1.0-phase)*55.0);
        float light=clamp(1.0-envelope*(.15+.45*phase+.2*seam),0.0,1.0);
        return mix(pairShade(pairFrom(origin+front/vec2(aspect,1)),light),pairTo(origin+back/vec2(aspect,1)),mask);
    }
    float recede=smoothstep(0.0,.6,p),depart=smoothstep(.55,1.0,p);
    float scale=(1.0-.48*recede)*(1.0-.9*depart),rotation=(u.transitionB.w*pairPi/180.0+.22)*envelope;
    vec2 offset=vec2(.18*intensity*depart*farthest,1.8*depart*farthest);
    vec2 local=pairRotate(delta-offset,-rotation)/scale;
    float projection=max(.15,1.0-.45*u.transitionE.y*envelope*local.x/max(.001,farthest));
    local/=projection;
    vec2 source=origin+local/vec2(aspect,1);
    float distance=min(min(source.x*aspect,(1.0-source.x)*aspect),min(source.y,1.0-source.y));
    float mask=pairCoverage(distance*scale,pixel)*(1.0-smoothstep(.88,1.0,p));
    float rim=u.transitionF.x>0.0?1.0-smoothstep(0.0,u.transitionF.x,distance):0.0;
    vec4 frame=pairFrom(source);
    frame=mix(frame,vec4(vec3(.86)*frame.a,frame.a),rim*.8*envelope);
    vec2 back=delta/(1.0+.12*intensity*(1.0-ease));
    vec4 background=pairShade(pairTo(origin+back/vec2(aspect,1)),1.0-.2*envelope*exp(-abs(distance)*40.0));
    return mix(background,frame,mask);
}
