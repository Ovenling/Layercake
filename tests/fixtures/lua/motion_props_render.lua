local M=Layercake
local names={'gesture_demonstrator','keyboard_visualizer','voice_note',
 'paper_shredder',
 'playing_card_hand','dice_roll','galton_board'}
return M.composition{width=704,height=464,fps=60,duration_in_frames=480,
 inputs={component=M.inputs.enum{choices=names,default='paper_shredder'},
  variant=M.inputs.enum{choices={'default','minimum','custom','tkl','full','iso_tkl','iso','compact','split','card','vertical','minimal'},default='default'}},
 setup=function(scene,inputs)
  local options={x=32,y=32,width=640,height=400,at=.5,duration=5.5}
  if inputs.variant=='minimum'then options.width=inputs.component=='keyboard_visualizer'and 480 or 320;options.height=320 end
  if inputs.variant~='default'and inputs.variant~='minimum'and inputs.variant~='custom'then options.layout=inputs.variant end
  if inputs.variant=='custom'then
   if inputs.component=='paper_shredder'then
    options.content=function(parent,w,h)
     parent:rectangle{width=w,height=h,fill='#ff2438'}
     parent:ellipse{x=w*.32,y=h*.17,width=h*.48,height=h*.48,fill='#46e3bb'}
     parent.add:number_display{value=42,x=w*.25,y=h*.60,width=w*.5,height=h*.22}
    end
   elseif inputs.component=='dice_roll'then options.results={6}
   elseif inputs.component=='galton_board'then options.bias=1;options.seed=78;options.balls=12
   elseif inputs.component=='gesture_demonstrator'then options.kind='rotate';options.angle=240
   elseif inputs.component=='keyboard_visualizer'then options.presses={{at=1,duration=2,'Control','C'}};options.font_weight=800;options.secondary_color='#3f2d58'
   elseif inputs.component=='voice_note'then options.samples={1,0,-1,0,.5,-.5};options.transcript='A short note, right on time.'
   elseif inputs.component=='playing_card_hand'then options.cards={{id='one',rank='A',suit='hearts'}}
   end
  end
  local ui=scene.add:with_theme{font_family='DejaVu Sans',mono_family='DejaVu Sans Mono',
   background='#101c2a',surface='#213348',surface_alt='#2c4259',foreground='#f6eee4',
   muted='#b4c5d5',border='#49647c',accent='#dfbc80',info='#8ebeff',warning='#f3cb7b',error='#f1999e',success='#84d7a5'}
  ui[inputs.component](ui,options)
 end}
