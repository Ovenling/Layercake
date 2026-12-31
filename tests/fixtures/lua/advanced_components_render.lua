local M,C=Layercake,Layercake.components
return M.composition{width=600,height=600,fps=60,duration_in_frames=180,inputs={video=M.inputs.string{}},setup=function(scene,inputs)
  local v=M.state(0);v:set{10,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
  C.sankey(scene,{width=180,height=180,padding=10,node_width=10,node_gap=10,
    nodes={{id='a',color='#00ff00'},{id='b',color='#00ff00'},{id='c',color='#0000ff'}},links={{from='a',to='b',value=v+10},{from='a',to='c',value=10}},show_values=false})
  C.gantt_chart(scene,{x=200,width=200,height=180,padding_left=20,padding_right=20,padding_top=20,padding_bottom=20,min=0,max=10,
    tasks={{start=0,finish=10,progress=v/10,color='#00ff00'}}})
  C.treemap(scene,{x=400,width=200,height=180,gap=0,padding=0,header_height=0,items={{id='a',value=10+v,color='#00ff00'},{id='b',value=10,color='#0000ff'}}})
  C.venn_diagram(scene,{x=400,y=200,width=200,height=180,set_opacity=0,highlight_color='#ffff00',sets={{id='a',x=80,y=90,radius=60,color='#00ff00'},{id='b',x=120,y=90,radius=60,color='#0000ff'}},highlight={'a','b'}})
  C.radar_chart(scene,{y=400,width=200,height=200,radius=60,max=10,axes={{id='a'},{id='b'},{id='c'}},series={{values={v,10,10},color='#0000ff'}},fill_opacity=0,show_points=false,legend=false})
  C.box_plot(scene,{x=200,y=400,width=200,height=200,padding_left=0,padding_right=0,padding_top=0,padding_bottom=0,min=0,max=40,grid=false,
    items={{samples={0,1,2,3,4,5,6,7,v+20},color='#ff0000'}}})
  C.filmstrip(scene,{x=400,y=400,width=200,height=160,frame_width=80,frame_height=100,scroll_offset=v/40,playhead=.25+v/10,
    src=inputs.video,times={.25,1.25}})
end}
