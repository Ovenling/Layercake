local M,C=Layercake,Layercake.components
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b,label)assert(math.abs(a-b)<1e-5,(label or 'geometry differs')..': '..tostring(a)..'/'..tostring(b))end
local function reject(scene,fn)
 local n=#scene.children;assert(not pcall(fn),'invalid fuse input accepted');assert(#scene.children==n,'invalid fuse allocated nodes')
end
local live,reference,nested,boundary,boundaryProgress,boundaryNested,boundaryNestedProgress,largeClock,largeClockNested
local function pose(c)return{get(c.parts.ember,'x'),get(c.parts.ember,'y'),get(c.parts.rope,'trim_start'),get(c.parts.flames[1],'opacity')}end
local function equal(a,b)for i,v in ipairs(a)do near(v,b[i],'fuse clock mismatch')end end
local function boundaryPose(c)return{get(c.parts.flames[1],'opacity'),get(c.parts.burst_ring,'opacity'),get(c.parts.rope,'trim_start'),get(c.parts.burst_ring,'width')}end
local snapshots={}
local demo=M.composition{width=704,height=464,fps=60,duration_in_frames=480,setup=function(scene)
 assert(type(C.burning_fuse)=='function','missing burning_fuse')
 for _,size in ipairs{2223,4096}do
  local roots=#scene.children
  local ok,large=pcall(function()return C.burning_fuse(scene,{x=10000,width=size,height=size,spark_count=0})end)
  assert(ok,'supported large fuse failed: '..tostring(large))
  assert(#scene.children==roots+1,'large fuse must attach exactly one root')
  near(get(large.parts.rope,'stroke_width'),40,'large default rope thickness must cap')
 end
 local shortBurst=C.burning_fuse(scene,{x=10000,at=8192.1,duration=1,burn_duration=.2,
  burst_duration=1e-11,progress=.20000000001,spark_count=0})
 assert(get(shortBurst.parts.burst_ring,'opacity')==0,'nearby burn boundary swallowed the exact short-burst endpoint')
 local path=M.path():move_to(40,140):line_to(600,140)
 local c=C.burning_fuse(scene,{x=10000,width=640,height=360,path=path,at=0,duration=6,burn_duration=4,burst_duration=2,progress=.5,spark_count=8})
 near(c.layout.path_length,560);near(get(c.parts.rope,'trim_start'),.75)
 near(get(c.parts.ember,'x')+get(c.parts.ember,'width')/2,460,'ember follows path distance')
 near(get(c.parts.ember,'y')+get(c.parts.ember,'height')/2,140,'ember stays on authored path')
 assert(#c.parts.sparks==8,'configured spark population ignored')
 path:line_to(10000,10000);c:set_state{progress=.25};near(c.layout.path_length,560,'authored path must be copied')
 near(get(c.parts.ember,'x')+get(c.parts.ember,'width')/2,250,'mutating caller path changed the fuse')
 local before=pose(c)
 reject(scene,function()c:set_state{progress=.2,rope_color='not-a-color'}end);equal(before,pose(c))
 for _,bad in ipairs{{spark_count=97},{thickness=0},{path='invalid path'},{path=M.path()},
  {duration=1,burn_duration=2},{duration=1,burn_duration=.8,burst_duration=.5},
  {intensity=0/0},{seed=-1},{burst_size=-1},{unknown=true}}do reject(scene,function()C.burning_fuse(scene,bad)end)end
 reject(scene,function()c:set_state{spark_count=12}end)
 c:set_state{progress=2/3};near(get(c.parts.rope,'opacity'),0,'fuse remains at the endpoint')
 assert(get(c.parts.burst_ring,'opacity')>0,'completion needs an ignition burst')
 c:set_state{progress=1};near(get(c.parts.burst_ring,'opacity'),0,'burst must fade at duration end')
 near(get(c.parts.flames[1],'opacity'),0,'flame must extinguish')
 for _,spark in ipairs(c.parts.sparks)do near(get(spark.core,'opacity'),0,'sparks must finish')end
 local minimum=C.burning_fuse(scene,{x=10000,width=280,height=180,spark_count=0,intensity=0,burst_size=0,progress=.4})
 assert(#minimum.parts.sparks==0,'zero sparks must be supported')
 near(get(minimum.parts.flames[1],'opacity'),0,'zero intensity must hide flame')
 local noBurst=C.burning_fuse(scene,{x=10000,duration=.001,burn_duration=.001,progress=1})
 near(get(noBurst.parts.burst_ring,'opacity'),0,'zero burst duration must be supported')
 for _,spark in ipairs(noBurst.parts.sparks)do near(get(spark.core,'opacity'),0,'short fuse must end all sparks')end
 local explicitZero=C.burning_fuse(scene,{x=10000,duration=2,burn_duration=1,burst_duration=0,progress=.5})
 near(get(explicitZero.parts.burst_ring,'opacity'),0,'explicit zero burst must stay hidden')
 live=C.burning_fuse(scene,{x=32,y=32,width=640,height=400,at=.5,duration=6})
 reference=C.burning_fuse(scene,{x=10000,width=640,height=400,at=.5,duration=6,
  progress=M.state.derived(function(ctx)return math.max(0,math.min(1,(ctx.time-.5)/6))end)})
 scene:sequence{start=1,duration=7,setup=function(stage)nested=C.burning_fuse(stage,{x=10000,width=640,height=400,at=.5,duration=6})end}
 local function boundaryFuse(parent,progress)
  return C.burning_fuse(parent,{x=10000,at=.1,duration=1,burn_duration=.2,burst_duration=.4,spark_count=0,progress=progress})
 end
 boundary=boundaryFuse(scene)
 local function frameProgress(ctx)return math.max(0,math.min(1,(math.floor(ctx.time*60+.5)-6)/60))end
 boundaryProgress=boundaryFuse(scene,M.state.derived(frameProgress))
 scene:sequence{start=.1,duration=2,setup=function(stage)
  boundaryNested=boundaryFuse(stage)
  boundaryNestedProgress=boundaryFuse(stage,M.state.derived(frameProgress))
 end}
 largeClock=C.burning_fuse(scene,{x=10000,at=8192.1,duration=1,burn_duration=.2,burst_duration=.4,spark_count=0})
 scene:sequence{start=8192,duration=2,setup=function(stage)largeClockNested=boundaryFuse(stage)end}
end}
local render=demo.render
function demo.render(frame,...)
 local result=render(frame,...);local current=pose(live)
 if frame>30 then equal(current,pose(reference))end
 if snapshots[frame]then equal(current,snapshots[frame])else snapshots[frame]=current end
 if frame>=60 and snapshots[frame-60]then equal(pose(nested),snapshots[frame-60])end
 if frame==17 or frame==23 then
  local c=frame==17 and boundary or boundaryNested
  assert(get(c.parts.flames[1],'opacity')>0,'fuse extinguished before burn boundary')
  near(get(c.parts.burst_ring,'opacity'),0,'fuse burst started early')
 elseif frame==18 or frame==24 then
  local c=frame==18 and boundary or boundaryNested
  near(get(c.parts.flames[1],'opacity'),0,'exact burn boundary kept flame')
  near(get(c.parts.burst_ring,'opacity'),.6,'exact burn boundary missed burst')
  equal(boundaryPose(c),boundaryPose(frame==18 and boundaryProgress or boundaryNestedProgress))
 elseif frame==41 or frame==47 then
  assert(get((frame==41 and boundary or boundaryNested).parts.burst_ring,'opacity')>0,'burst ended before its boundary')
 elseif frame==42 or frame==48 then
  local c=frame==42 and boundary or boundaryNested
  assert(get(c.parts.burst_ring,'opacity')==0,'exact burst endpoint must extinguish')
  equal(boundaryPose(c),boundaryPose(frame==42 and boundaryProgress or boundaryNestedProgress))
 end
 if frame==491537 or frame==491538 or frame==491561 or frame==491562 then
  for _,c in ipairs{largeClock,largeClockNested}do
   if frame==491537 then
    assert(get(c.parts.flames[1],'opacity')>0,'large-clock flame ended early')
    assert(get(c.parts.burst_ring,'opacity')==0,'large-clock burst started early')
   elseif frame==491538 then
    assert(get(c.parts.flames[1],'opacity')==0,'large-clock exact burn endpoint kept flame')
    near(get(c.parts.burst_ring,'opacity'),.6,'large-clock exact burn endpoint missed burst')
   elseif frame==491561 then assert(get(c.parts.burst_ring,'opacity')>0,'large-clock burst ended early')
   else assert(get(c.parts.burst_ring,'opacity')==0,'large-clock exact burst endpoint remained visible')end
  end
  equal(boundaryPose(largeClock),boundaryPose(largeClockNested))
 end
 return result
end
return demo
