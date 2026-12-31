local M,C=Layercake,Layercake.components
local format={fps=60,width=640,height=480,durationInFrames=240}
local function nodes(tree,out)
  out=out or {}
  if tree.props and tree.props['layer-id'] then out[tree.props['layer-id']]=tree.props end
  for _,child in ipairs(tree.children or {}) do nodes(child,out) end
  return out
end
local demo=M.composition{setup=function(scene)
  local heat=C.heatmap(scene,{values={{.2,.8},{.5,1}},row_labels={'CPU','Memory'},column_labels={'Before','After'},
    show_values=true,colors={'#101827','#83dfbf'}})
  heat.parts.row_labels[1]:set{name='heat-row'};heat.parts.column_labels[2]:set{name='heat-column'}
  local current=M.state(20);current:set{80,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
  local bars=C.comparison_bars(scene,{y=180,width=400,row_height=58,min=0,max=100,track_color='#2b3e54',color='#83dfbf',
    items={{id='baseline',label='Baseline',value=45,color='#82b9ff'},{id='current',label='Current',value=current}}})
  bars.parts.labels[2]:set{name='comparison-label'};bars.parts.bars[1]:set{name='comparison-baseline'}
  bars.parts.bars[2]:set{name='comparison-current'}
end}
for _,frame in ipairs{239,0,60,120,60,0} do
  local sample=nodes(demo.render(frame,{},format))
  assert(sample['heat-row'].text=='CPU' and sample['heat-column'].text=='After','heatmap labels must accept arbitrary strings')
  assert(sample['comparison-label'].text=='Current' and sample['comparison-baseline'].width==180)
  local want=frame==0 and 80 or frame==60 and 200 or 320
  assert(math.abs(sample['comparison-current'].width-want)<1e-7,'comparison bars must sample reactive item values')
end
return demo
