local M=Layercake
local C=M.components.with_theme{background='#000000',foreground='#ffffff',muted='#ffffff',surface='#101010',surface_alt='#202020',border='#555555',accent='#00ff00',success='#00ff00',error='#ff0000',info='#0000ff',warning='#ffff00',font_family='DejaVu Sans'}
return M.composition{width=640,height=400,fps=60,duration_in_frames=180,
  inputs={kind=M.inputs.enum{choices={'sunburst','full_ring','swimlane','candlestick'},default='sunburst'}},setup=function(scene,inputs)
    local v=M.state(0);v:set{10,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
    if inputs.kind=='sunburst' or inputs.kind=='full_ring' then
      C.sunburst_chart(scene,{x=200,y=80,width=240,height=240,radius=100,inner_radius=50,ring_gap=0,angle_gap=0,show_center=false,show_labels=false,
        items=inputs.kind=='full_ring' and {{id='one',value=1,color='#00ff00'}} or {{id='a',value=10+v,color='#00ff00'},{id='b',value=10,color='#0000ff'}}})
    elseif inputs.kind=='swimlane' then
      C.swimlane_diagram(scene,{x=20,y=80,width=600,height=240,lane_header_size=100,node_width=100,node_height=50,lanes={'Person','Service'},
        nodes={{id='a',lane='Person',column=1,label='Send',kind='start',fill='#00ff00',color='#000000'},{id='b',lane='Service',column=2,label='Work',kind='decision',fill='#00ff00',color='#000000'},{id='c',lane='Person',column=3,label='Done',kind='end',fill='#00ff00',color='#000000'}},
        edges={{id='ab',from='a',to='b',progress=v/10,color='#0000ff'},{id='bc',from='b',to='c',progress=v/10,color='#0000ff'}}})
    else
      C.candlestick_chart(scene,{width=640,height=400,padding_left=40,padding_right=20,padding_top=20,padding_bottom=40,min=0,max=30,visible_count=3,body_width=40,grid=false,
        show_volume=true,volume_height=80,volume_gap=20,volume_max=30,items={{id='a',open=10,high=20,low=5,close=10+v,volume=10+v},{id='b',open=20,high=25,low=5,close=10,volume=20},{id='c',open=15,high=20,low=10,close=15,volume=30}},
        indicators={{id='mean',kind='sma',period=2,color='#ffffff'}}})
    end
  end}
