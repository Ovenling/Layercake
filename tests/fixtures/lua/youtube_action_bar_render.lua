local M=Layercake
return M.composition{width=704,height=224,fps=60,duration_in_frames=360,
 inputs={variant=M.inputs.enum{choices={'default','toggle','hidden','empty','minimum'},default='default'}},
 setup=function(scene,inputs)
  local options={x=32,y=32}
  if inputs.variant=='toggle'then
   options.clicks={{at=.5,target='like'},{at=1.5,target='dislike'},{at=2.5,target='subscribe'},
    {at=3.5,target='notifications'},{at=4.5,target='subscribe'}}
  elseif inputs.variant=='hidden'then
   options.show_like=false;options.show_subscribe=false
  elseif inputs.variant=='empty'then
   options.show_like=false;options.show_dislike=false;options.show_subscribe=false;options.show_notifications=false
  elseif inputs.variant=='minimum'then
   options.width=320;options.height=96;options.subscribe_label=string.rep('Agjypq 日本語 ',20)
  end
  local factory=scene.add:with_theme{font_family='DejaVu Sans',mono_family='DejaVu Sans Mono'}
  factory:youtube_action_bar(options)
 end}
