local M,C=Layercake,Layercake.components
return M.composition{width=640,height=480,fps=60,duration_in_frames=180,inputs={video=M.inputs.string{}},setup=function(scene,inputs)
  local v=M.state(0);v:set{10,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
  local function mark(n,id) n:set{name=id};return n end
  local s=C.sankey(scene,{x=1000,width=400,height=200,padding=10,node_width=10,node_gap=20,
    nodes={{id='a'},{id='b'},{id='c'}},links={{id='ab',from='a',to='b',value=v+10},{id='ac',from='a',to='c',value=10}}})
  mark(s.parts.by_id.b.shape,'sankey-b');mark(s.parts.by_id.c.shape,'sankey-c');mark(s.parts.links[1],'sankey-link');mark(s.parts.by_id.b.value,'sankey-value')
  C.sankey(scene,{x=1200,nodes={{id='a',column=1},{id='b'}},links={{from='a',to='b',value=10}}})
  local g=C.gantt_chart(scene,{x=1500,width=400,height=240,padding_left=80,padding_right=20,padding_top=20,padding_bottom=20,
    min=0,max=12,row_height=60,row_gap=12,now=v,tasks={{id='a',start=0,finish=4,progress=v/10},{id='b',start=4,finish=v+6,progress=1,depends_on={'a'}},{id='c',start=6,finish=6}}})
  mark(g.parts.by_id.a.progress,'gantt-progress');mark(g.parts.by_id.b.dependency,'gantt-dependency');mark(g.parts.by_id.c.milestone,'gantt-milestone');mark(g.parts.now,'gantt-now')
  local tr=C.treemap(scene,{x=2000,width=200,height=100,gap=0,padding=0,header_height=0,items={{id='a',value=v+10},{id='b',value=10}}})
  mark(tr.parts.by_id.a.shape,'treemap-a');mark(tr.parts.by_id.b.shape,'treemap-b')
  local nested=C.treemap(scene,{x=2200,items={{id='parent',children={{id='leaf',value=10}}},{id='other',value=10}}})
  assert(not pcall(function() nested:set_state{items={{id='parent',value=10}}} end))
  local highlight=M.state{'a'};highlight:set{{'a','b'},at=M.seconds(1)}
  local venn=C.venn_diagram(scene,{x=3500,width=200,height=200,sets={{id='a',x=80,y=100,radius=60},{id='b',x=120,y=100,radius=60}},highlight=highlight,intersections={{id='both',sets={'a','b'},label='Shared'}}})
  mark(venn.parts.highlight,'venn-highlight');mark(venn.parts.intersections[1],'venn-intersection')
  local radar=C.radar_chart(scene,{x=4000,width=200,height=200,radius=50,max=10,axes={{id='a'},{id='b'},{id='c'}},series={{id='one',values={a=v,b=10,c=5}}}})
  mark(radar.parts.points[1][1],'radar-point');mark(radar.parts.series[1],'radar-polygon')
  local numericRadar=C.radar_chart(scene,{x=4200,width=200,height=200,radius=50,max=10,axes={{id=2},{id=1},{id=3}},series={{values={v,10,5}}}})
  mark(numericRadar.parts.points[1][1],'radar-numeric-point')
  local opts={x=4500,width=200,height=200,padding_left=0,padding_right=0,padding_top=0,padding_bottom=0,min=0,max=40,items={{id='group',samples={0,1,2,3,4,5,6,7,v+20}}}}
  local boxes=C.box_plot(scene,opts);mark(boxes.parts.by_id.group.box,'box');mark(boxes.parts.by_id.group.outliers[1],'box-outlier');mark(boxes.parts.by_id.group.median,'box-median')
  local horizontal=C.box_plot(scene,{x=4800,width=200,height=200,padding_left=0,padding_right=0,padding_top=0,padding_bottom=0,orientation='horizontal',min=0,max=10,
    items={{id='group',min=0,q1=2,median=4,q3=6,max=8,outliers={9}}}})
  mark(horizontal.parts.by_id.group.box,'horizontal-box')
  local video=inputs.video
  local film=C.filmstrip(scene,{x=5000,width=400,height=120,frame_width=100,frame_height=70,scroll_offset=v/10,
    playhead=v/10,items={'../presentation/red.png',{id='video',src=video,kind='video',time=1+v/20}}})
  mark(film.parts.items[1].root,'film-first');mark(film.parts.by_id.video.media,'film-video');mark(film.parts.playhead,'film-playhead')
  assert(not pcall(function() film:set_state{items={{id='video',src='changed.mp4',kind='video'}}} end))
  assert(not pcall(function() C.sankey(scene,{nodes={{id='a'},{id='b'}},links={{from='a',to='b',value=1},{from='b',to='a',value=1}}}) end))
  assert(not pcall(function() C.sankey(scene,{nodes={{id='a'},{id='b'}},links={{from='a',to='b',value=-1}}}) end))
  assert(not pcall(function() C.gantt_chart(scene,{tasks={{id='a',depends_on={'b'}},{id='b',depends_on={'a'}}}}) end))
  assert(not pcall(function() C.gantt_chart(scene,{tasks={{start=5,finish=2}}}) end))
  assert(not pcall(function() C.treemap(scene,{items={{id='a',value=1},{id='a',value=2}}}) end))
  assert(not pcall(function() C.venn_diagram(scene,{highlight={'unknown'}}) end))
  assert(not pcall(function() C.radar_chart(scene,{axes={{},{}}}) end))
  assert(not pcall(function() C.box_plot(scene,{items={{min=4,q1=3,median=2,q3=1,max=0}}}) end))
  assert(not pcall(function() C.box_plot(scene,{outlier_capacity=1,items={{min=0,q1=1,median=2,q3=3,max=4,outliers={5,6}}}}) end))
  assert(not pcall(function() C.filmstrip(scene,{src=video,times={3}}) end))
end}
