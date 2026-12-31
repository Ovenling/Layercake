local M=Layercake
local names={'coin_flip','prize_wheel','radar_scope','git_graph'}
local minima={coin_flip={240,200},prize_wheel={240,240},radar_scope={280,240},git_graph={360,260}}
return M.composition{width=704,height=464,fps=60,duration_in_frames=480,
 inputs={component=M.inputs.enum{choices=names,default='coin_flip'},
  variant=M.inputs.enum{choices={'default','minimum','custom'},default='default'}},
 setup=function(scene,inputs)
  local name=inputs.component
  local o={x=32,y=32,width=640,height=400,at=.5,duration=5.5}
  if inputs.variant=='minimum'then o.width=minima[name][1];o.height=minima[name][2]end
  if inputs.variant=='custom'then
   if name=='coin_flip'then o.result='tails';o.coin_color='#a6c6d4';o.tails_content=function(n,w,h)
    n:rectangle{width=w*2,height=h*2,fill='#a6c6d4'};n:ellipse{x=w*.15,y=h*.15,width=w*.7,height=h*.7,fill='#214c64'}end
   elseif name=='prize_wheel'then o.segments={{id='a',label='Bloom',color='#d68ba0'},{id='b',label='Shine',color='#dcb563'},{id='c',label='Grow',color='#80bda6'}};o.result=2
   elseif name=='radar_scope'then o.targets={{id='one',x=.4,y=-.3,label='ALPHA'},{id='two',x=-.2,y=.6,label='BRAVO'}};o.sweep_color='#ddabf2';o.sweeps=3
   elseif name=='git_graph'then o.lane_spacing=32;o.lanes={{id='main'},{id='side',color='#a3d6c3'}};o.commits={{id='a',lane='main',label='Start'},{id='b',lane='side',parents={'a'},label='Explore'},{id='c',lane='main',parents={'a','b'},label='Merge'}}
   end
  end
  local ui=scene.add:with_theme{font_family='DejaVu Sans',mono_family='DejaVu Sans Mono',
   background='#101c2a',surface='#213348',surface_alt='#2c4259',foreground='#f6eee4',
   muted='#b4c5d5',border='#49647c',accent='#dfbc80',info='#8ebeff',warning='#f3cb7b',error='#f1999e',success='#84d7a5'}
  ui[name](ui,o)
 end}
