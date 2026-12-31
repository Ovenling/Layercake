local function close(a,b) assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b)) end
local function fails(fn,message)
  local ok,err=pcall(fn)
  assert(not ok and tostring(err):find(message,1,true),tostring(err))
end
assert(Layercake.seconds(.5).seconds==.5)
fails(function() Layercake.seconds(math.huge) end,'finite')
local function nodes(tree,out)
  out=out or {}
  if tree.props and tree.props['layer-id'] then out[tree.props['layer-id']]=tree.props end
  for _,child in ipairs(tree.children or {}) do nodes(child,out) end
  return out
end
local format={fps=60,width=640,height=360,durationInFrames=7200}
local calls=0
local rootCue,lateCue,scheduled,headline
local demo=Layercake.composition {setup=function(root)
  rootCue=root:cue {name='Reveal',at=Layercake.seconds(2)}
  local count=Layercake.state(10)
  scheduled=count
  count:set {110,cue=rootCue,duration=Layercake.seconds(2),easing='linear'}
  -- Out-of-order declarations are sorted; an interruption samples its predecessor.
  count:set {value=30,at=Layercake.seconds(4)}
  count:set {210,at=Layercake.seconds(3),duration=Layercake.seconds(2),easing='linear'}
  -- A repeated target restarts from the current interpolated value.
  count:set {210,at=Layercake.seconds(3.5),duration=Layercake.seconds(2),easing='linear'}
  headline=root:text {name='headline',text='A shared moment',x=10,y=30,font_size=24}
  headline:motion {style=Layercake.motion.entrance.fade {},cue=rootCue,duration=Layercake.seconds(1),easing='linear',
    from={opacity=0,y=60},to={opacity=1,y=30}}
  local after=Layercake.state {x=0,color={0,0,0}}
  after:set {value={x=100,color={1,2,3}},cue=headline:cue('entrance:end'),duration=Layercake.seconds(2),
    easing=function(p) return p*p end}
  root:rectangle {name='count',width=count,height=10,x=after.x,y=after.color[2]}
  local tied=Layercake.state(0)
  tied:set {100,cue=rootCue,duration=Layercake.seconds(2),easing='linear'}
  tied:set {200,cue=rootCue,duration=Layercake.seconds(2),easing='linear'}
  root:rectangle {name='tied',width=tied,height=10}
  local fraction=root:cue {at=.25}
  local relative=Layercake.state(0)
  relative:set {100,cue=fraction,duration=.25,easing='cubic-bezier(0,0,1,1)'}
  root:rectangle {name='relative',width=relative,height=10}
  root:sequence {start=1,duration=6,time_origin=.5,setup=function(child)
    -- A root cue at 2s corresponds to child time 1.5s, not child time 2s.
    local own=Layercake.state(0)
    own:set {100,cue=rootCue,duration=Layercake.seconds(1),easing='linear'}
    child:rectangle {name='child',width=own,height=10,x=count}
    lateCue=child:cue {name='Child cue',at=Layercake.seconds(4)}
    local text=child:text {name='child-text',text='Scoped cue'}
    text:motion {style=Layercake.motion.entrance.fade {},at=Layercake.seconds(4),duration=Layercake.seconds(.5),easing='linear'}
    local synced=Layercake.state(0)
    synced:set {10,cue=text:cue('entrance:start'),duration=Layercake.seconds(.5),easing='linear'}
    child:rectangle {name='child-sync',width=synced,height=10}
    assert(not pcall(child.cue,child,'named',1))
    child:cue {name='named',at=Layercake.seconds(1)}
    local box=child:rectangle {name='named',width=10,height=10}
    child:animate(box,{x={{at='named',value=0},{at=2,value=10}}})
    local entered=child:rectangle {name='entered',width=10,height=10}
    child:enter(entered,{cue=rootCue,duration=Layercake.seconds(1),from={opacity=0},easing='linear'})
  end}
  root:sequence {start=3,duration=4,setup=function(sibling)
    local follower=Layercake.state(0)
    follower:set {100,cue=lateCue,duration=Layercake.seconds(1),easing='linear'}
    sibling:rectangle {name='sibling',width=follower,height=10}
  end}
  fails(function() count(10) end,'one change table')
  fails(function() count:set {10,at=0,cue=rootCue} end,'exactly one')
  fails(function() count:set {10} end,'exactly one')
  fails(function() count:set {10,cue='Reveal'} end,'Layercake cue')
  fails(function() count:set {10,at=-1} end,'non-negative')
  fails(function() count:set {10,at=0,duration=-1} end,'non-negative')
  fails(function() count:set {false,at=0,duration=1} end,'numeric tables')
  fails(function() count:set {10,at=0,easing='missing'} end,'unknown')
  fails(function() count:set {10,at=0,easing=false} end,'unknown')
  local invalid=root:text {text='invalid appearance'}
  fails(function() invalid:motion {style=Layercake.motion.entrance.fade {},easing=false} end,'unknown motion easing')
  fails(function() invalid:motion {style=Layercake.motion.entrance.fade {},from=false} end,'endpoints must be tables')
  fails(function() root:cue {at=-1} end,'inside')
  fails(function() root:cue {at=Layercake.seconds(121)} end,'inside')
  fails(function() headline:cue('missing') end,'unknown element cue')
  return function()
    calls=calls+1
    fails(function() count:set {500,at=0} end,'during scene setup')
    fails(function() root:cue {at=0} end,'during scene setup')
  end
end}
local function expected(t)
  if t<2 then return 10 end
  if t<3 then return 10+100*(t-2)/2 end
  if t<3.5 then return 60+150*(t-3)/2 end
  if t<4 then return 97.5+112.5*(t-3.5)/2 end
  return 30
