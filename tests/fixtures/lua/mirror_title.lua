local M=Layercake --[[@as Layercake.FixtureApi]]
local function find(n,id)
  if n.props and n.props['layer-id']==id then return n.props end
  for _,c in ipairs(n.children or {})do local p=find(c,id);if p then return p end end
end
local function near(a,b)assert(type(a)=='number' and math.abs(a-b)<1e-5,tostring(a)..' ~= '..tostring(b))end
local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=660,setup=function(scene)
  assert(type(M.components.mirror_title)=='function','missing mirror_title')
  local saved=scene:sequence{start=2,duration=9}
  for _,case in ipairs{{scene,'direct'},{saved:group{},'saved'},
    {saved:sequence{start=.5,duration=8.5}:group{},'nested'}}do
    local c=case[1]:mirror_title{text='O é',font_family='DejaVu Sans',font_size=60,width=300,
      start=.5,period=4,drift=8,reflection_scale=.75,gap=12,reflection_opacity=.4,text_align='center'}
    assert(c.root and c.parts.title and c.parts.reflection)
    near(c.layout.reflection_height,(c.layout.height-12)/1.75*.75)
    near(c.layout.gap,12)
    c.parts.title:set{layer_id=case[2]..'-title'}
    c.parts.reflection:set{layer_id=case[2]..'-reflection'}
  end
  local before=#scene.children
  for i,patch in ipairs{{text=''},{text='   '},{text='one\ntwo'},{text='one\rmore'},
    {text='one\u{2028}two'},{text='one\u{2029}two'},{text='\u{200B}'},
    {period=0},{gap=-1},{reflection_scale=0},{reflection_scale=1.1},{reflection_opacity=2},
    {drift=65},{start=-1},{font_size=1.5},{font_weight=1001},{fit=1},{text_align='bad'},
    {color=false},{radius=1},{drift=0/0},{x=0/0},{y='bad'},{opacity=-1}}do
    local o={text='MIRROR'};for k,v in pairs(patch)do o[k]=v end
    assert(not pcall(scene.mirror_title,scene,o),'invalid mirror option '..i..' accepted')
    assert(#scene.children==before,'invalid mirror option allocated nodes')
  end
  local fitted=scene:mirror_title{text='WIDE',width=12,font_size=100,reflection_opacity=0,drift=0}
  assert(fitted.layout.ink_width<=12+1e-6)
  near((fitted.parts.reflection --[[@as Layercake.FixtureNode]]):_property_value('opacity'),0)
  local theme={foreground='#8012ab34',font_family='DejaVu Sans Mono'}
  local function themed(c)
    assert((c.parts.title --[[@as Layercake.FixtureNode]]):_property_value('fill')==M.text._math_color(theme.foreground),'mirror ignored themed color')
    local s=M.text.shapes('MMMM',{font_family=theme.font_family,font_size=30,font_weight=500})
    near(c.layout.ink_width,s.ink_bounds.width)
  end
  themed(M.components.with_theme(theme).mirror_title(scene,{text='MMMM',font_size=30}))
  themed(scene.add:with_theme(theme):mirror_title{text='MMMM',font_size=30})
  local host=scene.add:group{children={M.add:with_theme(theme):mirror_title{ref='mirror',text='MMMM',font_size=30}}}
  themed(host.children.mirror)
end}
local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format);local time=frame/(format.fps or 60)
  for _,case in ipairs{{'direct',0},{'saved',2},{'nested',2.5}}do
    if time>=case[2]then
      local title=assert(find(tree,case[1]..'-title'))
      local reflection=assert(find(tree,case[1]..'-reflection'))
      near(reflection.x-title.x,8*math.sin(2*math.pi*math.max(0,time-case[2]-.5)/4))
      near(reflection['scale-x'],1);near(reflection['scale-y'],-.75)
      near(reflection.opacity,.4)
      assert(reflection['gradient-start-y']<reflection['gradient-end-y'],'reflection fade coordinates inverted')
    end
  end
  return tree
end
return demo
