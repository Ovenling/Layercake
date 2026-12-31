local M=Layercake

local function find(node,id)
  if node.props and node.props['layer-id']==id then return node.props end
  for _,child in ipairs(node.children or {}) do
    local props=find(child,id)
    if props then return props end
  end
end

local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=660,setup=function(scene)
  local split=scene:split_caption{text='WIDE',caption='OPEN SPACE',x=300,width=320,height=160,
    font_size=90,gap=40,start=.5,duration=1}
  split.parts.whole:set{layer_id='whole'}
  split.parts.upper:set{layer_id='upper'}
  split.parts.lower:set{layer_id='lower'}
  split.parts.caption:set{layer_id='caption'}
  local late=scene:sequence{start=9.45,duration=1.5}:split_caption{
    width=300,height=160,text='LATE CUT',start=.55,duration=.4}
  late.parts.whole:set{layer_id='late-whole'}
  local before=#scene.children
  assert(not pcall(scene.split_caption,scene,{caption=''}),'split_caption accepted an empty caption')
  assert(#scene.children==before,'split_caption attached nodes after validation failed')
end}

local render=demo.render
function demo.render(frame,props,format)
  local tree=render(frame,props,format)
  local t=frame/(format.fps or 60)
  local function get(id) return assert(find(tree,id),'missing '..id) end
  local whole,upper,lower,caption=get('whole'),get('upper'),get('lower'),get('caption')
  if t<=.5 then
    assert(whole.opacity==1 and upper.opacity==0 and lower.opacity==0 and caption.opacity==0)
  elseif t==1 then
    assert(whole.opacity==0 and upper.y<0 and lower.y>80 and caption.opacity==0)
  elseif t>=1.5 then
    assert(upper.y==-20 and lower.y==100 and caption.opacity==1)
  end
  if caption.opacity>0 then
    local openedGap=lower.y-upper.y-80
    local captionHeight=caption.data:bounds().height*(caption.scale or 1)
    assert(captionHeight<=openedGap+1e-6,'caption must fit inside the opened gap')
  end
  if t==10 then
    assert(get('late-whole').opacity==1,'the headline must stay whole at its authored start frame')
  end
  return tree
end
return demo
