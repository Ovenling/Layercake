local M=Layercake
local C=M.components.with_theme{foreground='#ffffff',background='#000000',surface='#111111',surface_alt='#222222',border='#555555',accent='#00ff00',warning='#ffff00',error='#ff0000',font_family='DejaVu Sans'}
return M.composition{width=640,height=400,fps=60,duration_in_frames=240,inputs={kind=M.inputs.enum{choices={'math','chord','calendar','fractions'},default='math'}},setup=function(scene,inputs)
  if inputs.kind=='math' then
    C.math_derivation(scene,{width=640,height=400,padding=20,row_height=100,note_width=180,font_size=32,steps={{id='a',terms={{id='x',text='x'},' + 1 = 4'},cancel={'x'},cancel_at=0,cancel_duration=2,note='Subtract one'},
      {id='b',terms={'x = ',{type='fraction',numerator='6',denominator='2'}},at=1,duration=.5,note='Divide'}}})
  elseif inputs.kind=='chord' then
    C.chord(scene,{width=640,height=400,radius=150,ring_width=20,angle_gap=3,show_labels=false,ribbon_opacity=1,items={{id='a',color='#00ff00'},{id='b',color='#0000ff'}},links={{from='a',to='b',value=10}}})
  elseif inputs.kind=='calendar' then
    local v=M.state(0);v:set{10,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
    C.calendar_heatmap(scene,{width=640,height=400,start_date='2024-02-27',end_date='2024-03-02',cell_size=30,gap=4,max=10,colors={'#000000','#00ff00'},selected_date='2024-02-29',items={{date='2024-02-29',value=v}}})
  elseif inputs.kind=='fractions' then
    local numerator=M.state('x');numerator:set{'6',at=M.seconds(1)}
    for i,value in ipairs{numerator,'6','g'} do
      C.formula_block(scene,{x=30+(i-1)*200,y=30,width=180,height=180,font_size=48,color='#00ff00',terms={{type='fraction',numerator={{text=value,color='#ff0000'}},denominator={{text='2',color='#0000ff'}}}}})
    end
  end
end}
