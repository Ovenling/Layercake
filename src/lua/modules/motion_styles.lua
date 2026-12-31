
return function(M, Node, R, hooks)
local plans=setmetatable({}, {__mode='k'})
local defaults={x=0,y=0,rotation=0,opacity=1,scale=1,scale_x=1,scale_y=1,blur=0,skew_x=0,skew_y=0,annotation_progress=1}
local function finite(v,key,minimum,maximum)
  assert(type(v)=='number' and v==v and math.abs(v)<math.huge,
    key..' must be a finite number')
  assert((minimum==nil or v>=minimum) and (maximum==nil or v<=maximum),key..' is out of range')
  return v
end
local specs={
  entrance={fade={},slide={x='number',y='number'},scale={scale={0,4}},
    flip={axis={'x','y'},angle={0,90}},reveal={direction={'left','right','top','bottom'},feather={0,256}},
    collapse={axis={'x','y','both'}}},
  emphasis={pulse={amount={0,2},cycles={1,32}},shake={x={0,256},y={0,256},cycles={1,32}},
    bounce={height={0,512},bounces={1,32}},flash={opacity={0,1},cycles={1,32}},
    spotlight={radius={0,256},strength={0,1},color='color'}},
  loop={float={x='number',y='number',phase='number'},breathe={amount={0,2},phase='number'},
    orbit={radius_x={0,4096},radius_y={0,4096},phase='number'},
    sway={angle={0,180},phase='number'},scroll={x='number',y='number',phase='number'}},
}
specs.exit=specs.entrance
local names={entrance={'fade','slide','scale','flip','reveal','collapse'},
  exit={'fade','slide','scale','flip','reveal','collapse'},
  emphasis={'pulse','shake','bounce','flash','spotlight'},
  loop={'float','breathe','orbit','sway','scroll'}}
local function property(node,key,fallback)
  local value=hooks.authored(node,key:gsub('_','-'))
  if value==nil then value=fallback end
  return value
end
local function base(node,key,fallback)
  local value=plans[node] and plans[node].base[key]
  if value==nil then value=property(node,key,fallback) end
  return value
end
local presentation=require('layercake.presentation')(M,Node,R,hooks,base)
local construction=require('layercake.construction')(M,Node,R,hooks,base,presentation)
local extra={specs={},names={}};local providers={}
for _,provider in ipairs{presentation,construction} do
  for family,list in pairs(provider.names) do
    extra.names[family]=list;extra.specs[family]=provider.specs[family];providers[family]=provider
  end
