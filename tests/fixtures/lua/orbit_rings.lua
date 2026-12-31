local M=Layercake --[[@as Layercake.FixtureApi]]
local function find(n,id)
  if n.props and n.props['layer-id']==id then return n.props end
  for _,c in ipairs(n.children or {})do local p=find(c,id);if p then return p end end
end
local function near(a,b)assert(type(a)=='number' and math.abs(a-b)<1e-5,tostring(a)..' ~= '..tostring(b))end
local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=660,setup=function(scene)
  assert(type(M.components.orbit_rings)=='function','missing orbit_rings')
  for _,case in ipairs{{scene,'direct',{}},{scene:sequence{start=2,duration=9}:group{},'saved',{}},
    {scene,'counter',{clockwise=false}},{scene,'same',{alternate=false}}}do
    local o={text='AROUND',width=300,height=300,rings=3,radius=120,inner_radius=60,
      font_size=16,period=4,start=.5,entrance_duration=1,start_angle=20}
    for k,v in pairs(case[3])do o[k]=v end
    local c=case[1]:orbit_rings(o)
    assert(#c.parts.rings==3 and #c.parts.text==3,'orbit ring handles missing')
    for i,p in ipairs(c.parts.rings)do p:set{layer_id=case[2]..i}end
  end
  local before=#scene.children
  for _,patch in ipairs{{rings=9},{rings=1.5},{radius=0},{inner_radius=121},{period=0},{alternate=1},
    {text=''},{text='one\ntwo'},{ring_colors={false}},{entrance_duration=-1}}do
    local o={text='AROUND',radius=120,inner_radius=60}
    for k,v in pairs(patch)do o[k]=v end
    assert(not pcall(scene.orbit_rings,scene,o),'invalid orbit option accepted')
    assert(#scene.children==before,'invalid orbit allocated nodes')
  end
  local theme=M.components.with_theme{foreground='#12ab34',font_family='DejaVu Sans'}
  local themed=theme.orbit_rings(scene,{text='THEMED',width=200,height=200,rings=1,font_size=12})
  assert((themed.parts.text[1].parts.glyphs[1].ink --[[@as Layercake.FixtureNode]]):_property_value('fill')==M.text._math_color('#12ab34'),
    'orbit lost bound theme')
  local deferred=scene.add:group{children={M.add:orbit_rings{ref='orbit',text='DEFERRED',rings=1}}}
  assert(deferred.children.orbit.parts.rings[1],'deferred orbit lost component handle')
end}
local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format);local time=frame/(format.fps or 60)
  for _,case in ipairs{{'direct',0,1,true},{'saved',2,1,true},{'counter',0,-1,true},{'same',0,1,false}}do
    local dt=time-case[2]-.5
    if time>=case[2]then for i=1,3 do
      local p=assert(find(tree,case[1]..i))
      local direction=case[3]*(case[4] and i%2==0 and -1 or 1)
      near(p.rotation,20+direction*360*(math.max(0,dt)/4%1))
      if dt<=0 then near(p.opacity,0)elseif dt>=1 then near(p.opacity,1);near(p.scale,1)end
    end end
  end
  return tree
end
return demo
