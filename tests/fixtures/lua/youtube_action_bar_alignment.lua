-- Native labels are isolated from icons to measure actual rendered ink, with
-- minimum/default/wide canvases and real button-ancestor click transforms.
local M=Layercake
local sizes={{x=16,width=320,height=96},{x=352,width=640,height=160},{x=1008,width=960,height=288}}
local controls={}
local demo=M.composition{width=1984,height=1920,fps=60,duration_in_frames=360,setup=function(scene)
 local factory=scene.add:with_theme{font_family='DejaVu Sans',mono_family='DejaVu Sans Mono'}
 for row=1,6 do for column,size in ipairs(sizes)do
  local target=row%2==1 and 'subscribe' or 'notifications'
  local options={x=size.x,y=16+(row-1)*320,width=size.width,height=size.height,
   show_like=false,show_dislike=false,show_subscribe=target=='subscribe',show_notifications=target=='notifications',
   clicks={{at=1.2,target=target}},idle_color='#204060',subscribe_color='#204060',active_color='#204060',
   text_color='#00ff00',active_text_color='#00ff00',show_cursor=false}
  if row==3 or row==4 then
   options.font_family='DejaVu Serif';options.font_size=24
   options[target..'_label']='Agjypq日本語';options['completed_'..target..'_label']='gypqjQ日本語'
  elseif row==5 or row==6 then
   options[target..'_label']=string.rep('Agjypq long label ',30)
   options['completed_'..target..'_label']=string.rep('gypqjQ completed label ',30)
  end
  local c=factory:youtube_action_bar(options)
  c.parts[target..'_icon']:set{opacity=0}
  assert(c.parts[target..'_label'].type=='Text','label lost native text editability')
  controls[#controls+1]={control=c,target=target,row=row,column=column}
 end end
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition)
 for _,case in ipairs(controls)do
  if case.row>=5 then
   assert(#case.control.parts[case.target..'_label']:_property_value('text')<150,'long label was not fitted')
  end
 end
 return tree
end
return demo
