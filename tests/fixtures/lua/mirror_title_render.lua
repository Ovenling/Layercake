local M=Layercake
return M.composition{width=400,height=200,fps=60,duration_in_frames=300,
  inputs={reflection=M.inputs.boolean{default=true},translucent=M.inputs.boolean{default=false},
    plain=M.inputs.boolean{default=false}},
  setup=function(scene,o)
    local color=o.translucent and '#80283044' or '#283044'
    if o.plain then
      local shape=M.text.shapes('O',{font_size=100,font_family='DejaVu Sans',font_weight=800})
      local b=shape.ink_bounds
      scene:path{data=shape.path,x=(400-b.width)/2-b.x,y=20-b.y,fill=color}
    else
      scene:mirror_title{text='O',y=20,width=400,text_align='center',font_size=100,font_family='DejaVu Sans',
        font_weight=800,color=color,gap=12,reflection_scale=.75,reflection_opacity=o.reflection and .4 or 0,drift=0}
    end
  end}
