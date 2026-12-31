local M=Layercake
local C=M.components.with_theme{foreground='#ffffff',background='#000000',surface='#202020',surface_alt='#303030',accent='#00ff00',info='#0000ff',warning='#ffff00',border='#505050',font_family='DejaVu Sans'}
return M.composition{width=640,height=400,fps=60,duration_in_frames=180,inputs={kind=M.inputs.enum{choices={'math','number','geometry'},default='math'}},setup=function(scene,inputs)
  local kind=inputs.kind
  if kind=='math' then
    C.math_transform(scene,{x=20,y=20,width=600,height=320,font_size=54,show_note=false,easing='linear',steps={{latex=[[\id{x}{\textcolor{red}{x}}+3=9]]},{latex=[[9=\id{x}{\textcolor{red}{x}}+\id{y}{\textcolor{green}{3}}]],at=0,duration=2}}})
  elseif kind=='number' then
    local p=M.state(0);p:set{2,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
    C.number_line(scene,{x=20,y=20,width=600,height=320,min=0,max=2,points={{id='p',value=p,color='#ff0000'}},intervals={{from=.5,to=1.5,color='#0000ff',closed_start=false}},jumps={{from=0,to=2,color='#00ff00',label='+2',at=0,duration=2}}})
  elseif kind=='geometry' then
    local y=M.state(0);y:set{1,at=M.seconds(0),duration=M.seconds(2),easing='linear'}
    C.geometry_board(scene,{x=20,y=20,width=600,height=320,x_min=0,x_max=2,y_min=0,y_max=1,points={{id='A',x=0,y=0},{id='B',x=2,y=0},{id='C',x=1,y=y,color='#ff0000'}},segments={{from='A',to='B'},{from='A',to='C'},{from='B',to='C'}},angles={{from='B',vertex='A',to='C',color='#0000ff'}},perpendiculars={{from='C',line_from='A',line_to='B',color='#00ff00'}}})
  else error('unknown fixture kind') end
end}
