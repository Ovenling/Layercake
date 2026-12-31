local M,C=Layercake,Layercake.components
local names={'radar_scope','git_graph'}
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b,message)assert(type(a)=='number' and math.abs(a-b)<.0001,message or 'unexpected numeric property')end
local function reject(scene,fn,message)
 local count=#scene.children;assert(not pcall(fn),message);assert(#scene.children==count,message..' allocated a native root')
end
local function branchBadge(c,index,commitId)
 local lane=c.parts.lanes[index];local badge=lane.badge
 assert(badge and badge.type=='Rectangle','Git branch needs a retained native badge')
 if not commitId then
  near(get(badge,'opacity'),0,'Git badge appeared before its lane had a visible commit')
  near(get(lane.label,'opacity'),0,'Git branch label appeared before its lane had a visible commit')
  return
 end
 local commit=c.parts.by_id[commitId];local opacity=get(commit.dot,'opacity')
 assert(opacity>0,'badge fixture must name a revealed commit')
 near(get(badge,'opacity'),opacity,'Git badge did not follow its visible commit opacity')
 near(get(lane.label,'opacity'),opacity,'Git branch label did not follow its visible commit opacity')
 near(get(badge,'y')+get(badge,'height')/2,get(commit.dot,'y')+get(commit.dot,'height')/2,'Git badge detached from latest visible commit')
 assert(get(badge,'x')+get(badge,'width')+4<=get(commit.label,'x'),'Git badge overlaps commit text')
 near(get(commit.id,'x'),get(commit.label,'x'),'Git commit ID must follow the badge with its label')
 assert(get(lane.label,'x')>=get(badge,'x') and get(lane.label,'x')+get(lane.label,'width')<=get(badge,'x')+get(badge,'width'),'Git branch text leaves its badge')
 local metrics=M.text.measure_text(get(lane.label,'text'),{width=100000,font_size=get(lane.label,'font_size'),
  font_family=get(lane.label,'font_family'),font_weight=get(lane.label,'font_weight'),wrap='none'})
 assert(metrics.width<=get(lane.label,'width')+.01,'Git branch text does not fit the badge')
