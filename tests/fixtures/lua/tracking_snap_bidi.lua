local M=Layercake
local cases={}
local function find(n,id)
  if n.props and n.props['layer-id']==id then return n.props end
  for _,c in ipairs(n.children or {})do local p=find(c,id);if p then return p end end
end
local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=660,setup=function(scene)
  for _,text in ipairs{'אבג','AאבB','مرحبا'}do
    local shape=M.text.shapes(text,{font_family='DejaVu Sans',font_size=60,font_weight=600})
    local title=scene:text_entrance{text=text,font_family='DejaVu Sans',font_size=60,font_weight=600,width=600,
      duration=2,stagger=0,style=M.text_entrance.tracking_snap{tracking=1}}
    cases[#cases+1]=shape
    for i,p in ipairs(title.parts.glyphs)do p:set{layer_id=#cases..'-'..i}end
  end
end}
local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format)
  if frame==60 then for index,shape in ipairs(cases)do
    local left,right=1,1
    for i,g in ipairs(shape.glyphs)do
      if g.x<shape.glyphs[left].x then left=i end
      if g.x>shape.glyphs[right].x then right=i end
    end
    assert(find(tree,index..'-'..left).x<shape.glyphs[left].x,'tracking must spread the leftmost glyph left in '..shape.font_family)
    assert(find(tree,index..'-'..right).x>shape.glyphs[right].x,'tracking must spread the rightmost glyph right')
  end end
  return tree
end
return demo
