local M=Layercake
return M.composition{width=420,height=240,fps=60,duration_in_frames=600,
  inputs={plain=M.inputs.boolean{default=false},translucent=M.inputs.boolean{default=false},
    reverse=M.inputs.boolean{default=false},probe=M.inputs.boolean{default=false},
    wide_probe=M.inputs.boolean{default=false}},
  setup=function(scene,o)
    local probe=o.probe or o.wide_probe
    local text=o.wide_probe and 'II' or probe and 'I' or 'O é لا'
    local size=probe and 100 or 70
    local color=o.translucent and '#80283044' or '#283044'
    if o.plain then
      local shape=M.text.shapes(text,{font_size=size,font_family='DejaVu Sans',font_weight=700})
      scene:path{data=shape.path,x=70+(300-shape.width)/2,y=80,fill=color}
    else
      local entrance=scene:text_entrance{text=text,x=70,y=80,width=300,font_size=size,font_family='DejaVu Sans',
        font_weight=700,font_stretch=100,text_align='center',color=color,fit=false,
        style=M.text_entrance.outline_resolve{stretch_x=o.wide_probe and 8 or o.probe and 1 or 4,
          stretch_y=o.wide_probe and 1 or 6,travel=probe and 0 or .5,
          stroke_width=2,settle_at=.8,fill_start=probe and .99 or .8},
        start=.5,duration=2,stagger=0,exit_at=4,exit_duration=1,exit_mode=o.reverse and 'reverse' or 'opposite'}
      if o.wide_probe then entrance.parts.glyphs[1]:set{opacity=0}end
    end
  end}
