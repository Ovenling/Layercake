local M=Layercake --[[@as Layercake.FixtureApi]]
local function find(n,id)
  if n.props and n.props['layer-id']==id then return n.props end
  for _,c in ipairs(n.children or {})do local p=find(c,id);if p then return p end end
end
local function near(a,b)assert(type(a)=='number' and math.abs(a-b)<1e-5,tostring(a)..' ~= '..tostring(b))end
local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=660,setup=function(scene)
  assert(type(M.components.outline_tunnel)=='function','missing outline_tunnel')
  local saved=scene:sequence{start=2,duration=9}
  for _,case in ipairs{{scene,'direct'},{saved:group{},'saved'},
    {saved:sequence{start=.5,duration=8.5}:group{},'nested'}}do
    local c=case[1]:outline_tunnel{text='O é',font_family='DejaVu Sans',font_size=60,width=300,
      start=.5,period=4,echoes=3,spread=2,strength=.6,stroke_width=2,text_align='center'}
    assert(c.root and c.parts.title and #c.parts.echoes==3 and #c.parts.outlines==3)
    assert(c.layout.height>0 and c.layout.ink_width<=300)
    for i,p in ipairs(c.parts.echoes)do p:set{layer_id=case[2]..'-echo'..i}end
    for i,p in ipairs(c.parts.outlines)do p:set{layer_id=case[2]..'-outline'..i}end
  end
  local before=#scene.children
  for i,patch in ipairs{{text=''},{text=' '},{text='one\ntwo'},{text='one\u{2028}two'},
    {text='one\u{2029}two'},{text='\u{200B}'},{echoes=0},{echoes=9},{echoes=1.5},
    {spread=-1},{spread=5},{strength=2},{stroke_width=0},{stroke_width=21},{period=0},
    {start=-1},{font_size=1.5},{font_weight=1001},{fit=1},{text_align='bad'},
    {color=false},{outline_color=false},{spread=0/0},{x=0/0},{opacity=-1},{radius=1},
    {font_family=false},{text_align=false}}do
    local o={text='ECHO'};for k,v in pairs(patch)do o[k]=v end
    assert(not pcall(scene.outline_tunnel,scene,o),'invalid tunnel option '..i..' accepted')
    assert(#scene.children==before,'invalid tunnel allocated nodes')
  end
  local fitted=scene:outline_tunnel{text='WIDE',width=12,font_size=100,strength=0}
  assert(fitted.layout.ink_width<=12+1e-6)
  local theme={foreground='#8012ab34',font_family='DejaVu Sans Mono'}
  local function themed(c)
    assert(c.parts.title:_property_value('fill')==M.text._math_color(theme.foreground),'tunnel ignored theme')
    local s=M.text.shapes('MMMM',{font_family=theme.font_family,font_size=30,font_weight=500})
    near(c.layout.ink_width,s.ink_bounds.width)
  end
  themed(M.components.with_theme(theme).outline_tunnel(scene,{text='MMMM',font_size=30}))
  themed(scene.add:with_theme(theme):outline_tunnel{text='MMMM',font_size=30})
  local host=scene.add:group{children={M.add:with_theme(theme):outline_tunnel{ref='echo',text='MMMM',font_size=30}}}
  themed(host.children.echo)
end}
local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format);local time=frame/(format.fps or 60)
  for _,case in ipairs{{'direct',0},{'saved',2},{'nested',2.5}}do
    if time>=case[2]then for i=1,3 do
      local p=assert(find(tree,case[1]..'-echo'..i))
      local ink=assert(find(tree,case[1]..'-outline'..i))
      assert(p.scale>=1 and p.scale<=3 and p.opacity>=0 and p.opacity<=.6)
      near(p.scale*ink['stroke-width'],2)
      if time<=case[2]+.5 then near(p.opacity,0)end
      if time==case[2]+2.5 and i==1 then near(p.scale,2);assert(p.opacity>0)end
      if time==case[2]+4.5 and i==1 then near(p.opacity,0);near(p.scale,1)end
    end end
  end
  return tree
end
return demo
