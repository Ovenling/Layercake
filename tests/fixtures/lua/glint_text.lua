local M=Layercake --[[@as Layercake.FixtureApi]]
local function find(n,id)
  if n.props and n.props['layer-id']==id then return n.props end
  for _,c in ipairs(n.children or {})do local p=find(c,id);if p then return p end end
end
local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=660,setup=function(scene)
  assert(type(M.components.glint_text)=='function','missing glint_text')
  for _,case in ipairs{{scene,'direct'},{scene:sequence{start=2,duration=9}:group{},'saved'}}do
    local c=case[1]:glint_text{text='O é',font_family='DejaVu Sans',font_size=60,width=300,
      start=.5,period=4,sparkles=2,strength=.8}
    assert(c.root and c.parts.ink and #c.parts.sparkles==2)
    assert(c.layout.ink_width>0 and c.layout.ink_width<=300 and c.layout.height>0)
    c.parts.ink:set{layer_id=case[2]..'-ink'}
    for i,p in ipairs(c.parts.sparkles)do p:set{layer_id=case[2]..'-star'..i}end
  end
  local before=#scene.children
  for index,patch in ipairs{{text=''},{text='   '},{text='one\ntwo'},{text='\u{2028}'},
    {text='one\u{2028}two'},{text='one\u{2029}two'},{text='\u{200B}'},{period=0},{strength=2},{band_width=0},
    {sparkles=17},{sparkles=1.5},{sparkle_size=-1},{angle=90},{fit=1},{text_align='bad'},
    {font_size=1.5},{font_weight=1001},{start=-1},{shine_color=false}}do
    local o={text='SHINE'};for k,v in pairs(patch)do o[k]=v end
    assert(not pcall(scene.glint_text,scene,o),'invalid glint option '..index..' accepted')
    assert(#scene.children==before,'invalid glint option allocated nodes')
  end
  local c=scene:glint_text{text='WIDE',width=12,font_size=100,sparkles=0,strength=0}
  assert(c.layout.ink_width<=12+1e-6 and #c.parts.sparkles==0,'glint fit or sparkle disable ignored')
  local theme={foreground='#12ab34',font_family='DejaVu Sans Mono'}
  local function themed(c)
    assert((c.parts.ink --[[@as Layercake.FixtureNode]]):_property_value('fill')==M.text._math_color(theme.foreground),'glint ignored theme')
    local shape=M.text.shapes('MMMM',{font_family=theme.font_family,font_size=30,font_weight=500})
    assert(math.abs(c.layout.ink_width-shape.ink_bounds.width)<1e-5,'glint ignored themed font')
  end
  themed(M.components.with_theme(theme).glint_text(scene,{text='MMMM',font_size=30}))
  themed(scene.add:with_theme(theme):glint_text{text='MMMM',font_size=30})
  local host=scene.add:group{children={M.add:with_theme(theme):glint_text{ref='shine',text='MMMM',font_size=30}}}
  themed(host.children.shine)
end}
local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format);local time=frame/(format.fps or 60)
  for _,case in ipairs{{'direct',0},{'saved',2}}do
    local dt=time-case[2]-.5
    if time>=case[2]then
      local p=assert(find(tree,case[1]..'-ink'))
      if dt<=0 then assert(p['gradient-start-x']<0,'shine must begin outside the ink')end
      if dt==2 then assert(p['gradient-start-x']>0,'shine did not cross the ink')end
      for i=1,2 do
        local s=assert(find(tree,case[1]..'-star'..i))
        assert(s.opacity>=0 and s.opacity<=.8+1e-9,'nonfinite or out-of-range sparkle')
        if dt<0 then assert(s.opacity==0,'sparkle visible before local start')end
      end
    end
  end
  return tree
end
return demo
