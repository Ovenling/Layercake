local function close(a,b) assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b)) end
local function fails(fn,message)
  local ok,err=pcall(fn)
  assert(not ok and tostring(err):find(message,1,true),tostring(err))
end
local function nodes(tree,out)
  out=out or {}
  if tree.props and tree.props['layer-id'] then out[tree.props['layer-id']]=tree.props end
  for _,child in ipairs(tree.children or {}) do nodes(child,out) end
  return out
end
local format={width=64,height=64,fps=10,durationInFrames=1200}
local calls=0
local demo=Layercake.composition {setup=function(root)
  local count=Layercake.state(10)
  assert(count:set {200,at=0,duration=Layercake.seconds(2),easing='linear'}==count)
  assert(count {value=300,at=Layercake.seconds(.5),duration=Layercake.seconds(2),easing='linear'}==count)
  count:set {300,at=Layercake.seconds(1),duration=Layercake.seconds(2),easing='linear'}
  assert(count()==10 and tostring(count)=='10') -- Setup always reads the initial value.
  local step=Layercake.state(0)
  step:set {25,at=Layercake.seconds(1)} -- Duration defaults to zero.
  step:set {value=0,at=Layercake.seconds(2)}
  local boolean=Layercake.state(false)
  boolean:set {true,at=0}
  boolean:set {false,at=Layercake.seconds(1)}
  boolean:set {value=true,at=Layercake.seconds(2)}
  boolean:set {value=false,at=Layercake.seconds(3)}
  local delayed=Layercake.state(false)
  delayed:set {true,at=Layercake.seconds(2)}
  local empty=Layercake.state {1,2}
  empty:set {value={},at=Layercake.seconds(1)}
  local label=Layercake.state('initial')
  label:set {'changed',at=Layercake.seconds(1)}
  local vector=Layercake.state {x=0,color={0,0,0}}
  vector:set {value={x=100,color={1,2,3}},at=0,duration=Layercake.seconds(2),easing=function(p) return p*p end}
  local relative=Layercake.state(0)
  relative:set {100,at=.1,duration=.2,easing='cubic-bezier(0,0,1,1)'}
  local default=Layercake.state(0)
  default:set {1,at=0,duration=Layercake.seconds(1)}
  local changedShape=Layercake.state {1,2}
  changedShape:set {value={x=5},at=0}
  changedShape:set {value={x=10},at=Layercake.seconds(1),duration=Layercake.seconds(1),easing='linear'}
  root:rectangle {name='count',width=count,height=10,x=step,y=default,rotation=relative}
  root:text {name='boolean',text=boolean:map(tostring)}
  root:text {name='label',text=label}
  root:text {name='delayed',text=delayed:map(tostring)}
  root:rectangle {name='empty',width=#empty,height=1}
  root:rectangle {name='vector',x=vector.x,y=vector.color[2],width=10,height=10}
  root:rectangle {name='shape',width=changedShape.x,height=10}
  local nilTarget={value=nil,at=0}
  for _,invalid in ipairs{
    {},{at=0},{1},{1,at=0,cue=root:cue {at=0}},{1,value=2,at=0},
    {false,value=false,at=0},{1,2,at=0},{1,at=0,extra=true},nilTarget,
  } do fails(function() count:set(invalid) end,'state') end
  fails(function() count:set(nil) end,'one change table')
  fails(function() count:set({200,at=0},{at=0}) end,'one change table')
  fails(function() count(nil) end,'one change table')
  fails(function() count(1,2) end,'zero or one')
  fails(function() count:set {0/0,at=0} end,'finite')
  fails(function() count:set {1,at=math.huge} end,'finite')
  fails(function() count:set {1,at=-1} end,'non-negative')
  fails(function() count:set {1,at=0,duration=-1} end,'non-negative')
  fails(function() count:set {1,at=0,duration=false} end,'scene fraction')
  fails(function() count:set {1,at=0,easing=false} end,'unknown')
  fails(function() count:set {1,at=0,easing='missing'} end,'unknown')
  fails(function() label:set {'bad animation',at=0,duration=1} end,'numeric tables')
  fails(function() boolean:set {false,at=0,duration=1} end,'numeric tables')
  fails(function() count:set {value=count,at=0} end,'concrete')
  fails(function() count:set {value={nested=count},at=0} end,'concrete')
  local cyclic={};cyclic.self=cyclic
  fails(function() count:set {value=cyclic,at=0} end,'cyclic')
  fails(function() (count*2):set {10,at=0} end,'read-only')
  return function()
    calls=calls+1
    fails(function() count:set {200,at=0} end,'during scene setup')
    fails(function() count {200,at=0} end,'during scene setup')
  end
end}
local function expected(t)
  if t<.5 then return 10+190*t/2 end
  if t<1 then return 57.5+242.5*(t-.5)/2 end
  return 118.125+181.875*math.min(1,(t-1)/2)
end
for _,frame in ipairs{1199,0,1,5,8,10,15,20,30,8,8,0,12.5,15,10.5,30} do
  local before=calls
  local result=nodes(demo.render(frame,{},format));local t=frame/10
  assert(calls==before+1,'scheduled setter replayed frames')
  close(result.count.width,expected(t))
  assert(result.count.x==(t>=1 and t<2 and 25 or 0))
  close(result.count.y,t>=1 and 1 or 1-(1-t)^3)
  close(result.vector.x,100*math.min(1,t/2)^2)
  close(result.vector.y,2*math.min(1,t/2)^2)
  assert(result.boolean.text==tostring((t<1) or (t>=2 and t<3)))
  assert(result.label.text==(t>=1 and 'changed' or 'initial'))
  assert(result.delayed.text==tostring(t>=2))
  assert(result.empty.width==(t>=1 and 0 or 2))
  close(result.shape.width,5+5*math.max(0,math.min(1,t-1)))
end
close(nodes(demo.render(240,{},format)).count.rotation,50)
local shorter={width=64,height=64,fps=10,durationInFrames=600}
close(nodes(demo.render(120,{},shorter)).count.rotation,50)
close(nodes(demo.render(240,{},format)).count.rotation,50)
-- Resolve value shape against chronological predecessors, not declaration order.
local reordered=Layercake.composition {setup=function(root)
  local value=Layercake.state('initial')
  value:set {20,at=Layercake.seconds(2),duration=Layercake.seconds(1),easing='linear'}
  value:set {10,at=Layercake.seconds(1)}
  root:text {name='reordered',text=value:map(tostring)}
end}
assert(nodes(reordered.render(25,{},format)).reordered.text=='15.0')
local badShape=Layercake.composition {setup=function(root)
  local value=Layercake.state {x=0}
  value:set {value={y=1},at=0,duration=1}
  root:rectangle {width=value.x,height=1}
end}
fails(function() badShape.render(0,{},format) end,'shape')
local badFrom=Layercake.composition {setup=function(root)
  local value=Layercake.state(false)
  value:set {10,at=0,duration=1}
  root:text {text=value:map(tostring)}
end}
fails(function() badFrom.render(0,{},format) end,'numeric tables')
return Layercake.composition {fps=10,duration_in_frames=40,setup=function(root)
  local count=Layercake.state(10)
  count:set {200,at=0,duration=Layercake.seconds(2),easing='linear'}
  root:rectangle {name='scheduled-native',width=count,height=10}
end}
