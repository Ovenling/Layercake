local M=Layercake
local demo=M.composition{width=320,height=180,fps=60,duration_in_frames=660,setup=function(scene)
  local split=scene.add:with_theme{accent='#90baff'}:split_headline{
    text='FIRST',second_text='SECOND',bridge_text='AND',
    width=220,height=150,start=.5,duration=1}
  split.parts.first:set{layer_id='split-first'}
  split.parts.second:set{layer_id='split-second'}
  split.parts.bridge:set{layer_id='split-bridge'}
  local before=#scene.children
  for _,options in ipairs{{second_text=''}, {text=false}, {duration=0}} do
    assert(not pcall(scene.split_headline,scene,options),'Split Headline accepted invalid input')
    assert(#scene.children==before,'Split Headline attached nodes on invalid input')
  end
end}

local function find(node,id)
  if node.props and node.props['layer-id']==id then return node.props end
  for _,child in ipairs(node.children or {}) do
    local props=find(child,id)
    if props then return props end
  end
end

local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format)
  local t=frame/(format.fps or 60)
  local first=assert(find(tree,'split-first'))
  local second=assert(find(tree,'split-second'))
  local bridge=assert(find(tree,'split-bridge'))
  if t<=.5 then
    assert(first.y==0 and second.opacity==0 and bridge.opacity==0)
  elseif t==1 then
    assert(first.y<0 and second.y>0 and second.opacity>0 and bridge.opacity>0)
  elseif t>=1.5 then
    assert(first.y<0 and second.y==0 and second.opacity==1 and bridge.opacity==1)
  end
  return tree
end
return demo