end
function extra.validate(family,...) return providers[family].validate(family,...) end
function extra.prepare(node,track,images) return providers[track.family].prepare(node,track,images) end
function extra.sample(plan,ctx)
  local result={}
  for _,provider in ipairs{presentation,construction} do
    for _,value in ipairs(provider.sample(plan,ctx)) do result[#result+1]=value end
  end
  return result
end
for family,list in pairs(extra.names) do names[family]=list;specs[family]=extra.specs[family] end
local function validate(family,name,params,defer)
  if extra.specs[family] then return extra.validate(family,name,params,defer) end
  local spec=specs[family] and specs[family][name]
  assert(spec,'unknown '..tostring(family)..' style: '..tostring(name))
  assert(type(params)=='table','style options must be a table')
  for key,value in pairs(params) do
    local rule=spec[key]
    assert(rule,'unknown '..name..' style parameter: '..tostring(key))
    if defer and R.is(value) then
      assert(rule=='number' or rule=='color' or (type(rule)=='table' and type(rule[1])=='number'),
        key..' must be a fixed style choice')
    elseif rule=='number' then finite(value,key)
    elseif rule=='color' then assert(type(value)=='string' and value:find('%S'),key..' must be a color string')
    elseif type(rule[1])=='string' then
      local found=false;for _,choice in ipairs(rule) do found=found or value==choice end
      assert(found,'invalid '..key)
    else
      finite(value,key,rule[1],rule[2])
      if key=='cycles' or key=='bounces' then assert(value%1==0,key..' must be an integer') end
    end
  end
end
M.motion={}
for family,list in pairs(names) do
  local namespace
  if family=='particles' then namespace=M.particles else namespace={};M.motion[family]=namespace end
  namespace.styles=R.copy(list)
  for _,name in ipairs(list) do
    namespace[name]=function(params)
      if params==nil then params={} end
      validate(family,name,params,true)
      local provider=providers[family]
      local copied=provider and provider.copy_params and provider.copy_params(family,params) or R.copy(params)
      return {__layercake_type='motion-style',family=family,name=name,params=copied}
    end
  end
end
local function timing(track,ctx)
  local at=R.timing(track.at,ctx,0)
  local duration=track.duration~=nil and R.timing(track.duration,ctx,0) or nil
  assert(at>=0,'animation start must be non-negative in its scene')
  assert(not duration or duration>=0,'animation duration must be non-negative')
  return at,duration
end
local function pose(track,ctx)
  local at,duration=timing(track,ctx)
  local p=R.resolve(track.params)
  validate(track.family,track.name,p)
  local elapsed=ctx.time-at
  local period=track.family=='loop' and elapsed>=0 and R.timing(track.period,ctx,0) or nil
  return M.animation._sample_motion(track.family,track.name,p,elapsed,duration,period,
    track.curve,track.custom,track.width,track.height,R.resolve)
end
local function fields(track)
  if track.custom then local result={};for key in pairs(track.custom) do result[key]=true end;return result end
  local name,family,p=track.name,track.family,track.params
  if family=='loop' then
    if name=='float' or name=='orbit' or name=='scroll' then return {x=true,y=true} end
    if name=='breathe' then return {scale=true} end
    return {rotation=true}
  end
  if family=='emphasis' then
    if name=='pulse' then return {scale=true} elseif name=='shake' then return {x=true,y=true}
    elseif name=='bounce' then return {y=true} elseif name=='flash' then return {opacity=true}
    else return {effects=true} end
  end
  local result={opacity=true}
  if name=='slide' then result.x=true;result.y=true elseif name=='scale' then result.scale=true
  elseif name=='flip' then result[(p.axis or 'x')=='x' and 'scale_y' or 'scale_x']=true
  elseif name=='collapse' then
    if p.axis~='y' then result.scale_x=true end
    if p.axis~='x' then result.scale_y=true end
  elseif name=='reveal' then result['motion-clips']=true end
  return result
end
local function poses(plan,ctx)
  local epoch=ctx.state_owner.context
  if plan.poseEpoch==epoch and plan.poseTime==ctx.time and plan.poseDuration==ctx.duration and
    plan.poseCount==#plan.tracks then return plan.poseValue end
  local current,first,currentAt,firstAt
  for _,track in ipairs(plan.tracks) do
    if track.family=='entrance' or track.family=='exit' then
      local at=timing(track,ctx)
      if firstAt==nil or at<firstAt or (at==firstAt and track.order>first.order) then first,firstAt=track,at end
      if at<=ctx.time and (currentAt==nil or at>currentAt or (at==currentAt and track.order>current.order)) then
        current,currentAt=track,at
      end
    end
  end
  -- Visibility events replace their predecessor, allowing an element to re-enter.
  -- Before the first event, only that event supplies its initial pose.
  current=current or first
  local result={}
  for _,track in ipairs(plan.tracks) do
    if not extra.specs[track.family] and ((track.family~='entrance' and track.family~='exit') or track==current) then
      result[#result+1]=pose(track,ctx)
    end
  end
  for _,value in ipairs(extra.sample(plan,ctx)) do result[#result+1]=value end
  plan.poseEpoch=epoch;plan.poseTime=ctx.time;plan.poseDuration=ctx.duration
  plan.poseCount=#plan.tracks;plan.poseValue=result
  return result
end
local function install(node,plan,changed)
  local values={}
  R.with_context(hooks.context(node),function()
    for key in pairs(changed) do
      if plan.base[key]==nil then
        plan.base[key]=key=='motion-clips' and {} or property(node,key,key=='effects' and {} or defaults[key] or 0)
      end
      values[key]=M.state.derived(function(ctx)
        local value=R.resolve(plan.base[key])
        local sampled=poses(plan,ctx)
        if key=='effects' then
          local effects=R.copy(value)
          for _,nextPose in ipairs(sampled) do if nextPose.effect then effects[#effects+1]=nextPose.effect end end
          return effects
        elseif key=='motion-clips' then
          local clips={}
          for _,nextPose in ipairs(sampled) do if nextPose.clip then clips[#clips+1]=nextPose.clip end end
          return clips
        end
        if key=='src' or key=='data' or key=='fill' or key=='gradient' then
          for _,nextPose in ipairs(sampled) do if nextPose.absolute[key]~=nil then value=nextPose.absolute[key] end end
          if key=='data' then assert(type(value)=='string' or getmetatable(value)=='Layercake.Path','morph requires Path data')
          else assert(type(value)=='string' and (key=='gradient' or key=='src' or value:find('%S')),'motion requires a paint or source string') end
          return value
        end
        finite(value,'authored '..key)
        local offset,factor=0,1
        for _,nextPose in ipairs(sampled) do
          if nextPose.absolute[key]~=nil then value=nextPose.absolute[key] end
          offset=offset+(nextPose.offset[key] or 0);factor=factor*(nextPose.factor[key] or 1)
        end
        return value*factor+offset
      end)
    end
    node:set(values)
  end)
end
local optionsSpec={at=true,cue=true,duration=true,easing=true,style=true,from=true,to=true,period=true,name=true}
local function declaration(node,options,existing,occupied)
  assert(type(options)=='table','motion requires an animation table')
  local descriptor=options.style
  assert(type(descriptor)=='table' and descriptor.__layercake_type=='motion-style' and specs[descriptor.family],
    'motion style must be a Layercake style descriptor')
  local family=descriptor.family
  local method='motion'
  local owner=hooks.owner(node)
  for key in pairs(options) do
    assert(optionsSpec[key] and (key~='period' or family=='loop') and
      (key~='easing' or family=='entrance' or family=='exit' or (extra.specs[family] and family~='particles')) and
      ((key~='from' and key~='to') or family=='entrance' or family=='exit'),
      'unknown '..method..' option: '..tostring(key))
  end
  assert(not (options.at~=nil and options.cue~=nil),method..' accepts at or cue, not both')
  if options.cue~=nil then assert(R.is_cue(options.cue),'cue must be a Layercake cue') end
  if options.name~=nil then
    assert(type(options.name)=='string' and options.name:find('%S') and not options.name:find(':',1,true),
      'motion name must be a non-empty string without colons')
    assert(not names[options.name] and options.name~='motion','motion name is reserved: '..options.name)
    assert(not occupied[options.name],'duplicate motion name: '..options.name)
    occupied[options.name]=true
  end
  validate(family,descriptor.name,descriptor.params,true)
  assert((options.from==nil and options.to==nil) or descriptor.name=='fade',
    'custom from/to endpoints require an entrance or exit fade style')
  local at=options.cue
  if at==nil then at=options.at end
  if at==nil then at=0 end
  local track={family=family,name=descriptor.name,label=options.name,params=R.copy(descriptor.params),
    at=R.copy(at),duration=R.copy(options.duration),period=R.copy(options.period)}
  if track.duration==nil and family~='loop' and not (family=='media' and track.name=='sequence') then
    track.duration=M.seconds(family=='particles' and 4 or family=='morph' and 1 or family=='assembly' and 1.2 or
      family=='emphasis' and .7 or extra.specs[family] and .8 or .5)
  end
  if family=='loop' and track.period==nil then track.period=M.seconds(3) end
  local ctx=hooks.context(node)
  local _,duration=timing(track,ctx)
  if family=='emphasis' then assert(duration>0,'emphasis duration must be positive') end
  if family=='loop' then assert(R.timing(track.period,ctx,0)>0,'motion period must be positive') end
  local easing=options.easing
  if easing==nil then easing=family=='exit' and 'in_cubic' or 'out_cubic' end
  track.curve=type(easing)=='string' and M.animation.easing[easing] or easing
  assert(type(track.curve)=='function','unknown '..method..' easing')
  if options.from~=nil or options.to~=nil then
    local from=options.from==nil and (family=='entrance' and {opacity=0} or {}) or options.from
    local to=options.to==nil and (family=='exit' and {opacity=0} or {}) or options.to
    assert(type(from)=='table' and type(to)=='table',method..' endpoints must be tables')
    local keys={};for key in pairs(from) do keys[key]=true end;for key in pairs(to) do keys[key]=true end
    assert(next(keys),method..' requires numeric properties')
    track.custom={}
    for key in pairs(keys) do
      assert(type(key)=='string' and key~='visible',method..' properties must be numeric node properties')
      local canonical=key:gsub('-','_')
      local authored=existing and existing.base[canonical]
      if authored==nil then authored=property(node,canonical,defaults[canonical]) end
      authored=R.with_context(ctx,function() return R.resolve(authored) end)
      local a,b=from[key],to[key]
      if a==nil then a=authored end;if b==nil then b=authored end
      finite(a,method..' from');finite(b,method..' to');track.custom[canonical]={a,b}
    end
  end
  return track
end
-- Builders validate timing and style before creating their retained children.
function construction.particle_declaration(node,options)
  assert(type(options.style)=='table' and options.style.family=='particles',
    'particles style must be a Layercake.particles descriptor')
  return declaration(node,options,nil,{})
end
local function prepare(node,options,existing,occupied,images)
  local track=declaration(node,options,existing,occupied)
  local family=track.family
  if extra.specs[family] then return track,{},extra.prepare(node,track,images) end
  local changed=fields(track)
  local ctx=hooks.context(node)
  R.with_context(ctx,function()
    validate(family,track.name,R.resolve(track.params))
    for key in pairs(changed) do
      if defaults[key]~=nil then finite(R.resolve(existing and existing.base[key] or property(node,key,defaults[key])),'authored '..key) end
    end
    if changed.effects then
      assert(type(R.resolve(existing and existing.base.effects or property(node,'effects',{})))=='table',
        'authored effects must be an array')
    end
    if track.name=='reveal' then
      track.width=property(node,'width');track.height=property(node,'height')
      finite(R.resolve(track.width),'reveal requires a positive node width',.001)
      finite(R.resolve(track.height),'reveal requires a positive node height',.001)
    end
  end)
  return track,changed
end
local function declarations(input)
  assert(type(input)=='table','motion requires an animation table or a non-empty array')
  for key in pairs(input) do if type(key)~='number' then return {input} end end
  local count=0
  for key in pairs(input) do
    assert(key>=1 and key%1==0,'motion array indices must be positive integers')
    count=count+1
  end
  assert(count>0,'motion requires a style or a non-empty animation array')
  for index=1,count do assert(input[index]~=nil,'motion array must be dense') end
  return input
end
function Node:motion(input)
  local owner=hooks.owner(self)
  R.setup_only(owner,'motion')
  assert(self.type~='Scene' and not self.type:match('3D$'),'motion requires a 2D child element')
  local node=self
  local existing=plans[node]
  local occupied=R.copy(existing and existing.names or {})
  local pending,staged={},{}
  local records=declarations(input)
  local images=construction.image_bindings(node,records)
  local function stage(target,track,affected)
    local item=staged[target]
    if not item then item={tracks={},changed={}};staged[target]=item end
    item.tracks[#item.tracks+1]=track
    for key in pairs(affected) do item.changed[key]=true end
  end
  for _,item in ipairs(construction.image_history(node,existing,images)) do stage(item.node,item.track,item.fields) end
  -- Validate the entire batch, including expanded child tracks, before mutation.
  for _,options in ipairs(records) do
    local track,affected,expanded=prepare(node,options,existing,occupied,images)
    pending[#pending+1]=track;stage(node,track,affected)
    for _,item in ipairs(expanded or {}) do stage(item.node,item.track,item.fields) end
  end
  for target,item in pairs(staged) do
    R.with_context(hooks.context(target),function()
      for key in pairs(item.changed) do
        if key~='effects' and key~='motion-clips' then
          local value=plans[target] and plans[target].base[key]
          if value==nil then value=property(target,key,defaults[key] or 0) end
          value=R.resolve(value)
          if key=='src' or key=='fill' or key=='gradient' then
            assert(type(value)=='string' and (key=='gradient' or key=='src' or value:find('%S')),'motion requires a paint or source string')
          elseif key=='data' then assert(type(value)=='string' or getmetatable(value)=='Layercake.Path','morph requires Path data')
          else finite(value,'authored '..key) end
        end
      end
    end)
  end
  for target,item in pairs(staged) do
    local plan=plans[target] or {base={},tracks={},counts={},names={}}
    plans[target]=plan
    for _,track in ipairs(item.tracks) do
      track.order=#plan.tracks+1;plan.tracks[#plan.tracks+1]=track
    end
  end
  local plan=plans[node];plan.names=occupied
  construction.commit_images(node,images)
  for target,item in pairs(staged) do
    local changed=item.changed
    local ctx=hooks.context(target)
    if changed.scale or changed.scale_x or changed.scale_y or changed.rotation then
      local anchors={}
      for _,axis in ipairs{'x','y'} do
        local key='anchor_'..axis
        if property(target,key)==nil then
          local dimension=property(target,axis=='x' and 'width' or 'height',0)
          R.with_context(ctx,function() anchors[key]=M.state.derived(function() return R.resolve(dimension)/2 end) end)
        end
      end
      if next(anchors) then target:set(anchors) end
    end
    install(target,plans[target],changed)
  end
  local cues=hooks.cues(node)
  for _,track in ipairs(pending) do
    local family=track.family
    plan.counts[family]=(plan.counts[family] or 0)+1
    local prefixes={family,family..':'..plan.counts[family]}
    if track.label then prefixes[#prefixes+1]=track.label end
    for _,prefix in ipairs(prefixes) do
      cues[prefix..':start']=R.cue(owner,hooks.scope(node),R.copy(track.at))
      if track.duration then cues[prefix..':end']=R.cue(owner,hooks.scope(node),function(context)
        local at,span=timing(track,context);return at+span
      end) else cues[prefix..':end']=nil end
    end
  end
  return node
end
end
