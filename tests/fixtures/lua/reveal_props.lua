local M=Layercake
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local control,nested,calls
local demo=M.composition{width=640,height=420,fps=60,duration_in_frames=600,setup=function(scene)
 control=scene.add:paper_shredder{x=10000,at=0,duration=4}
 local before=#scene.children
 for _,bad in ipairs{{width=100},{height=100},{duration=0},{at=-1},{progress=2},{progress=0/0},
  {opacity=2},{content=false},{paper_color='invalid-color'},{unknown_option=true},
  {strips=0},{strips=33},{strips=4.5},{seed=0/0}}do
  assert(not pcall(function()scene.add:paper_shredder(bad)end))
  assert(#scene.children==before,'invalid input allocated nodes')
 end
 assert(not pcall(function()control:set_state{progress=.7,paper_color='invalid-color'}end))
 assert(not pcall(function()control:set_state{strips=3}end))
 assert(not pcall(function()control:set_state{unknown_option=true}end))
 calls=0
 local custom=scene.add:paper_shredder{x=10000,content=function(parent,w,h)
  calls=calls+1;assert(w>0 and h>0)
  parent:rectangle{width=w,height=h,fill='#ff0000'}
  parent.add:number_display{value=42,width=w,height=h}
 end}
 assert(custom.parts and custom.add and calls==17)
 local saved=scene:sequence{start=5,duration=5}:group{}
 nested=M.components.paper_shredder(saved,{x=10000,at=0,duration=4})
end}
local render=demo.render
function demo.render(frame,inputs,format)
 local tree=render(frame,inputs,format)
 assert(calls==17,'content callback ran during seeking')
 local p=math.min(1,frame/240)
 if p==0 then near(get(control.parts.paper,'opacity'),1)end
 if p>=.6 then near(get(control.parts.paper,'opacity'),0)end
 if p==1 then for _,strip in ipairs(control.parts.strips)do
  assert(get(strip.root,'y')>control.layout.height,'strip did not fall clear')
 end end
 if frame==300 then near(get(nested.parts.paper,'opacity'),1)end
 if frame==479 then near(get(nested.parts.paper,'opacity'),0)end
 return tree
end
return demo
