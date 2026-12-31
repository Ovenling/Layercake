-- Authored paper opacity must be applied once when the captured sheet curls.
local M=Layercake
return M.composition{width=320,height=240,fps=30,duration_in_frames=240,
 inputs={paper_alpha=M.inputs.number{default=128,min=0,max=255},
  translucency=M.inputs.number{default=.025,min=0,max=1},printing=M.inputs.boolean{default=false}},
 setup=function(scene,inputs)
  local document=scene.add:document_pages{width=320,height=240,padding=0,footer_height=0,
   background_color='#00000000',paper_color=string.format('#%02xfff2dd',inputs.paper_alpha),
   page_transition='flip',flip_translucency=inputs.translucency,
   pages={{id='a',blocks={}},{id='b',blocks={}}},
   flip={from='a',to='b',progress=M.state.derived(function(ctx)return math.max(0,math.min(1,ctx.time/2))end)}}
  if inputs.printing then document.parts.pages.a.content:rectangle{width=320,height=240,fill='#204080'} end
 end}
