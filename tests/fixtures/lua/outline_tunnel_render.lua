local M=Layercake
return M.composition{width=400,height=240,fps=60,duration_in_frames=300,
  inputs={plain=M.inputs.boolean{default=false},strength=M.inputs.number{default=1,min=0,max=1},
    translucent=M.inputs.boolean{default=false}},setup=function(scene,o)
    local color=o.translucent and '#80283044' or '#283044'
    if o.plain then
      local shape=M.text.shapes('O',{font_size=90,font_family='DejaVu Sans',font_weight=800})
      local b=shape.ink_bounds
      scene:path{data=shape.path,x=(400-b.width)/2-b.x,y=90-b.y,fill=color}
    else
      scene:outline_tunnel{text='O',y=90,width=400,text_align='center',font_size=90,font_family='DejaVu Sans',
        font_weight=800,color=color,echoes=3,spread=1.8,strength=o.strength,stroke_width=2,period=3}
    end
  end}
