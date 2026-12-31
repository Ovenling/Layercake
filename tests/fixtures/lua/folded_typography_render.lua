local M=Layercake
return M.composition{width=420,height=200,fps=60,duration_in_frames=300,
  inputs={style=M.inputs.string{default='center_fold'},plain=M.inputs.boolean{default=false},
    translucent=M.inputs.boolean{default=false},reverse=M.inputs.boolean{default=false}},
  setup=function(scene,o)
    local text='O é אב'
    local color=o.translucent and '#80283044' or '#283044'
    if o.plain then
      local shape=M.text.shapes(text,{font_size=70,font_family='DejaVu Sans',font_weight=600})
      scene:path{data=shape.path,x=80,y=45,fill=color}
    else
      scene:text_entrance{text=text,x=80,y=45,width=340,font_size=70,font_family='DejaVu Sans',font_weight=600,
        color=color,fit=false,style=M.text_entrance[o.style]{},start=.5,duration=1,stagger=0,
        exit_at=3,exit_duration=1,exit_mode=o.reverse and 'reverse' or 'opposite'}
    end
  end}
