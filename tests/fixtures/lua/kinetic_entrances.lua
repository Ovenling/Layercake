local M=Layercake
local function find(n,id)
  if n.props and n.props['layer-id']==id then return n.props end
  for _,child in ipairs(n.children or {}) do local p=find(child,id);if p then return p end end
end
local function near(a,b) assert(type(a)=='number' and math.abs(a-b)<1e-5,tostring(a)..' ~= '..tostring(b)) end
local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=660,setup=function(scene)
  assert(type(M.text_entrance.stretch_snap)=='function','missing stretch_snap style')
  assert(type(M.text_entrance.type_rush)=='function','missing type_rush style')
  for _,case in ipairs{
    {'stretch_snap',{stretch=.5}}, {'stretch_snap',{stretch=7}}, {'stretch_snap',{overshoot=.6}},
    {'type_rush',{depth=0}}, {'type_rush',{depth=13}}, {'type_rush',{blur=65}},
    {'type_rush',{blur=0/0}}, {'type_rush',{overshoot=-1}},
  } do assert(not pcall(M.text_entrance[case[1]],case[2]),'invalid kinetic style accepted') end
  for _,style in ipairs{'stretch_snap','type_rush'} do
    local before=#scene.children
    assert(not pcall(scene.text_entrance,scene,{text='One two three',duration=.1,stagger=.1,style=M.text_entrance[style]{}}),'impossible stagger accepted')
    assert(#scene.children==before,'invalid text timing leaked geometry')
    for _,mode in ipairs{'opposite','reverse'} do
      local c=scene:text_entrance{text='One é\nthree',font_family='DejaVu Sans',font_size=60,width=600,
        style=M.text_entrance[style]{},start=.5,duration=1,stagger=.1,exit_at=2,exit_duration=.5,exit_mode=mode}
      assert(#c.parts.words==3,'shaped word topology changed')
      for i,n in ipairs(c.parts.words) do n:set{layer_id=style..'-'..mode..'-'..i} end
    end
  end
end}
local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format);local time=frame/(format.fps or 60)
  for _,style in ipairs{'stretch_snap','type_rush'} do
    for _,mode in ipairs{'opposite','reverse'} do
      for i=1,3 do
        local p=assert(find(tree,style..'-'..mode..'-'..i))
        for _,key in ipairs{'scale-x','scale-y','scale','blur','opacity','y'} do
          if p[key]~=nil then assert(p[key]==p[key] and math.abs(p[key])<1e6,'nonfinite kinetic geometry') end
        end
        if time<=.5 or time>=2.5 then near(p.opacity,0) end
        if time>=1.5 and time<2 then
          near(p.opacity,1);near(p['scale-x'] or p.scale or 1,1);near(p['scale-y'] or p.scale or 1,1);near(p.blur or 0,0)
        end
      end
    end
    if time==1 then assert(find(tree,style..'-opposite-1').opacity>0,'entrance stayed invisible') end
  end
  if time==2.25 then
    local out,back=find(tree,'type_rush-opposite-1'),find(tree,'type_rush-reverse-1')
    assert((out.scale or out['scale-x'])>1 and (back.scale or back['scale-x'])<1,'type rush must pass the camera on default exit and retreat on reverse')
  end
  return tree
end
return demo
