local M=Layercake
local font={font_family='DejaVu Sans',font_size=64,font_weight=700}
local function shape(text) return M.text.shapes(text,font) end

local function find(node,id)
  if node.props and node.props['layer-id']==id then return node.props end
  for _,child in ipairs(node.children or {}) do
    local props=find(child,id)
    if props then return props end
  end
end

local function near(actual,expected,message)
  assert(math.abs(actual-expected)<1e-5,message or tostring(actual)..' ~= '..tostring(expected))
end

local function samePath(actual,expected)
  near(actual:length(),expected:length(),'the original shaped outline must be retained')
  for i=0,16 do
    local p,q=actual:sample(i/16),expected:sample(i/16)
    near(p.x,q.x)
    near(p.y,q.y)
  end
end

local function tag(node,id) node:set{layer_id=id} end

local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=660,setup=function(scene)
  assert(type(M.components.outline_offset)=='function','missing component outline_offset')
  assert(M.components.outline_offset(scene,{x=900}).parts.title,'missing title part for outline_offset')
  assert(M.components.outline_offset(scene).parts.title,'missing no-options default for outline_offset')

  local offsetOptions={text='OFFSET',font_family=font.font_family,font_size=font.font_size,
    font_weight=font.font_weight,width=320,height=140,start=.5,duration=1,offset=24,stroke_width=2,
    accent='#00aaff',second_color='#ff4488'}
  local offset=scene:outline_offset(offsetOptions)
  tag(offset.parts.title,'offset-title')
  tag(offset.parts.outlines[1],'offset-first')
  tag(offset.parts.outlines[2],'offset-second')
  offsetOptions.offset=0
  offsetOptions.x=320
  local neutral=scene:outline_offset(offsetOptions)
  tag(neutral.parts.title,'neutral-title')
  tag(neutral.parts.outlines[1],'neutral-first')
  tag(neutral.parts.outlines[2],'neutral-second')

  local before=#scene.children
  for _,options in ipairs{
    {text=''},
    {duration=0},
    {offset=-1},
    {second_color=false},
    {stroke_width=0},
  } do
    assert(not pcall(scene.outline_offset,scene,options),'outline_offset accepted invalid options')
    assert(#scene.children==before,'outline_offset attached nodes after validation failed')
  end
end}

local render=demo.render
local offsetShape
function demo.render(frame,props,format)
  local tree=render(frame,props,format)
  local t=frame/(format.fps or 60)
  local function node(id) return assert(find(tree,id),'missing '..id) end
  local function scale(p) return p.scale or 1 end
  local function opacity(p) return p.opacity or 1 end
  local function center(p)
    local b=p.data:bounds()
    return p.x+(b.x+b.width/2)*scale(p),p.y+(b.y+b.height/2)*scale(p)
  end
  offsetShape=offsetShape or shape('OFFSET')

  local title,first,second=node('offset-title'),node('offset-first'),node('offset-second')
  local neutral=node('neutral-title')
  assert(opacity(title)==1 and opacity(neutral)==1)
  assert(opacity(node('neutral-first'))==0 and opacity(node('neutral-second'))==0,
    'zero offset must suppress both outlines')
  samePath(title.data,offsetShape.path)
  samePath(neutral.data,offsetShape.path)
  if t<=.5 or t>=1.5 then
    assert(opacity(first)==0 and opacity(second)==0)
    near(title.x,neutral.x)
    near(title.y,neutral.y)
    near(scale(title),scale(neutral))
  elseif t==.75 then
    local cx,cy=center(title)
    local ax,ay=center(first)
    local bx,by=center(second)
    assert((ax-cx)*(bx-cx)<0 and (ay-cy)*(by-cy)<0,'outlines must part in opposite diagonal directions')
    assert(opacity(first)>0 and opacity(second)>0 and scale(title)>scale(neutral))
    assert(first.fill=='#00000000' and second.fill=='#00000000' and first.stroke~=second.stroke)
    near(first['stroke-width']*scale(first),2)
    near(second['stroke-width']*scale(second),2)
  end

  return tree
end
return demo
