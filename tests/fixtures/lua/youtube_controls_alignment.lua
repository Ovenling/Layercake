-- Isolate editable label ink from the icon/cursor so native pixel tests can
-- compare it with the button's actual rendered center, including click scale.
local M=Layercake
local names={'youtube_subscribe','youtube_like','youtube_notifications'}
local sizes={{x=16,width=200,height=96},{x=232,width=360,height=160},{x=608,width=640,height=288}}
local controls={}
local demo=M.composition{width=1264,height=1920,fps=60,duration_in_frames=240,setup=function(scene)
 local factory=scene.add:with_theme{font_family='DejaVu Sans',mono_family='DejaVu Sans Mono'}
 for row=1,6 do for column,size in ipairs(sizes)do
  local options={x=size.x,y=16+(row-1)*320,width=size.width,height=size.height,
   idle_color='#204060',active_color='#204060',text_color='#00ff00',active_text_color='#00ff00',show_cursor=false}
  if row==4 then
   options.font_family='DejaVu Serif';options.label='Agjypq';options.completed_label='gypqjQ';options.font_size=24
  elseif row==5 then
   options.label=string.rep('Agjypq long label ',30);options.completed_label=string.rep('gypqjQ completed label ',30)
  elseif row==6 then
   options.font_family='DejaVu Serif';options.label='Agjypq日本語';options.completed_label='gypqjQ日本語';options.font_size=24
  end
  local name=names[math.min(row,3)]
  local c=factory[name](factory,options)
  c.parts.icon:set{opacity=0}
  assert(c.parts.label.type=='Text','YouTube label stopped being editable Text')
  controls[#controls+1]={control=c,row=row,column=column}
 end end
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition)
 for _,case in ipairs(controls)do
  local label=case.control.parts.label
  assert(label.type=='Text','YouTube label stopped being editable Text')
  if case.row==5 then assert(#label:_property_value('text')<100,'long label was not fitted before alignment')end
 end
 return tree
end
return demo
