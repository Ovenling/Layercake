return Layercake.composition{width=320,height=180,fps=60,duration_in_frames=300,
  inputs={strength=Layercake.inputs.number{default=1,min=0,max=1},translucent=Layercake.inputs.boolean{default=false},
    plain=Layercake.inputs.boolean{default=false}},
  setup=function(scene,inputs)
    if inputs.plain then
      local shape=Layercake.text.shapes('O B',{font_size=100,font_family='DejaVu Sans',font_weight=800})
      local b=shape.ink_bounds
      scene:path{data=shape.path,x=10-b.x,y=40-b.y,fill=inputs.translucent and '#80283044' or '#283044'}
      return
    end
    scene:glint_text{text='O B',x=10,y=40,width=300,font_size=100,font_family='DejaVu Sans',font_weight=800,
      color=inputs.translucent and '#80283044' or '#283044',shine_color='#ffffff',start=0,period=4,angle=0,band_width=70,
      sparkles=0,strength=inputs.strength}
  end}
