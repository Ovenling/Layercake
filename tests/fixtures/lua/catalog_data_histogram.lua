local M,C=Layercake,Layercake.components
local format={fps=60,width=640,height=480,durationInFrames=240}
local function close(actual,expected,message)
  assert(math.abs(actual-expected)<1e-7,message..': '..tostring(actual)..' ~= '..expected)
end
local function nodes(tree,out)
  out=out or {}
  if tree.props and tree.props['layer-id'] then out[tree.props['layer-id']]=tree.props end
  for _,child in ipairs(tree.children or {}) do nodes(child,out) end
  return out
end
local function mark(n,name) n:set{name=name} end
local demo=M.composition{setup=function(scene)
  local histogram=C.histogram(scene,{width=300,height=200,bins={0,1,2},samples={.25,.5,1.25},max_count=2,
    reveal_start=1,reveal_duration=1,reveal_stagger=.5})
  mark(histogram.parts.bars[1],'first');mark(histogram.parts.bars[2],'second')
  mark(histogram.parts.values[1],'first-value');mark(histogram.parts.values[2],'second-value')
  local instant=C.histogram(scene,{x=400,width=300,height=200,bins={0,1,2},samples={.25,.5,1.25},max_count=2,animate=false})
  mark(instant.parts.bars[1],'instant')
  local defaults=C.histogram(scene,{x=800,width=300,height=200,bins={0,1},samples={.25}})
  mark(defaults.parts.bars[1],'default')
  local weight=M.state(0);weight:set{2,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
  local changed=C.histogram(scene,{x=1200,width=300,height=200,bins={0,1},samples={{value=.25,weight=weight}},max_count=2,
    reveal_start=0,reveal_duration=1,reveal_stagger=0})
  mark(changed.parts.bars[1],'changing')
  local zero=C.histogram(scene,{x=1600,width=300,height=200,bins={0,1},samples={.25},reveal_start=1,reveal_duration=0})
  mark(zero.parts.bars[1],'zero-duration')
  scene:sequence{start=1,duration=3,setup=function(seq)
    local scoped=C.histogram(seq,{width=300,height=200,bins={0,1},samples={.25},reveal_start=.5,reveal_duration=1,reveal_stagger=0})
    mark(scoped.parts.bars[1],'scoped')
  end}
end}
local expected={
  [0]={0,0},[30]={0,0},[60]={0,0},[75]={20.625,0},[90]={66,0},[120]={132,33},[150]={132,66},[239]={132,66},
}
for _,frame in ipairs{239,0,30,60,75,90,120,150,90,0,120} do
  local sample=nodes(demo.render(frame,{},format));local want=expected[frame]
  close(sample.first.height,want[1],'first histogram reveal');close(sample.second.height,want[2],'staggered histogram reveal')
  close(sample.first.y,160-want[1],'histogram must grow up from its baseline')
  close(sample.instant.height,132,'animate=false must show current counts immediately')
  if frame==0 then close(sample.default.height,0,'histogram default reveal must begin collapsed') end
  if frame==30 then close(sample.changing.height,16.5,'reveal must multiply the currently sampled weighted count') end
  if frame==60 then close(sample.changing.height,66,'changing count at reveal finish') end
  close(sample['zero-duration'].height,frame<60 and 0 or 132,'zero-duration reveal boundary')
  close(sample['first-value'].opacity,frame<=60 and 0 or frame==75 and .15625 or frame==90 and .5 or 1,'value label reveal')
  if frame==120 then close(sample.scoped.height,66,'histogram reveal must use sequence-local time') end
end
for _,row in ipairs{{0,0},{9,20.625},{18,66},{36,132},{9,20.625}} do
  close(nodes(demo.render(row[1],{},format)).default.height,row[2],'default reveal duration and smoothstep easing')
end
local invalid=M.composition{setup=function(scene)
  local histogram=C.histogram(scene,{samples={.25},bins={0,1}})
  for _,patch in ipairs{{reveal_start=-1},{reveal_duration=-1},{reveal_stagger=-1},{reveal_duration=0/0}} do
    assert(not pcall(function() histogram:set_state(patch) end),'invalid histogram timing must roll back')
  end
end}
invalid.render(0,{},format)
return demo