end
-- First seek jumps straight to two minutes; no history or cache warmup needed.
for _,frame in ipairs{7199,180,150,120,0,210,225,239.5,240,180,180,0,330,270,299.5} do
  local before=calls
  local result=nodes(demo.render(frame,{},format));local t=frame/60
  assert(calls==before+1,'scheduled animation replayed callbacks')
  close(result.count.width,expected(t))
  close(result.count.x,100*math.max(0,math.min(1,(t-3)/2))^2)
  close(result.count.y,2*math.max(0,math.min(1,(t-3)/2))^2)
  close(result.headline.opacity,math.max(0,math.min(1,t-2)))
  close(result.headline.y,60-30*math.max(0,math.min(1,t-2)))
  close(result.tied.width,200*math.max(0,math.min(1,(t-2)/2)))
  if t>=1 and t<7 then
    close(result.child.width,100*math.max(0,math.min(1,t-2)))
    close(result.entered.opacity,math.max(0,math.min(1,t-2)))
    close(result['child-text'].opacity,math.max(0,math.min(1,(t-4.5)/.5)))
    close(result['child-sync'].width,10*math.max(0,math.min(1,(t-4.5)/.5)))
    close(result.named.x,10*math.max(0,math.min(1,t-1.5)))
  end
  if t>=3 and t<7 then close(result.sibling.width,100*math.max(0,math.min(1,t-4.5))) end
end
local markers=demo.cue_markers(60)
assert(markers[1].name=='Reveal' and markers[1].frame==120)
assert(markers[2].frame==270 and markers[3].frame==90)
-- Changed duration recompiles relative segments (including ancestor cues).
close(nodes(demo.render(2700,{},format)).relative.width,50)
local shorter={fps=60,width=640,height=360,durationInFrames=3600}
close(nodes(demo.render(1350,{},shorter)).relative.width,50)
close(nodes(demo.render(2700,{},format)).relative.width,50)
local other=Layercake.composition {setup=function(root)
  local value=Layercake.state(0)
  fails(function() value:set {10,cue=rootCue} end,'another composition')
end}
other.render(0,{},format)
-- Native host serialization and nonmonotonic samples exercise the public API.
return Layercake.composition {fps=60,duration_in_frames=600,setup=function(root)
  local reveal=root:cue {at=Layercake.seconds(2)}
  local text=root:text {name='cue-text',text='Reveal together'}
  text:motion {style=Layercake.motion.entrance.fade {},cue=reveal,duration=Layercake.seconds(1),easing='linear'}
  local count=Layercake.state(0)
  count:set {100,cue=text:cue('entrance:start'),duration=Layercake.seconds(1),easing='linear'}
  root:rectangle {name='cue-state',width=count,height=10}
end}
