local M,C=Layercake,Layercake.components
return M.composition{width=640,height=480,fps=60,duration_in_frames=240,setup=function(scene)
  C.leaderboard(scene,{x=20,y=20,width=220,row_height=50,radius=12,fill='#101010',color='#ff0000',animate=false,
    items={{id='full',label='Full width',value=100,color='#ff0000'},{id='half',label='Half width',value=50,color='#00ff00'}},max=100})
  C.histogram(scene,{x=20,y=125,width=300,height=200,bins={0,1,2},samples={.25,.5,1.25},max_count=2,
    reveal_start=.5,reveal_duration=1,reveal_stagger=.5,color='#00ff00',grid=false,axis_color='#ffffff'})
  C.caption_track(scene,{x=350,y=20,width=270,height=220,font_size=24,fill='#101010',color='#ffffff',
    highlight_color='#ff0000',active_word_scale=1.25,text_align='left',
    cues={{start=.5,finish=2,speaker='Ada',text='Hello world',words={
      {start=.5,finish=1,text='Hello '},{start=1,finish=2,text='world'}}},
      {start=1,finish=2.5,speaker='Lin',text='Yes!',words={{start=1,finish=2.5,text='Yes!'}}}}})
  C.heatmap(scene,{x=350,y=280,cell_size=54,values={{.2,.8},{.5,1}},row_labels={'CPU','Memory'},column_labels={'Before','After'},
    show_values=true,colors={'#101827','#83dfbf'}})
  local current=M.state(20);current:set{80,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
  C.comparison_bars(scene,{x=20,y=345,width=280,row_height=58,min=0,max=100,track_color='#2b3e54',
    items={{id='baseline',label='Baseline',value=45,color='#82b9ff'},{id='current',label='Current',value=current,color='#83dfbf'}}})
end}
