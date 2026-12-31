local M=Layercake
local demo=M.composition{setup=function(scene)
  local holder=scene.add:group{}
  local opacity=M.state(0);opacity:set{1,at=M.seconds(1),duration=M.seconds(1),easing='linear'}
  for _,kind in ipairs{'bullet_list','numbered_steps'} do
    local list=holder.add[kind](holder.add,{items={'First','Second'},gap=20})
    list.parts.items[2]:set{opacity=opacity}
    list.parts.items[2]:set{x=32+opacity*20,y=-2+opacity*15}
    list.parts.markers[2]:set{name=kind..'-marker'}
  end
end}
local format={width=640,height=480,fps=60,durationInFrames=240}
local function find(tree,name)
  if tree.props and tree.props['layer-id']==name then return tree.props end
  for _,child in ipairs(tree.children or {}) do local value=find(child,name);if value then return value end end
end
for _,f in ipairs{150,0,60,90,120,90,0} do
 local sample=demo.render(f,{},format)
 for _,kind in ipairs{'bullet_list','numbered_steps'} do
  assert(math.abs(find(sample,kind..'-marker').opacity-math.max(0,math.min(1,(f-60)/60)))<1e-6,'list marker does not follow rendered text opacity')
  local p=math.max(0,math.min(1,(f-60)/60))
  assert(math.abs(find(sample,kind..'-marker').x-p*20)<1e-6,'list marker does not follow text x')
  assert(math.abs(find(sample,kind..'-marker').y-(-2+p*15))<1e-6,'list marker does not follow text y')
 end
end
return demo
