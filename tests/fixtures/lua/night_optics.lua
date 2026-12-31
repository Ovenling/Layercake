local M=Layercake

local function tag(node,id)
  node:set{layer_id=id}
end

local function find(node,id)
  if node.props and node.props['layer-id']==id then return node.props end
  for _,child in ipairs(node.children or {}) do
    local props=find(child,id)
    if props then return props end
  end
end

local demo=M.composition{width=420,height=320,fps=60,duration_in_frames=660,setup=function(scene)
  for _,name in ipairs{'lens_ghosts','bokeh_drift','phosphor_title'} do
    assert(type(M.components[name])=='function','missing component '..name)
    local effect=M.components[name](scene,{x=900})
    assert(effect.root and effect.parts and effect.layout,'incomplete component '..name)
    assert(M.components[name](scene).root,'missing defaults for '..name)
  end

  local flare=scene:lens_ghosts{width=400,height=200,period=2,ghosts=3,center_x=.3,center_y=.6}
  assert(#flare.parts.ghosts==3)
  tag(flare.parts.beam,'beam')
  tag(flare.parts.core,'core')
  local bokeh=scene:bokeh_drift{width=400,height=200,count=6,seed=5,speed=1}
  assert(#bokeh.parts.lights==6)
  tag(bokeh.parts.lights[1],'light')
  local still=scene:bokeh_drift{width=400,height=200,count=6,seed=5,speed=0}
  tag(still.parts.lights[1],'still')
  local title=scene:phosphor_title{text='NIGHT',font_family='DejaVu Sans',font_size=64,
    width=400,height=160,rows=8,period=2}
  tag(title.parts.ink,'ink')
  assert(title.layout.rows==8)

  local count=#scene.children
  for _,invalid in ipairs{
    {'lens_ghosts',{center_x=2}},
    {'lens_ghosts',{ghosts=2.5}},
    {'bokeh_drift',{count=0}},
    {'bokeh_drift',{palette=false}},
    {'bokeh_drift',{palette={'invalid'}}},
    {'phosphor_title',{rows=0}},
    {'phosphor_title',{text='line\nbreak'}},
  } do
    assert(not pcall(scene[invalid[1]],scene,invalid[2]),invalid[1]..' accepted invalid options')
    assert(#scene.children==count,invalid[1]..' attached nodes after invalid input')
  end
end}

local original=demo.render
local baseline
function demo.render(frame,props,format)
  local tree=original(frame,props,format)
  local function get(id) return assert(find(tree,id),id) end
  local beam,core,light,still,ink=get('beam'),get('core'),get('light'),get('still'),get('ink')
  local current={beam.width*beam['scale-x'],core.opacity,light.x,still.x,ink['gradient-start-y']}
  if frame==0 then baseline=current end
  if frame==60 and baseline then
    assert(math.abs(current[1]-baseline[1])>10 and current[2]~=baseline[2],'flare did not breathe')
    assert(current[3]~=baseline[3] and current[4]==baseline[4],'bokeh speed did not move or stop the lights')
    assert(current[5]~=baseline[5],'phosphor scan did not move in the glyphs')
  end
  if frame==120 and baseline then
    assert(math.abs(current[1]-baseline[1])<1e-6 and math.abs(current[2]-baseline[2])<1e-6,
      'flare cycle does not repeat')
  end
  return tree
end

return demo
