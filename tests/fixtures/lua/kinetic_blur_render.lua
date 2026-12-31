return Layercake.composition{width=320,height=180,fps=60,duration_in_frames=300,
  inputs={kind=Layercake.inputs.string{default='radar'},blur=Layercake.inputs.number{default=24}},
  setup=function(scene,inputs)
    if inputs.kind=='radar' then
      scene:radar_text{width=320,height=180,words={{text='AFTERIMAGE',x=160,y=90}},font_family='DejaVu Sans',
        font_size=42,font_weight=800,color='#ffffff',period=4,fade_duration=3,max_blur=inputs.blur,show_scan=false,rings=0}
    else
      scene:text_entrance{text='AFTERIMAGE',x=20,y=60,width=280,font_family='DejaVu Sans',font_size=42,font_weight=800,
        color='#ffffff',text_align='center',duration=4,style=Layercake.text_entrance.type_rush{blur=inputs.blur}}
    end
  end}
