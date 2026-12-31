local M,C=Layercake,Layercake.components
return M.composition{width=400,height=300,fps=60,duration_in_frames=180,setup=function(scene)
  local v=M.state(0);v:set{100,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
  C.histogram(scene,{animate=false,width=190,height=150,x=0,y=0,bins={0,50,100},samples={v},max_count=1,color='#00ff00',show_values=false,grid=false})
  C.scatter_plot(scene,{x=200,width=200,height=150,points={{x=v,y=50,size=20,color='#ff0000'}},show_labels=false,grid=false})
  C.audio_visualizer(scene,{x=20,y=180,width=150,height=100,count=3,values={v/100,.5,1-v/100},color='#0000ff',show_labels=false,gap=10})
  C.media_carousel(scene,{x=200,y=170,width=180,height=120,card_width=100,card_height=80,index=1+v/100,visible_items=1,show_captions=false,items={
    '../presentation/green.png',
    {content=function(n) n:rectangle{width=100,height=80,fill='#00ffff'} end}}})
end}
