local M=Layercake
local function close(a,b) assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b)) end
local function fails(fn,message)
  local ok,error=pcall(fn)
  assert(not ok and tostring(error):find(message,1,true),tostring(error))
end
local function copy(value)
  if type(value)~='table' then return value end
  local result={};for k,v in pairs(value) do result[k]=copy(v) end;return result
end
local function nodes(tree)
  local result={}
  local function walk(node)
    if node._layercake_hidden then return end
    if node.props['layer-id'] then result[node.props['layer-id']]=copy(node.props) end
    for _,child in ipairs(node.children or {}) do walk(child) end
  end
  walk(tree);return result
end
local calls=0
local demo=M.composition {width=800,height=600,fps=60,duration_in_frames=600,setup=function(scene)
  assert(#M.motion.entrance.styles==6 and #M.motion.exit.styles==6 and #M.motion.emphasis.styles==5 and #M.motion.loop.styles==5)
  local moving=M.state(100)
  moving:set {200,at=M.seconds(1),duration=M.seconds(2),easing='linear'}
  local target=scene:group {name='combined',x=moving,y=100,width=160,height=80,opacity=.6,scale=1.2}
  target:rectangle {name='child',width=160,height=80,fill='#20C9B5',effects={M.fx.color {saturation=.8}}}
  local before=#scene.children
  target:motion {at=M.seconds(6),duration=M.seconds(1),easing='linear',style=M.motion.exit.slide {y=-50}}
  local cue=scene:cue {at=M.seconds(1)}
  target:motion {cue=cue,duration=M.seconds(1),easing='linear',style=M.motion.entrance.slide {x=-20,y=50}}
  target:motion {at=M.seconds(2),period=M.seconds(2),style=M.motion.loop.float {y=10}}
  target:motion {at=M.seconds(3),duration=M.seconds(1),style=M.motion.emphasis.pulse {amount=.2}}
  assert(#scene.children==before and #target.children==1,'motion presets must not add wrapper groups')
  local synchronized=M.state(0)
  synchronized:set {1,cue=target:cue('entrance:end')}
  scene:rectangle {name='synchronized',width=synchronized,height=1}
  local ended=M.state(0);ended:set {1,cue=target:cue('exit:end')}
  scene:rectangle {name='ended',width=ended,height=1}
  for _,family in ipairs{'entrance','exit','emphasis','loop'} do
    for _,name in ipairs(M.motion[family].styles) do
      fails(function() M.motion[family][name] {unknown=1} end,'unknown')
      fails(function() M.motion[family][name] {duration=1} end,'unknown')
      fails(function() M.motion[family][name](false) end,'table')
      local item=scene:group {name=family..'-'..name,x=20,y=40,width=100,height=60,opacity=.8}
      item:rectangle {width=100,height=60,fill='#FFCC55'}
      item:motion {at=M.seconds(1),duration=M.seconds(family=='loop' and 4 or 1),period=family=='loop' and M.seconds(1) or nil,
        easing=(family=='entrance' or family=='exit') and 'linear' or nil,style=M.motion[family][name] {}}
      assert(item:cue(family..':start') and item:cue(family..':end'))
    end
  end
  local config={amount=.25};local reusable=M.motion.emphasis.pulse(config);config.amount=1
  for index,scale in ipairs{1,2} do
    local item=scene:rectangle {name='reuse-'..index,width=40,height=40,scale=scale}
    item:motion {at=M.seconds(1),duration=M.seconds(1),style=reusable}
  end
  local repeated=scene:rectangle {name='repeated',width=50,height=50}
  repeated:motion {at=M.seconds(1),duration=M.seconds(1),style=M.motion.emphasis.pulse {amount=.2}}
  repeated:motion {at=M.seconds(3),duration=M.seconds(1),style=M.motion.emphasis.pulse {amount=.4}}
  local repeatedSync=M.state(0);repeatedSync:set {1,cue=repeated:cue('emphasis:2:end')}
  scene:rectangle {name='repeat-sync',width=repeatedSync,height=1}
  local a=scene:rectangle {name='stacked',width=40,height=40,x=100}
  a:motion {period=M.seconds(2),style=M.motion.loop.float {x=10,y=0}}
  a:motion {period=M.seconds(4),style=M.motion.loop.float {x=20,y=0}}
  local amplitude=M.state(0)
  amplitude:set {20,at=M.seconds(1),duration=M.seconds(1),easing='linear'}
  local adjustable=scene:rectangle {name='adjustable',width=40,height=40,y=100}
  adjustable:motion {period=M.seconds(2),style=M.motion.loop.float {y=amplitude}}
  local glow=scene:group {name='glow',width=100,height=60,effects={M.fx.color {brightness=.1}}}
  glow:rectangle {width=100,height=60,fill='#fff'}
  glow:motion {at=M.seconds(1),duration=M.seconds(1),style=M.motion.emphasis.spotlight {radius=9,color='#44DDFF'}}
  local bound=scene:rectangle {name='bounded',width=50,height=50}
  bound:motion {period=M.seconds(2),duration=M.seconds(.5),style=M.motion.loop.float {y=20}}
  local boundSync=M.state(0);boundSync:set {1,cue=bound:cue('loop:end')}
  scene:rectangle {name='bound-sync',width=boundSync,height=1}
  local indefinite=scene:rectangle {name='indefinite',width=50,height=50}
  indefinite:motion {style=M.motion.loop.breathe {}}
  fails(function() indefinite:cue('loop:end') end,'unknown element cue')
  scene:sequence {start=2,duration=5,time_origin=1,setup=function(stage)
    local nested=stage:group {name='nested',x=12,y=24,width=80,height=40}
    local rootCue=scene:cue {at=M.seconds(3)}
    nested:motion {cue=rootCue,duration=M.seconds(1),easing='linear',style=M.motion.entrance.slide {x=80,y=0}}
    nested:motion {at=M.seconds(2),period=M.seconds(2),style=M.motion.loop.sway {angle=10}}
  end}
  local relative=scene:rectangle {name='relative',width=100,height=60}
  relative:motion {style=M.motion.entrance.fade {},at=.2,duration=.2,easing='linear'}
  relative:motion {at=.4,period=.2,style=M.motion.loop.float {y=10}}
  local legacy=scene:rectangle {name='legacy',x=20,y=40,width=100,height=60,opacity=.8}
  legacy:motion {style=M.motion.entrance.fade {},at=M.seconds(1),duration=M.seconds(1),easing='linear',from={y=80,opacity=0}}
  legacy:motion {style=M.motion.exit.fade {},at=M.seconds(3),duration=M.seconds(1),easing='linear',to={opacity=0,y=0}}
  local instant=scene:rectangle {name='instant',width=50,height=50}
  instant:motion {at=M.seconds(1),duration=M.seconds(0),style=M.motion.entrance.reveal {}}
  local schedule={
    {name='leave',at=M.seconds(6),duration=M.seconds(1),easing='linear',style=M.motion.exit.slide {y=-50}},
    {name='enter',at=M.seconds(1),duration=M.seconds(1),easing='linear',style=M.motion.entrance.slide {x=-20,y=50}},
    {name='highlight',at=M.seconds(3),duration=M.seconds(1),style=M.motion.emphasis.pulse {amount=.2}},
    {name='drift',at=M.seconds(2),period=M.seconds(2),style=M.motion.loop.float {y=10}},
  }
  for _,mode in ipairs{'batch','sequential','chained'} do
    local item=scene:rectangle {name=mode,x=100,y=100,width=160,height=80,opacity=.6,scale=1.2}
    if mode=='batch' then assert(item:motion(schedule)==item)
    elseif mode=='sequential' then for _,spec in ipairs(schedule) do assert(item:motion(spec)==item) end
    else assert(item:motion(schedule[1]):motion(schedule[2]):motion(schedule[3]):motion(schedule[4])==item) end
    local named=M.state(0);named:set {1,cue=item:cue('highlight:end')}
    scene:rectangle {name=mode..'-sync',width=named,height=1}
    fails(function() item:cue('drift:end') end,'unknown element cue')
    -- Appending and a failed batch must preserve earlier declarations and cue counts.
    fails(function() item:motion {
      {name='later',at=M.seconds(8),style=M.motion.emphasis.pulse {}}, {style=false},
    } end,'descriptor')
    item:motion {name='later',at=M.seconds(8),style=M.motion.emphasis.pulse {}}
    local appended=M.state(0);appended:set {1,cue=item:cue('emphasis:2:start')}
    scene:rectangle {name=mode..'-appended',width=appended,height=1}
  end
  -- Lists and descriptors are snapshots; subsequent changes cannot alter the plan.
  schedule[2].duration=M.seconds(3);schedule[2].style.params.y=150
  local cycles=scene:rectangle {name='cycles',x=10,y=10,width=100,height=50}
  cycles:motion {
    {at=M.seconds(7.5),duration=M.seconds(.5),easing='linear',style=M.motion.exit.fade {}},
    {at=M.seconds(3),duration=M.seconds(.5),easing='linear',style=M.motion.exit.reveal {}},
    {at=M.seconds(5),duration=M.seconds(.5),easing='linear',style=M.motion.entrance.fade {}},
    {at=M.seconds(1),duration=M.seconds(1),easing='linear',style=M.motion.entrance.scale {scale=.5}},
  }
  local sameTime=scene:rectangle {name='same-time',width=50,height=50}
  sameTime:motion {
    {at=M.seconds(1),duration=M.seconds(1),easing='linear',style=M.motion.entrance.fade {}},
    {at=M.seconds(1),duration=M.seconds(1),easing='linear',style=M.motion.exit.fade {}},
  }
  local invalid=scene:rectangle {name='invalid',x=10,width=50,height=50}
  for _,options in ipairs{
    {},{style=false},{style={family='missing',__layercake_type='motion-style'}},
    {style=M.motion.entrance.fade {},at=-1},
    {style=M.motion.entrance.fade {},duration=-1},
    {style=M.motion.entrance.fade {},duration=false},
    {style=M.motion.entrance.fade {},at=false},
    {style=M.motion.entrance.fade {},cue=cue,at=0},
    {style=M.motion.entrance.fade {},from=false},
    {style=M.motion.entrance.fade {},from={},to={}},
    {style=M.motion.entrance.fade {},easing=false},
    {style=M.motion.entrance.slide {},from={x=0}},
    {style=M.motion.entrance.fade {},period=1},
    {style=M.motion.emphasis.pulse {},easing='linear'},
    {style=M.motion.emphasis.pulse {},duration=0},
    {style=M.motion.loop.float {},period=0},
    {style=M.motion.loop.float {},from={x=0}},
    {style=M.motion.loop.float {y=M.state(false)}},
    {style=M.motion.entrance.fade {},name='entrance'},
    {style=M.motion.entrance.fade {},name='invalid:cue'},
    {style=M.motion.entrance.fade {},name=false},
    {[1]={style=M.motion.entrance.fade {}},[3]={style=M.motion.exit.fade {}}},
    {[0]={style=M.motion.entrance.fade {}}},
    {{style=M.motion.entrance.scale {},name='retry'}, {style=false}},
    {{style=M.motion.entrance.fade {},name='same'}, {style=M.motion.exit.fade {},name='same'}},
    {{style=M.motion.entrance.fade {}},false},
    {[1]={style=M.motion.entrance.fade {}},style=M.motion.entrance.fade {}},
  } do assert(not pcall(invalid.motion,invalid,options)) end
  close(invalid.props.x,10);assert(invalid.props.opacity==nil,'invalid animations must not mutate node properties')
  assert(invalid.props['anchor-x']==nil,'invalid batches must not mutate anchors')
  fails(function() invalid:cue('entrance:start') end,'unknown element cue')
  invalid:motion {name='retry',style=M.motion.emphasis.pulse {},at=M.seconds(8)}
  fails(function() invalid:motion {name='retry',style=M.motion.exit.fade {}} end,'duplicate motion name')
  fails(function() scene:motion {} end,'2D child')
  fails(function() M.motion.entrance.flip {axis='z'} end,'invalid axis')
  fails(function() M.motion.loop.float {x=0/0} end,'finite')
  fails(function() M.motion.emphasis.shake {cycles=2.5} end,'integer')
  fails(function() M.motion.emphasis.flash {opacity=2} end,'out of range')
  fails(function() M.motion.entrance.flip {axis=M.state('x')} end,'fixed style choice')
  local noBounds=scene:text {text='No dimensions'}
  fails(function() noBounds:motion {style=M.motion.entrance.reveal {}} end,'positive node width')
  return function()
    calls=calls+1
    fails(function() invalid:motion {} end,'during scene setup')
  end
end}
local format={width=800,height=600,fps=60,durationInFrames=600}
local samples={}
for _,frame in ipairs{599,90,0,30,60,99,120,150,159,180,210,240,270,300,330,390,420,465,480,90,599,210,0} do
  local before=calls
  local sampled=nodes(demo.render(frame,{},format));local t=frame/60
  assert(calls==before+1,'motion replayed frame callbacks')
  if samples[frame] then
    for key,props in pairs(samples[frame]) do for property,value in pairs(props) do
      if type(value)=='number' then close(sampled[key][property],value) end
    end end
  else samples[frame]=sampled end
  local combined=sampled.combined
  if t==0 then close(combined.x,80);close(combined.y,150);close(combined.opacity,0) end
  if t==2 then close(combined.x,150);close(combined.y,100);close(combined.opacity,.6) end
  if t==3.5 then close(combined.x,200);close(combined.y,90);close(combined.scale,1.44) end
  if t==7 then close(combined.opacity,0);close(combined.y,50) end
  for _,mode in ipairs{'batch','sequential','chained'} do
    for _,key in ipairs{'x','y','scale','opacity','anchor-x','anchor-y'} do
      close(sampled[mode][key],sampled.batch[key])
    end
    close(sampled[mode..'-sync'].width,t>=4 and 1 or 0)
    close(sampled[mode..'-appended'].width,t>=8 and 1 or 0)
  end
  if t==0 then close(sampled.batch.y,150);close(sampled.batch.opacity,0) end
  if t==1.5 then close(sampled.batch.y,125);close(sampled.batch.opacity,.3) end
  if t==0 then close(sampled.cycles.opacity,0);close(sampled.cycles.scale,.5) end
  if t==1.5 then close(sampled.cycles.opacity,.5);close(sampled.cycles.scale,.75) end
  if t>=3.5 and t<5 then close(sampled.cycles.opacity,0);close(sampled.cycles['motion-clips'][1].width,0) end
  if t==5.5 then
    close(sampled.cycles.opacity,1);close(sampled.cycles.scale,1)
    assert(#sampled.cycles['motion-clips']==0,'re-entry must clear the previous reveal clip')
  end
  if t==7.75 then close(sampled.cycles.opacity,.5) end
  if t>=8 then close(sampled.cycles.opacity,0) end
  if t==1.5 then close(sampled['same-time'].opacity,.5) end
  if t==2 then close(sampled['same-time'].opacity,0) end
  close(sampled.child.width,160);close(sampled.child.effects[1].saturation,.8)
  if t==1.5 then
    close(sampled['reuse-1'].scale,1.25);close(sampled['reuse-2'].scale,2.5)
    close(sampled.repeated.scale,1.2)
    close(sampled.legacy.y,60);close(sampled.legacy.opacity,.4)
    close(sampled['entrance-reveal']['motion-clips'][1].width,50)
    close(sampled['exit-reveal']['motion-clips'][1].width,50)
    assert(#sampled.glow.effects==2 and sampled.glow.effects[2].type=='glow')
    close(sampled.glow.effects[2].radius,9)
    close(sampled.stacked.x,100+10*math.sin(t*math.pi)+20*math.sin(t*math.pi/2))
    close(sampled.adjustable.y,90)
  end
  if t==3.5 then close(sampled.repeated.scale,1.4);close(sampled.legacy.opacity,.4);close(sampled.legacy.y,20) end
  if t>=2 then assert(#sampled.glow.effects==1,'completed emphasis must restore the authored effect array') end
  if t>=.5 then close(sampled.bounded.y,20);close(sampled['bound-sync'].width,1) end
  close(sampled.instant.opacity,t>=1 and 1 or 0)
  close(sampled.synchronized.width,t>=2 and 1 or 0)
  close(sampled.ended.width,t>=7 and 1 or 0)
  close(sampled['repeat-sync'].width,t>=4 and 1 or 0)
  if t>=2 and t<7 then
    close(sampled.nested.opacity,math.max(0,math.min(1,t-3)))
    close(sampled.nested.x,12+80*(1-math.max(0,math.min(1,t-3))))
    if t==4.5 then close(sampled.nested.rotation,-10) end
  end
  if frame==99 then
    for _,family in ipairs{'emphasis','loop'} do for _,name in ipairs(M.motion[family].styles) do
      local item=sampled[family..'-'..name]
      assert(item.x~=20 or item.y~=40 or item.opacity~=.8 or
        (item.scale and item.scale~=1) or (item.rotation and item.rotation~=0) or
        (item.effects and #item.effects>0),family..'.'..name..' did not animate')
    end end
  end
  if frame==159 then
    for _,name in ipairs(M.motion.loop.styles) do
      for _,key in ipairs{'x','y','scale','rotation'} do
        local a,b=sampled['loop-'..name][key],samples[99]['loop-'..name][key]
        if a~=nil then close(a,b) end
      end
    end
  end
  if t==0 or t>=2 then
    for _,name in ipairs(M.motion.emphasis.styles) do
      local item=sampled['emphasis-'..name]
      close(item.x,20);close(item.y,40);close(item.opacity,.8)
      if name=='pulse' then close(item.scale,1) end
    end
  end
  if t==0 or t==2 then
    for _,family in ipairs{'entrance','exit'} do for _,name in ipairs(M.motion[family].styles) do
      close(sampled[family..'-'..name].opacity,family=='entrance' and (t==0 and 0 or .8) or (t==0 and .8 or 0))
    end end
  end
end
local half={width=800,height=600,fps=60,durationInFrames=300}
close(nodes(demo.render(90,{},half)).relative.opacity,.5)
close(nodes(demo.render(135,{},half)).relative.y,10)
close(nodes(demo.render(180,{},format)).relative.opacity,.5)
close(nodes(demo.render(270,{},format)).relative.y,10)
return demo