end
local current,reference,nested,snapshot
local snapshots={}
return (function()
 local demo=M.composition{width=960,height=540,fps=60,duration_in_frames=480,
 inputs={component=M.inputs.enum{choices=names,default='radar_scope'}},setup=function(scene,inputs)
 local name=inputs.component;assert(type(C[name])=='function','missing signal object: '..name)
 local options={x=20,y=20,width=680,height=420,at=0,duration=6}
 local sample
 if name=='radar_scope'then
  options.targets={{id='east',x=.5,y=0,label='EAST',strength=1},{id='north',x=0,y=-.6,label='NORTH',strength=.7}}
  options.start_angle=0;options.sweeps=1;options.echo_decay=2
  sample=function(c)return get(c.parts.sweep,'data')..'/'..get(c.parts.targets[1].blip,'opacity')end
 elseif name=='git_graph'then
  options.lanes={{id='main',label='main'},{id='feature',label='feature'}}
  options.commits={{id='a',lane='main',label='Initial'},{id='b',lane='feature',parents={'a'},label='Feature'},
   {id='c',lane='main',parents={'a'},label='Fix'},{id='d',lane='main',parents={'c','b'},label='Merge'}}
  sample=function(c)local out={};for _,n in ipairs(c.parts.commits)do out[#out+1]=get(n.dot,'opacity');out[#out+1]=get(n.label,'text');out[#out+1]=get(n.label,'x')end
   for _,lane in ipairs(c.parts.lanes)do assert(lane.badge,'Git branch needs a retained native badge');for _,key in ipairs{'x','y','width','height','opacity'}do out[#out+1]=get(lane.badge,key)end;out[#out+1]=get(lane.label,'text')end
   return table.concat(out,'/')end
 end
 snapshot=sample
 current=C[name](scene,options)
 assert(current.root and current.parts and current.layout and current.add and current.set_state,'incomplete signal handle')
 assert(current.parts.content.type=='Clip','signal canvas must clip its content')
 options.x=2000;options.progress=M.state.derived(function(ctx)return math.max(0,math.min(1,ctx.time/6))end)
 reference=C[name](scene,options)
 local before=sample(current);local root=current.root
 for _,patch in ipairs{{progress=0/0},{duration=0},{at=-1},{unsupported=true},{width=700},{font_family=''}, {text_color='not-a-color'}}do
  reject(scene,function()current:set_state(patch)end,'invalid '..name..' patch')
  assert(sample(current)==before and current.root==root,'invalid patch changed visible state')
 end
 for _,bad in ipairs{{progress=math.huge},{duration=0},{opacity=-1},{unsupported=true},{background_color='bad-color'}}do
  reject(scene,function()C[name](scene,bad)end,'invalid '..name..' constructor')
 end
 if name=='radar_scope'then
  assert(current.parts.sweep.type=='Path' and #current.parts.rings==4,'radar needs native sweep and rings')
  current:set_state{progress=.01};assert(get(current.parts.targets[1].blip,'opacity')>.9,'sweep failed to reveal an authored target')
  local fresh=get(current.parts.targets[1].blip,'opacity');current:set_state{progress=.3}
  assert(get(current.parts.targets[1].blip,'opacity')<fresh,'radar echo did not decay')
  for _,bad in ipairs{{targets={{id='a',x=2,y=0}}},{targets={{id='a',x=.9,y=.9}}},
   {targets={{id='a',x=0,y=0},{id='a',x=.1,y=0}}},{targets={{id='a',x=0,y=0,extra=2}}},{sweeps=0}}do
   reject(scene,function()C[name](scene,bad)end,'invalid radar target or sweep')
  end
  reject(scene,function()current:set_state{targets={{id='other',x=0,y=0}}}end,'radar target identities fixed')
  C[name](scene,{x=2000,width=280,height=240,targets={}})
 elseif name=='git_graph'then
  assert(#current.parts.edges==4,'merge graph lost a parent edge')
  local order={}
  for i,node in ipairs(current.parts.content.children)do order[node]=i end
  for _,edge in ipairs(current.parts.edges)do
   for _,commit in ipairs(current.parts.commits)do assert(order[edge]<order[commit.dot] and order[commit.dot]<order[commit.core],'Git edges must render behind commit nodes')end
  end
  for _,lane in ipairs(current.parts.lanes)do
   for _,commit in ipairs(current.parts.commits)do assert(order[lane.line]<order[commit.dot],'Git lane guides must render behind commit nodes')end
  end
  assert(get(current.parts.by_id.a.dot,'y')>get(current.parts.by_id.b.dot,'y') and get(current.parts.by_id.b.dot,'y')>get(current.parts.by_id.d.dot,'y'),'Git history must grow from bottom to top')
  near(get(current.parts.by_id.b.dot,'x')-get(current.parts.by_id.a.dot,'x'),24,'Git default lanes are not compact')
  near(current.layout.lane_spacing,24,'Git lane spacing missing from layout')
  reject(scene,function()current:set_state{lane_spacing=30}end,'Git lane spacing must be fixed')
  local function visibleBranches(progress,main,feature)
   current:set_state{progress=progress};branchBadge(current,1,main);branchBadge(current,2,feature)
  end
  visibleBranches(0,nil,nil)
  visibleBranches(.2,'a',nil)
  visibleBranches(.26,'a','b')
  assert(get(current.parts.by_id.b.dot,'opacity')<1,'partial reveal must exercise a fading branch badge')
  visibleBranches(.5,'a','b')
  visibleBranches(.55,'c','b')
  visibleBranches(.8,'d','b')
  visibleBranches(.26,'a','b')
  visibleBranches(0,nil,nil)
  current:set_state{progress=1};assert(get(current.parts.by_id.d.label,'text')=='Merge','commit labels not preserved')
  near(get(current.parts.by_id.d.dot,'opacity'),1,'final merge not visible')
  branchBadge(current,1,'d');branchBadge(current,2,'b')
  assert(get(current.parts.by_id.a.label,'x')<get(current.parts.by_id.d.label,'x'),'past commit rows still reserve branch badge width')
  for _,bad in ipairs{{lane_spacing=0},{lane_spacing=97},{width=360,lanes={{id='a'},{id='b'},{id='c'},{id='d'},{id='e'}},commits={},lane_spacing=96},{commits={{id='a',lane='main',parents=false}}},{commits={{id='a',lane='main',parents={'missing'}}}},
   {commits={{id='a',lane='main',parents={'b'}},{id='b',lane='main'}}},
   {commits={{id='a',lane='main'},{id='b',lane='main',parents={'a','a'}}}},
   {commits={{id='a',lane='missing'}}},{commits={{id='a',lane='main',parants={}}}}}do
   reject(scene,function()C[name](scene,bad)end,'invalid Git DAG')
  end
  reject(scene,function()current:set_state{commits={{id='a',lane='main'}}}end,'commit identities fixed')
  local empty=C[name](scene,{x=2000,width=360,height=260,commits={},lanes={{id='main'}},progress=1})
  branchBadge(empty,1,nil)
  local unused=C[name](scene,{x=2000,width=360,height=260,commits={{id='one',lane='a',label='Only commit'}},progress=1,lanes={
   {id='a',label='MMMMMMMMMM'},{id='b',label='MMMMMMMMMM'},{id='c',label='MMMMMMMMMM'},
   {id='d',label='MMMMMMMMMM'},{id='e',label='MMMMMMMMMM'}}})
  branchBadge(unused,1,'one');for i=2,5 do branchBadge(unused,i,nil)end
  local authored={}
  for i=1,16 do authored[i]={id='c'..i,lane=({'a','b','c','d','e'})[(i-1)%5+1],label='Commit '..i,parents=i>1 and {'c'..(i-1)} or {}}end
  local packed=C[name](scene,{x=2000,width=360,height=460,commits=authored,lanes={
   {id='a',label='Long main branch'},{id='b',label='Long feature branch'},{id='c',label='Long release branch'},
   {id='d',label='Long review branch'},{id='e',label='Long test branch'}},progress=1})
  for i,head in ipairs{'c16','c12','c13','c14','c15'}do branchBadge(packed,i,head)end
  for i=1,16 do
   local node=packed.parts.commits[i]
   assert(get(node.label,'x')>get(packed.parts.commits[5].dot,'x')+get(packed.parts.commits[5].dot,'width'),'dense Git labels collide with lanes')
   if i>1 then
    local previous=packed.parts.commits[i-1].label
    assert(get(node.label,'y')+get(node.label,'height')<=get(previous,'y'),'dense Git commit labels overlap')
   end
  end
  local spaced=C[name](scene,{x=2000,lane_spacing=40,progress=1})
  near(get(spaced.parts.by_id.b2d3f4.dot,'x')-get(spaced.parts.by_id.a1c2e3.dot,'x'),40,'authored Git lane spacing ignored')
  for i=1,5 do
   local badge=packed.parts.lanes[i].badge
   for j=i+1,5 do
    local other=packed.parts.lanes[j].badge
    assert(get(badge,'y')+get(badge,'height')<=get(other,'y') or get(other,'y')+get(other,'height')<=get(badge,'y'),'dense Git branch badges overlap')
   end
  end
 end
 current:set_state{progress=M.state.derived(function(ctx)return math.max(0,math.min(1,ctx.time/6))end)}
 options.progress=nil
 scene:sequence{start=1,duration=7,setup=function(child)nested=C[name](child,options)end}
 end}
 local render=demo.render
 function demo.render(frame,inputs,format)
  local tree=render(frame,inputs,format)
  local value=snapshot(current)
  assert(value==snapshot(reference),'explicit progress and time disagree')
  if snapshots[frame]then assert(value==snapshots[frame],'reverse seek changed signal state')else snapshots[frame]=value end
  if frame>=60 and snapshots[frame-60]then assert(snapshot(nested)==snapshots[frame-60],'nested signal clock differs')end
  return tree
 end
 return demo
end)()
