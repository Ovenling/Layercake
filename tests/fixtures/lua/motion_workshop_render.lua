local M=Layercake
local names={'mechanical_odometer','tally_marks','burning_fuse'}
local options={}
for _,family in ipairs{'mechanical','flow','fuse'}do
 for name,variants in pairs(require('workshop_'..family..'_render_options'))do options[name]=variants end
end
return M.composition{width=704,height=464,fps=60,duration_in_frames=480,
 inputs={component=M.inputs.enum{choices=names,default='mechanical_odometer'},
  variant=M.inputs.enum{choices={'default','minimum','custom'},default='default'}},
 setup=function(scene,inputs)
  local o={x=32,y=32,width=640,height=400,at=.5,duration=5.5}
  for k,v in pairs(options[inputs.component][inputs.variant]or{})do o[k]=v end
  local ui=scene.add:with_theme{font_family='DejaVu Sans',mono_family='DejaVu Sans Mono',
   background='#101c2a',surface='#213348',surface_alt='#2c4259',foreground='#f6eee4',
   muted='#b4c5d5',border='#49647c',accent='#dfbc80',info='#8ebeff',warning='#f3cb7b',error='#f1999e',success='#84d7a5'}
  ui[inputs.component](ui,o)
 end}
