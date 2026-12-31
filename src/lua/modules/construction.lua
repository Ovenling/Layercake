
return function(M,Node,R,hooks,base,presentation)
local E={}
local customParticles=require('layercake.particles')(M,R,hooks)
local vectors=setmetatable({}, {__mode='k'})
local fields=setmetatable({}, {__mode='k'})
local function finite(v,key,low,high)
  assert(type(v)=='number' and v==v and math.abs(v)<math.huge,key..' must be finite')
  assert((not low or v>=low) and (not high or v<=high),key..' is out of range');return v
end
local function path(v) return getmetatable(v)=='Layercake.Path' end
local function nonempty(v,key) assert(type(v)=='string' and v:find('%S'),key..' must be a non-empty string') end
local function array(v,key)
  assert(type(v)=='table' and #v>0,key..' must be a non-empty dense array')
  local n=0;for k in pairs(v) do assert(type(k)=='number' and k%1==0 and k>=1 and k<=#v,key..' must be dense');n=n+1 end
  assert(n==#v,key..' must be dense')
end
local commonParticles={count={1,512,'integer'},seed='seed',size={.1,128},lifetime={.05,60},colors='colors'}
local particleControls={confetti={speed={0,4096},spread={0,180},gravity={-4096,4096}},
  sparks={speed={0,4096},spread={0,180},gravity={-4096,4096}},
  dust={speed={0,4096}},snow={speed={0,4096},spread={0,180}},
  trails={path='path'},burst={speed={0,4096}},
  smoke={speed={0,4096},spread={0,180},turbulence={0,128},density={0,1}}}
local function merge(a,b) local v=R.copy(a);for k,x in pairs(b) do v[k]=x end;return v end
E.names={morph={'path','svg'},assembly={'scatter','cascade','connect','diagram'},
  particles={'confetti','sparks','dust','snow','trails','burst','smoke','custom'}}
E.specs={morph={path={to='path',samples={16,512,'integer'}},svg={to='string',samples={16,512,'integer'}}},
  assembly={scatter={distance={0,4096},rotation={-360,360},scale={.001,4},stagger={0,10},seed='seed'},
    cascade={direction={'left','right','top','bottom'},distance={0,4096},scale={.001,4},stagger={0,10}},
    connect={stagger={0,10}},diagram={stagger={0,10},scale={.001,4}}},particles={}}
for _,name in ipairs(E.names.particles) do
  E.specs.particles[name]=name=='custom' and customParticles.spec or merge(commonParticles,particleControls[name])
end
function E.validate(family,name,p,defer)
  if family=='particles' and name=='custom' then return customParticles.validate(p,defer) end
  assert(type(p)=='table','style options must be a table')
  local spec=assert(E.specs[family][name],'unknown construction style')
  for key,v in pairs(p) do
    local rule=assert(spec[key],'unknown '..name..' style parameter: '..tostring(key))
    if defer and R.is(v) then
      assert(type(rule)=='table' and type(rule[1])=='number' and rule[3]~='integer',key..' must be a fixed choice')
    elseif rule=='path' then assert(path(v),key..' requires a native Path')
    elseif rule=='seed' then assert(type(v)=='string' or type(v)=='number','seed must be a string or number');if type(v)=='number' then finite(v,key) end
    elseif rule=='string' then nonempty(v,key)
    elseif rule=='colors' then
      array(v,key);assert(#v<=16,'colors allows at most 16 entries')
      for _,color in ipairs(v) do
        nonempty(color,key)
        if family=='particles' and name=='smoke' then M.particles._smoke_gradient(color) end
      end
    elseif type(rule[1])=='string' then
      local valid=false;for _,choice in ipairs(rule) do valid=valid or v==choice end;assert(valid,'invalid '..key)
    else finite(v,key,rule[1],rule[2]);if rule[3]=='integer' then assert(v%1==0,key..' must be an integer') end end
  end
  if family=='morph' then assert(p.to,'morph requires to') end
end
function E.copy_params(family,p)
  local copied=R.copy(p)
  for _,key in ipairs{'to','path'} do if path(copied[key]) then copied[key]=copied[key]:clone() end end
  if copied.emitter and path(copied.emitter.params.path) then copied.emitter.params.path=copied.emitter.params.path:clone() end
  return copied
end
local attrsAllowed={x=true,y=true,width=true,height=true,name=true,opacity=true,effects=true,rotation=true,
  scale=true,scale_x=true,scale_y=true,anchor_x=true,anchor_y=true}
local function attributes(options,extras)
  assert(type(options)=='table','builder requires an options table')
  local attrs={}
  for key,v in pairs(options) do
    assert(attrsAllowed[key] or extras[key],'unknown builder option: '..tostring(key))
    if attrsAllowed[key] then attrs[key]=v end
  end
  finite(options.width,'width',.001,16384);finite(options.height,'height',.001,16384)
  return attrs
end
function Node:vector(options)
  R.setup_only(hooks.owner(self),'vector')
  local attrs=attributes(options,{src=true,capacity=true});nonempty(options.src,'vector src')
  local capacity=finite(options.capacity or 32,'vector capacity',1,128);assert(capacity%1==0,'capacity must be an integer')
  local layers=M.geometry.morph(hooks.asset(options.src),hooks.asset(options.src),{width=options.width,height=options.height}):sample(0)
  assert(#layers<=capacity,'vector source exceeds capacity')
  local node=self:group(attrs);local pool={};local empty={data=M.path(),fill='#00000000'}
  for i=1,capacity do
    local a=layers[i] or empty
    pool[i]=node:path {name=options.name and options.name..':layer:'..i or nil,
      width=options.width,height=options.height,data=a.data,fill=a.fill}
  end
  vectors[node]={layers=layers,pool=pool,capacity=capacity,width=options.width,height=options.height,empty=empty}
  return node
end
local circle='M -.5 0 C -.5 -.276142 -.276142 -.5 0 -.5 C .276142 -.5 .5 -.276142 .5 0 C .5 .276142 .276142 .5 0 .5 C -.276142 .5 -.5 .276142 -.5 0 Z'
local particleDefaults={confetti={count=72,size=6,lifetime=2.8},sparks={count=48,size=3,lifetime=.8},
  dust={count=36,size=3,lifetime=2.8},snow={count=64,size=4,lifetime=4},
  trails={count=40,size=12,lifetime=.8},burst={count=48,size=7,lifetime=1.2},
  smoke={count=32,size=44,lifetime=3},custom=customParticles.defaults}
function Node:particles(options,attrs)
  R.setup_only(hooks.owner(self),'particles')
  assert(attrs==nil,'preset particle fields use one options table')
  local a=attributes(options,{capacity=true,style=true,at=true,cue=true,duration=true})
  local motion,count,initial
  if options.style~=nil then
    motion={style=options.style,at=options.at,cue=options.cue,duration=options.duration}
    local track=E.particle_declaration(self,motion)
    local p=R.with_context(hooks.context(self),function()
      local resolved=R.resolve(track.params);E.validate(track.family,track.name,resolved);return resolved
    end)
    count=p.count or particleDefaults[track.name].count
    if track.name=='custom' then initial=p end
  else
    assert(options.at==nil and options.cue==nil and options.duration==nil,'particle timing requires a style')
  end
  local capacity=finite(options.capacity or count or 128,'particle capacity',1,512);assert(capacity%1==0,'capacity must be an integer')
  assert(not count or count<=capacity,'particle count exceeds field capacity')
  local node=self:clip(a);local position=#self.children;table.remove(self.children,position)
  -- Keep a failed user factory or motion declaration out of the authored tree.
  local ok,err=pcall(function()
    local pool={}
    for i=1,capacity do
      local particle=node:group {name=options.name and options.name..':particle:'..i or nil,
        width=1,height=1,anchor_x=0,anchor_y=0,opacity=0}
      local body=particle:path {width=1,height=1,data=circle,fill='#00000000',gradient='',opacity=1,
        gradient_center_x=0,gradient_center_y=0,gradient_radius=.5}
      local image=particle:image {x=-.5,y=-.5,width=1,height=1,src='',opacity=0}
      local appearance
      if initial and initial.create then
        appearance=particle:group {width=1,height=1,anchor_x=0,anchor_y=0,opacity=0}
        customParticles.create(appearance,initial,i,capacity,options.width,options.height)
      end
      pool[i]={node=particle,body=body,image=image,appearance=appearance}
    end
    fields[node]={pool=pool,capacity=capacity,width=options.width,height=options.height,create=initial and initial.create,
      images=initial and initial.images~=nil}
    if motion then node:motion(motion) end
  end)
  if not ok then error(err,0) end
  table.insert(self.children,position,node)
  return node
end
local function entry(node,track,mode,data,changed)
  local record={};for key,v in pairs(track) do record[key]=v end
  record.construction={mode=mode,data=data,clock=data.clock}
  return {node=node,track=record,fields=changed}
end
local function context(c) return hooks.context(c.clock) end
local function event(track,ctx)
  local source=context(track.construction)
  local at=R.timing(track.at,source,0);local span=R.timing(track.duration,source,0)
  assert(at>=0 and span>=0,'construction timing must be non-negative')
  return at+ctx.time-source.time,span
end
local function parameters(track)
  return R.with_context(context(track.construction),function()
    local p=R.resolve(track.params);E.validate(track.family,track.name,p);return p
  end)
end
local function numeric(node,keys)
  R.with_context(hooks.context(node),function()
    for _,key in ipairs(keys) do finite(R.resolve(base(node,key,key=='opacity' and 1 or key=='scale' and 1 or 0)),'authored '..key) end
  end)
end
function E.image_bindings(node,records)
  local meta=fields[node];if not meta then return false end
  if meta.images then return true end
  for _,options in ipairs(records) do
    local style=type(options)=='table' and options.style
    if type(style)=='table' and style.family=='particles' and style.name=='custom' and
      type(style.params)=='table' and style.params.images~=nil then return true end
  end
  return false
end
function E.commit_images(node,images) if fields[node] and images then fields[node].images=true end end
function E.image_history(node,plan,images)
  local meta=fields[node];local result={}
  if not images or not meta or meta.images or not plan then return result end
  for _,track in ipairs(plan.tracks) do if track.family=='particles' then
    for i,slot in ipairs(meta.pool) do
      result[#result+1]=entry(slot.image,track,'particle_image',
        {clock=node,bundle=track.particle_bundle,index=i},{src=true,opacity=true,x=true,y=true,width=true,height=true})
    end
  end end
  return result
end
function E.prepare(node,track,images)
  local p=R.with_context(hooks.context(node),function() local v=R.resolve(track.params);E.validate(track.family,track.name,v);return v end)
  if track.family=='morph' then
    local meta=vectors[node];local initial,target,pool,capacity,empty
    if track.name=='svg' then
      assert(meta,'SVG morph requires scene:vector')
      initial,pool,capacity,empty=meta.layers,meta.pool,meta.capacity,meta.empty
      target=M.geometry.morph(hooks.asset(p.to),hooks.asset(p.to),{width=meta.width,height=meta.height,samples=p.samples or 96}):sample(0)
    else
      assert(node.type=='Path','path morph requires a Path node')
      local data=R.with_context(hooks.context(node),function() return R.resolve(base(node,'data')) end)
      assert(path(data),'path morph requires native Path data')
      initial={{data=data:clone(),fill='#FFFFFF'}};target={{data=p.to:clone(),fill='#FFFFFF'}}
      pool={node};capacity=1;empty={data=M.path(),fill='#00000000'}
    end
    assert(#target<=capacity,'morph target exceeds vector capacity')
    local bundle={clock=node,initial=initial,target=target,samples=p.samples or 96,empty=empty}
    M.geometry.morph(initial,target,{samples=bundle.samples}) -- Validate all geometry before installing tracks.
    local result={}
    for i,child in ipairs(pool) do result[#result+1]=entry(child,track,'morph',
      {clock=node,bundle=bundle,index=i,paint=track.name=='svg'},track.name=='svg' and {data=true,fill=true} or {data=true}) end
    return result
  elseif track.family=='assembly' then
    local children={}
    if node.type=='Path' and track.name=='connect' then children={node}
    elseif vectors[node] then for i=1,#vectors[node].layers do children[#children+1]=vectors[node].pool[i] end
    else for _,child in ipairs(node.children) do children[#children+1]=child end end
    assert(#children>0,'assembly requires children or a connector Path')
    local result={}
    for i,child in ipairs(children) do
      assert(not child.type:match('3D$'),'assembly requires 2D children')
      local mode='piece';local annotation=presentation.annotation(child)
      local stroked=child.type=='Path' and R.with_context(hooks.context(child),function()
        return R.resolve(base(child,'stroke_width',0))>0
      end)
      if track.name=='connect' then
        assert(stroked,'connect requires stroked Path nodes');mode='connection'
      elseif track.name=='diagram' then
        if annotation then mode='annotation'
        elseif stroked then mode='connection' end
      end
      if not annotation or annotation.animate or mode~='annotation' then
        numeric(child,{'x','y','opacity','scale','rotation'})
        local changed=mode=='connection' and {trim_end=true,opacity=true} or
          mode=='annotation' and {annotation_progress=true,annotation_content_visible=true} or
          {x=true,y=true,opacity=true,scale=true,rotation=true}
        result[#result+1]=entry(child,track,'assembly',{clock=node,index=i,count=#children,mode=mode,
          trim=base(child,'trim_end',1)},changed)
      end
    end
    return result
  else
    local meta=assert(fields[node],'particle preset motion requires scene:particles {width=...,height=...}')
    assert((p.count or particleDefaults[track.name].count)<=meta.capacity,'particle count exceeds field capacity')
    local bundle={clock=node,meta=meta};local result={}
    if track.name=='custom' then bundle.custom=customParticles.prepare(p,meta) end
    track.particle_bundle=bundle
    for i,slot in ipairs(meta.pool) do
      local data={clock=node,bundle=bundle,index=i}
      result[#result+1]=entry(slot.node,track,'particle',data,{x=true,y=true,rotation=true,scale=true,scale_x=true,scale_y=true,opacity=true})
      result[#result+1]=entry(slot.body,track,'particle_body',data,{data=true,fill=true,gradient=true,opacity=true})
      if images then result[#result+1]=entry(slot.image,track,'particle_image',data,{src=true,opacity=true,x=true,y=true,width=true,height=true}) end
      if slot.appearance then result[#result+1]=entry(slot.appearance,track,'particle_custom',data,{opacity=true}) end
    end
    return result
  end
end
local function ordered(list,ctx)
  table.sort(list,function(a,b) local x,y=event(a,ctx),event(b,ctx);return x<y or x==y and a.order<b.order end)
end
local function progress(track,time,at,span)
  local q=span==0 and (time>=at and 1 or 0) or math.max(0,math.min(1,(time-at)/span))
  local eased=(q==0 or q==1) and q or track.curve(q);finite(eased,'construction easing')
  return math.max(0,math.min(1,eased))
end
local function morphSample(list,ctx)
  local initial=list[1].construction.data.bundle.initial;local active;local signature=tostring(initial)
  local function sample(time)
    if not active then return initial end
    local q=progress(active.track,time,active.at,active.span);local b=active.bundle
    if b.lastQ~=q then b.lastQ=q;b.lastValue=b.engine:sample(q) end
    return b.lastValue
  end
  for _,track in ipairs(list) do
    local at,span=event(track,ctx);if at>ctx.time then break end
    local b=track.construction.data.bundle
    signature=signature..':'..string.format('%.17g:%.17g',at,span)..':'..tostring(b.target)
    if b.signature~=signature then
      b.engine=M.geometry.morph(sample(at),b.target,{samples=b.samples});b.signature=signature;b.lastQ=nil
    end
    active={track=track,at=at,span=span,bundle=b}
  end
  return sample(ctx.time)
end
local function assemblySample(track,ctx)
  local c=track.construction.data;local p=parameters(track);local at,span=event(track,ctx)
  local stagger=math.min(p.stagger or (track.name=='diagram' and .12 or .06),c.count>1 and span*.8/(c.count-1) or 0)
  local start=at+(c.index-1)*stagger;local duration=span-(c.count-1)*stagger
  local q=progress(track,ctx.time,start,duration);local out={offset={},factor={},absolute={}}
  if c.mode=='connection' then
    out.absolute.trim_end=R.resolve(c.trim)*q;out.factor.opacity=q>0 and 1 or 0
  elseif c.mode=='annotation' then
    out.absolute.annotation_progress=q
    out.absolute.annotation_content_visible=math.max(0,math.min(1,(ctx.time-start-duration)/.16))
  else
    out.factor.opacity=q;out.factor.scale=(p.scale or (track.name=='scatter' and .6 or .94))+(1-(p.scale or (track.name=='scatter' and .6 or .94)))*q
    local distance=p.distance or (track.name=='scatter' and 96 or 48)
    if track.name=='scatter' then
      local seed=tostring(p.seed or 'assembly');local angle=M.math.random(seed,'angle:'..c.index)*math.pi*2
      out.offset.x=math.cos(angle)*distance*(1-q);out.offset.y=math.sin(angle)*distance*(1-q)
      out.offset.rotation=(M.math.random(seed,'rotation:'..c.index)*2-1)*(p.rotation or 30)*(1-q)
    elseif track.name=='cascade' then
      local direction=p.direction or 'bottom'
      out.offset.x=(direction=='left' and -distance or direction=='right' and distance or 0)*(1-q)
      out.offset.y=(direction=='top' and -distance or direction=='bottom' and distance or 0)*(1-q)
    end
  end
  return out
end
local palettes={confetti={'#FFCF66','#FD7EA6','#78DACC','#9AABFF'},sparks={'#FFF2B4','#FFCB65','#F58B4C'},
  dust={'#E9DDBE','#CBDADB'},snow={'#FFFFFF','#CBE8FF'},trails={'#78DACC','#93A9FF'},burst={'#FFCF66','#FD7EA6','#78DACC'},
  smoke={'#A8AFB9','#CDD2D8'}}
local function particleSample(track,ctx)
  local c=track.construction.data;local b=c.bundle;local meta=b.meta
  local epoch=hooks.sample_epoch(c.clock)
  if b.epoch==epoch and b.time==ctx.time and b.duration==ctx.duration then return b.values end
  local p=parameters(track)
  local at,span=event(track,ctx);local elapsed=ctx.time-at;local defaults=particleDefaults[track.name]
  -- The subtraction can lose precision when the field begins late in a scene.
  local tolerance=8*2^-52*math.max(math.abs(ctx.time),math.abs(ctx.global_time or 0),math.abs(at),math.abs(elapsed))
  local edge=math.min(tolerance,span*1e-7)
  if math.abs(elapsed)<=edge then elapsed=0
  elseif math.abs(elapsed-span)<=edge then elapsed=span end
  if track.name=='custom' then
    b.values=customParticles.sample(b,p,elapsed,span,circle,tolerance);b.epoch=epoch;b.time=ctx.time;b.duration=ctx.duration
    return b.values
  end
  local colors=p.colors or palettes[track.name]
  if track.name=='smoke' and not b.smokeGradients then
    b.smokeGradients={};for i,color in ipairs(colors) do b.smokeGradients[i]=M.particles._smoke_gradient(color) end
  end
  local values=M.particles._sample_preset(track.name,p,elapsed,span,meta.width,meta.height,meta.capacity,
    defaults,circle,colors,b.smokeGradients)
  b.values=values;b.epoch=epoch;b.time=ctx.time;b.duration=ctx.duration;return values
end
function E.sample(plan,ctx)
  local epoch=ctx.state_owner.context
  if plan.constructionEpoch==epoch and plan.constructionTime==ctx.time and
    plan.constructionDuration==ctx.duration and plan.constructionCount==#plan.tracks then return plan.constructionValue end
  local groups={};local result={}
  for _,track in ipairs(plan.tracks) do if track.construction then
    local mode=track.construction.mode;groups[mode]=groups[mode] or {};table.insert(groups[mode],track)
  end end
  for mode,list in pairs(groups) do
    ordered(list,ctx)
    local current=list[1]
    for _,track in ipairs(list) do local at=event(track,ctx);if at<=ctx.time then current=track end end
    if mode=='morph' then
      local layers=morphSample(list,ctx);local c=current.construction.data
      local value=layers[c.index] or c.bundle.empty
      result[#result+1]={offset={},factor={},absolute={data=value.data,fill=c.paint and value.fill or nil}}
    elseif mode=='assembly' then result[#result+1]=assemblySample(current,ctx)
    else
      local value=particleSample(current,ctx)[current.construction.data.index];local absolute={}
      if mode=='particle_body' then absolute={data=value.data,fill=value.fill,gradient=value.gradient,opacity=value.body_opacity}
      elseif mode=='particle_image' then absolute={src=value.src,opacity=value.image_opacity,
        x=-value.image_width/2,y=-value.image_height/2,width=value.image_width,height=value.image_height}
      elseif mode=='particle_custom' then absolute={opacity=value.custom_opacity}
      else for _,key in ipairs{'x','y','rotation','scale','scale_x','scale_y','opacity'} do absolute[key]=value[key] end end
      result[#result+1]={offset={},factor={},absolute=absolute}
    end
  end
  plan.constructionEpoch=epoch;plan.constructionTime=ctx.time;plan.constructionDuration=ctx.duration
  plan.constructionCount=#plan.tracks;plan.constructionValue=result
  return result
end
return E
end
