return Layercake.composition{width=200,height=200,fps=60,duration_in_frames=60,
  inputs={extended=Layercake.inputs.boolean{default=false}},
  setup=function(scene,inputs)
    scene:radar_text{width=200,height=200,extend_scan=inputs.extended,start_angle=0,sweep_color='#ffffff',
      words={{text='N',x=100,y=40}},font_size=10,period=4,fade_duration=2}
  end}
