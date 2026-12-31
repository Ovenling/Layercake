local M,C=Layercake,Layercake.components.with_theme{foreground='#ffffff',muted='#ffffff',accent='#00ff00',info='#00ffff',border='#444444',surface='#101010',surface_alt='#0000ff',font_family='DejaVu Sans'}
return M.composition{width=640,height=480,fps=60,duration_in_frames=240,setup=function(scene)
  C.caption_track(scene,{x=20,y=20,width=300,height=170,font_size=26,speaker_font_size=16,
    fill='#101010',background_opacity=1,highlight_color='#ff0000',cues={
      {start=.5,finish=2,text='Hello world: these words wrap automatically.',speaker='Ada',words={
        {start=.5,finish=1,text='Hello '},{start=1,finish=1.5,text='world: '},{start=1.5,finish=2,text='these words wrap automatically.'}}}}})
  C.sequence_diagram(scene,{x=20,y=210,width=600,height=260,header_height=36,participants={'client','service'},messages={
    {id='request',from='client',to='service',text='Request',at=.5,duration=.5},
    {id='response',from='service',to='client',text='Response',kind='return',at=1.5,duration=.5}},
    activations={{id='active',participant='service',from='request',to='response'},
      {id='waiting',participant='client',from='request',to='response'}},
    loops={{id='reply',from='response',to='response',label='loop / reply'}}})
end}
