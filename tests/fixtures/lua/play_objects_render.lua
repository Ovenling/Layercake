local M=Layercake
local names={'coin_flip','prize_wheel'}
local current,kind,variant
return M.composition{width=704,height=464,fps=60,duration_in_frames=480,
 inputs={component=M.inputs.enum{choices=names,default='coin_flip'},variant=M.inputs.enum{choices={'default','minimum','custom','maximum','capacity','empty'},default='default'}},
 setup=function(scene,inputs)
  kind,variant=inputs.component,inputs.variant
  local o={x=32,y=32,width=640,height=400,at=.5,duration=5.5}
  if variant=='minimum' or variant=='capacity'then o.width=240;o.height=kind=='coin_flip'and 200 or 240 end
  if variant=='custom'then
   if kind=='coin_flip'then o.result='tails';o.coin_color='#a6c6d4';o.tails_content=function(n,w,h)n:rectangle{width=w*2,height=h*2,fill='#a6c6d4'};n:ellipse{x=w*.15,y=h*.15,width=w*.7,height=h*.7,fill='#214c64'}end
   elseif kind=='prize_wheel'then o.segments={{id='a',label='Bloom',color='#d68ba0'},{id='b',label='Shine',color='#dcb563'},{id='c',label='Grow',color='#80bda6'}};o.result=2
   end
  elseif variant=='maximum' or variant=='capacity'then
   if kind=='coin_flip'then o.turns=20;o.result='tails';o.coin_size=o.height*.6
   elseif kind=='prize_wheel'then o.segments={};for i=1,24 do o.segments[i]={id=tostring(i),label=('P%02d'):format(i)}end;o.result=24
   end
  elseif variant=='empty'then
   if kind=='prize_wheel'then o.segments={{id='a',label='A'},{id='b',label='B'}}
   else o.turns=0;o.arc_height=0 end
  end
  current=M.components[kind](scene,o)
 end}
