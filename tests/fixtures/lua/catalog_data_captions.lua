local M,C=Layercake,Layercake.components
local format={fps=60,width=640,height=480,durationInFrames=240}
local function nodes(tree,out)
  out=out or {}
  if tree.props and tree.props['layer-id'] then out[tree.props['layer-id']]=tree.props end
  for _,child in ipairs(tree.children or {}) do nodes(child,out) end
  return out
end
local demo=M.composition{setup=function(scene)
  local captions=C.caption_track(scene,{width=600,height=200,highlight_color='#ff0000',active_word_scale=1.25,
    cues={{start=.5,finish=2,speaker='Ada',text='Hello world',words={
      {start=.5,finish=1,text='Hello '},{start=1,finish=2,text='world'}}},
      {start=1,finish=2.5,speaker='Lin',text='Yes!',words={{start=1,finish=2.5,text='Yes!'}}}}})
  captions.parts.text:set{name='caption-text'};captions.parts.speaker:set{name='caption-speakers'}
  captions.parts.background:set{name='caption-background'}
end}
for _,frame in ipairs{239,0,30,75,120,150,75,0} do
  local sample=nodes(demo.render(frame,{},format));local html=sample['caption-text'].text
  if frame==75 then
    assert(sample['caption-speakers'].text=='Ada · Lin','all overlapping speakers must be labeled')
    assert(html:find('Hello ',1,true) and html:find('world',1,true) and html:find('<br/>',1,true) and html:find('Yes!',1,true),
      'all overlapping cues must render simultaneously on separate lines')
    local _,count=html:gsub('color:#ff0000','')
    assert(count==2,'each concurrent speaker must keep its active word highlighted')
    assert(html:find('font-size:40px',1,true),'caption active_word_scale must affect native word spans')
  elseif frame==30 then assert(sample['caption-speakers'].text=='Ada' and not html:find('Yes!',1,true))
  elseif frame==120 then assert(sample['caption-speakers'].text=='Lin' and not html:find('Hello',1,true))
  elseif frame==0 or frame>=150 then
    assert(html=='' and sample['caption-background'].opacity==0,'caption finishes must remain exclusive')
  end
end
return demo
