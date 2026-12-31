local function fails(fn,message)
  local ok,err=pcall(fn)
  assert(not ok and tostring(err):find(message,1,true),tostring(err))
end
local function close(a,b) assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b)) end
local function nodes(tree,out)
  out=out or {}
  if tree.props and tree.props['layer-id'] then out[tree.props['layer-id']]=tree.props end
  for _,child in ipairs(tree.children or {}) do nodes(child,out) end
  return out
end
fails(function() Layercake.state(0) end,'use Layercake.state.global')
fails(function() Layercake.state.time() end,'use Layercake.state.global')
local shared=Layercake.state.global(10)
local first
local edit=Layercake.edit {
  fps=4,
  scenes={
    {name='A',duration=1,build=function(scene)
      first=Layercake.state(0)
      local time=Layercake.state.time()
      for i=1,4 do
        local cue=scene:cue {at=Layercake.seconds((i-1)/4)}
        first:set {i,cue=cue}
        shared:set {10+i,cue=cue}
      end
      scene:rectangle {name='a',width=first,height=10,x=time,y=shared}
      scene:sequence {start=.25,duration=.5,setup=function(child)
        child:rectangle {name='child',width=first,height=10,x=time,y=Layercake.state.time()}
      end}
    end},
    {name='B',duration=1,build=function(scene)
      fails(function() first() end,'another scene')
      fails(function() first:set {4,at=0} end,'another scene')
      local count=Layercake.state(0)
      assert(Layercake.state.time()()==0)
      for i=1,4 do
        local cue=scene:cue {at=Layercake.seconds((i-1)/4)}
        count:set {i,cue=cue}
        shared:set {14+i,cue=cue}
      end
      scene:rectangle {name='b',width=count,height=10,x=Layercake.state.time(),y=shared}
    end},
  },
}
local format={fps=4,width=64,height=64,durationInFrames=8}
-- Globals use composition time; locals retain scene time. No fractional writes.
for _,frame in ipairs{7,0,1,3,5,7,5,5,0,2,2.5,3,6.5,4,7} do
  local result=nodes(edit.render(frame,{},format))
  if frame<4 then
    assert(result.a.width==math.floor(frame)+1)
    close(result.a.x,frame/4)
    assert(result.a.y==11+math.floor(frame))
    if frame>=1 and frame<3 then
      close(result.child.x,frame/4)
      close(result.child.y,frame/4-.25)
      assert(result.child.width==result.a.width)
    end
  else
    assert(result.b.width==math.floor(frame)-3)
    close(result.b.x,frame/4-1)
    assert(result.b.y==11+math.floor(frame))
  end
end
local plain=Layercake.composition {setup=function(root)
  assert(Layercake.state.time()()==0) -- A cold late seek still builds at zero.
  local count=Layercake.state(0)
  count:set {5,at=0}
  count:set {9,at=Layercake.seconds(.75)}
  local initial={x=1}
  local record=Layercake.state(initial)
  local target={x=2}
  record:set {target,at=Layercake.seconds(.75)}
  initial.x=99;target.x=99 -- Construction and scheduled values are copied.
  root:rectangle {name='root',width=count,height=10,x=record.x}
  root:sequence {start=.25,duration=1,setup=function(child)
    child:rectangle {name='plain-child',width=count,height=10,x=Layercake.state.progress()}
  end}
end}
for _,frame in ipairs{4,0,4,2,2,0,4} do
  local result=nodes(plain.render(frame,{},format))
  assert(result.root.width==(frame>=3 and 9 or 5))
  assert(result.root.x==(frame>=3 and 2 or 1))
  if frame>=1 then
    assert(result['plain-child'].width==result.root.width)
    close(result['plain-child'].x,(frame-1)/4)
  end
end
-- Constants and globals first read in a callback never force frame replay.
local late=Layercake.state.global(42)
local calls=0
local lateComposition=Layercake.composition {setup=function(root)
  local constant=Layercake.state(12)
  local box=root:rectangle {name='late',width=constant,height=10}
  return function() calls=calls+1;box:set {width=late()+constant()} end
end}
for _,frame in ipairs{7199,3500,0,3500,3500,2.5} do
  local before=calls
  assert(nodes(lateComposition.render(frame,{},format)).late.width==54)
  assert(calls==before+1,'constant/global state replayed callbacks')
end
local failOnce=true
local recovering=Layercake.composition {setup=function(root)
  local count=Layercake.state(0)
  count:set {100,at=0,duration=Layercake.seconds(2),easing='linear'}
  root:rectangle {name='recovery',width=count,height=10}
  return function(ctx)
    if ctx.frame==2 and failOnce then failOnce=false;error('deliberate interruption') end
    fails(function() count:set {1,at=0} end,'during scene setup')
    fails(function() Layercake.state(0) end,'created during setup')
  end
end}
fails(function() recovering.render(2,{},format) end,'deliberate interruption')
close(nodes(recovering.render(4,{},format)).recovery.width,50)
close(nodes(recovering.render(2,{},format)).recovery.width,25)
local other=Layercake.composition {setup=function(root)
  root:rectangle {width=shared,height=10}
end}
fails(function() other.render(0,{},format) end,'another composition')
return Layercake.composition {duration_in_frames=1,setup=function(root)
  root:text {text='scene ownership and direct seeking passed'}
end}
