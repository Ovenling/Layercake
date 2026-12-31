local M=Layercake
local names={'mechanical_odometer'}
for _,name in ipairs(names)do assert(type(M.components[name])=='function','missing workshop constructor '..name)end
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b,msg)assert(math.abs(a-b)<1e-5,msg..': '..tostring(a)..' ~= '..tostring(b))end
local function reject(scene,name,options)
 local before=#scene.children;assert(not pcall(function()M.components[name](scene,options)end),'accepted invalid '..name)
 assert(#scene.children==before,'invalid constructor attached root')
end
local selected,reference,nested
local demo=M.composition{width=640,height=400,fps=60,duration_in_frames=480,
 inputs={component=M.inputs.enum{choices=names,default=names[1]}},setup=function(scene,inputs)
 for _,name in ipairs(names)do
  for _,bad in ipairs{{mystery=1},{duration=0},{progress=2},{at=-1},{color='invalid'},{width=5},{font_size=5},{opacity=2}}do reject(scene,name,bad)end
  M.components[name](scene,{x=10000,duration=.001})
  local c=M.components[name](scene,{x=10000})
  assert(c.root and c.parts and c.layout and c.add and c.set_state)
  c:set_state{x=11000,opacity=.4}
  assert(not pcall(function()c:set_state{x=10,duration=-1}end));near(get(c.root,'x'),11000,'atomic placement')
  near(get(c.root,'opacity'),.4,'atomic opacity')
 end
 for _,name in ipairs{'mechanical_odometer'}do
  local roots=#scene.children
  local ok,large=pcall(function()return M.components[name](scene,{x=10000,width=4096,height=4096})end)
  assert(ok,name..' supported maximum canvas failed; attached '..(#scene.children-roots)..' roots: '..tostring(large))
  assert(#scene.children==roots+1,name..' maximum canvas must attach exactly one root')
  for _,d in ipairs(large.parts.drums)do for _,glyph in ipairs(d.glyphs)do
   local size=get(glyph,'font_size');assert(size>128 and size<=512,name..' responsive drum text outside native range')
  end end
  reject(scene,name,{width=4096,height=4096,font_size=513})
 end
 M.components.mechanical_odometer(scene,{x=10000,digits=1})
 M.components.mechanical_odometer(scene,{x=10000,width=280,height=160,digits=8,fractional_digits=3})
 reject(scene,'mechanical_odometer',{digits=2,to=100})
 reject(scene,'mechanical_odometer',{digits=3,fractional_digits=3})
 local odo=M.components.mechanical_odometer(scene,{x=10000,digits=4,from=99,to=100,progress=.5})
 assert(get(odo.parts.drums[2].glyphs[2],'text')=='0','hundreds carry old digit')
 assert(get(odo.parts.drums[2].glyphs[3],'text')=='1','hundreds carry next digit')
 for i=2,4 do near(get(odo.parts.drums[i].glyphs[2],'y'),-odo.layout.height*.43*.5,'propagated carry')end
 odo:set_state{from=100,to=99};near(get(odo.parts.drums[2].glyphs[2],'y'),-odo.layout.height*.43*.5,'decreasing carry')
 odo:set_state{progress=0};assert(get(odo.parts.readout,'text')=='100','decreasing initial reading')
 odo:set_state{progress=1};assert(get(odo.parts.readout,'text')=='99','decreasing final reading')
 local fraction=M.components.mechanical_odometer(scene,{x=10000,digits=4,fractional_digits=2,from=9.99,to=10,progress=.5})
 assert(get(fraction.parts.readout,'text')=='9.99' or get(fraction.parts.readout,'text')=='10.00')
 near(get(fraction.parts.drums[1].glyphs[2],'y'),-fraction.layout.height*.43*.5,'fractional boundary carry')
 assert(not pcall(function()fraction:set_state{digits=5,to=999}end))
 local carry=M.components.mechanical_odometer(scene,{x=10000,digits=3,from=99,to=100,leading_zeros=false,progress=.5})
 near(get(carry.parts.drums[1].root,'opacity'),1,'incoming significant drum hidden')
 carry:set_state{from=100,to=99};near(get(carry.parts.drums[1].root,'opacity'),1,'descending significant drum hidden')
 carry:set_state{progress=1};near(get(carry.parts.drums[1].root,'opacity'),0,'settled leading zero visible')
 carry:set_state{progress=.5};near(get(carry.parts.drums[1].root,'opacity'),1,'reverse significant carry hidden')
 assert(not pcall(function()carry:set_state{progress=.7,to=1000}end));near(get(carry.parts.drums[1].root,'opacity'),1,'carry atomic rollback')
 selected=scene.add[inputs.component](scene.add,{width=640,height=400,duration=6.5})
 reference=M.components[inputs.component](scene,{x=10000,at=1.5,duration=2})
 scene:sequence{start=1,duration=4,setup=function(seq)nested=M.components[inputs.component](seq,{x=10000,at=.5,duration=2})end}
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local result=render(frame,inputs,composition)
 -- The engine tests also sample retained topology and reverse seeks.
 assert(selected and reference and nested)
 if frame>=60 and frame<300 then
  for i,d in ipairs(reference.parts.drums)do
   assert(get(d.glyphs[2],'text')==get(nested.parts.drums[i].glyphs[2],'text'),'nested digit clock')
   near(get(d.glyphs[2],'y'),get(nested.parts.drums[i].glyphs[2],'y'),'nested drum clock '..frame)
  end
 end
 return result
end
return demo
