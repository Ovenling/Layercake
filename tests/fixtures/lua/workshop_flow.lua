local M,C=Layercake,Layercake.components
local live,explicit,nested
local snapshots={}
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b)assert(math.abs(a-b)<.001,tostring(a)..' differs from '..tostring(b))end
local function snap(c)
 local out={}
 for _,n in ipairs(c.parts.marks)do
  out[#out+1]=tostring(get(n,'data'));out[#out+1]=tostring(get(n,'opacity'))
 end
 return table.concat(out,'|')
end
local function reject(scene,options)
 local before=#scene.children
 assert(not pcall(function()C.tally_marks(scene,options)end),'accepted invalid tally input')
 assert(#scene.children==before,'invalid construction attached nodes')
end
local demo=M.composition{width=704,height=464,fps=60,duration_in_frames=480,
 inputs={component=M.inputs.enum{choices={'tally_marks'},default='tally_marks'}},setup=function(scene)
 for _,bad in ipairs{{count=-1},{count=101},{capacity=0},{capacity=100,columns=10,width=240,height=180},
  {stroke_width=500},{columns=9},{duration=0},{progress=2},{at=-1},{font_size=5},{opacity=2},
  {mark_color='invalid'},{show_label='yes'},{unknown=true}}do reject(scene,bad)end
 local roots=#scene.children
 local large=C.tally_marks(scene,{x=10000,width=4096,height=4096,capacity=100,columns=10,count=100,progress=1})
 assert(#scene.children==roots+1 and #large.parts.marks==100,'maximum tally canvas must retain all marks under one root')
 for _,mark in ipairs(large.parts.marks)do near(get(mark,'opacity'),1)end
 C.tally_marks(scene,{x=10000,width=240,height=180,capacity=20,columns=2,count=17})
 live=C.tally_marks(scene,{x=32,y=32,at=.5,duration=5.5})
 explicit=C.tally_marks(scene,{x=10000,at=.5,duration=5.5,progress=0})
 local old=snap(explicit)
 for _,patch in ipairs{{x=5,progress=2},{x=5,duration=0},{x=5,nonsense=true},{x=5,width=700},
  {x=5,capacity=50},{x=5,columns=2},{x=5,mark_color='invalid'}}do
  assert(not pcall(function()explicit:set_state(patch)end))
  near(get(explicit.root,'x'),10000);assert(old==snap(explicit),'invalid patch published')
 end
 explicit:set_state{count=5,progress=.9};near(get(explicit.parts.marks[5],'opacity'),1)
 local data=get(explicit.parts.marks[5],'data');local nums={}
 for number in data:gmatch('[-%d%.e]+')do nums[#nums+1]=tonumber(number)end
 assert(nums[3]>nums[1] and nums[4]<nums[2],'fifth stroke must cross first four')
 local halfLength=math.sqrt((nums[3]-nums[1])^2+(nums[4]-nums[2])^2)
 explicit:set_state{progress=1};local full={}
 for number in get(explicit.parts.marks[5],'data'):gmatch('[-%d%.e]+')do full[#full+1]=tonumber(number)end
 near(halfLength*2,math.sqrt((full[3]-full[1])^2+(full[4]-full[2])^2))
 explicit:set_state{progress=0};for _,n in ipairs(explicit.parts.marks)do near(get(n,'opacity'),0)end
 explicit:set_state{count=0,progress=1};for _,n in ipairs(explicit.parts.marks)do near(get(n,'opacity'),0)end
 explicit:set_state{count=7,progress=1}
 for i,n in ipairs(explicit.parts.marks)do near(get(n,'opacity'),i<=7 and 1 or 0)end
 assert(get(explicit.parts.label,'text')=='TALLY  7 / 7','completed tally readout differs')
 explicit:set_state{count=40,progress=1};near(get(explicit.parts.marks[40],'opacity'),1)
 explicit:set_state{progress=.73};local once=snap(explicit)
 explicit:set_state{progress=.2};explicit:set_state{progress=.73};assert(once==snap(explicit),'reverse seek differed')
 scene:sequence{start=1,duration=7,setup=function(n)nested=C.tally_marks(n,{x=10000,at=.5,duration=5.5})end}
 end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition);local current=snap(live)
 if snapshots[frame]then assert(snapshots[frame]==current,'repeated frame changed state')else snapshots[frame]=current end
 if frame>=60 and snapshots[frame-60]then assert(snap(nested)==snapshots[frame-60],'nested local clock differs')end
 return tree
end
return demo
