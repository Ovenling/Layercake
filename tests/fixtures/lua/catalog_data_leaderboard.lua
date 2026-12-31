local M,C=Layercake,Layercake.components
local format={fps=60,width=320,height=180,durationInFrames=240}
local demo=M.composition{setup=function(scene)
  local board=C.leaderboard(scene,{width=220,row_height=50,radius=12,animate=false,
    items={{id='full',label='Full width',value=100},{id='half',label='Half width',value=50}},max=100})
  board.parts.by_id.full.bar:set{name='rounded-progress'}
end}
local function inspect(tree,masks)
  local nextMasks={table.unpack(masks or {})}
  if tree.type=='Mask' then nextMasks[#nextMasks+1]=tree.props end
  if tree.props and tree.props['layer-id']=='rounded-progress' then
    local rowMask
    for _,mask in ipairs(nextMasks) do
      if mask.shape=='Rectangle' and mask.width==220 and mask.height==44 and mask.radius==12 then rowMask=mask end
    end
    assert(rowMask,'full-width leaderboard progress must inherit the rounded row silhouette')
    assert(tree.props.width==220,'leaderboard mask must preserve the full progress width')
    return true
  end
  for _,child in ipairs(tree.children or {}) do if inspect(child,nextMasks) then return true end end
  return false
end
for _,frame in ipairs{239,0,120,30,0} do assert(inspect(demo.render(frame,{},format))) end
return demo
