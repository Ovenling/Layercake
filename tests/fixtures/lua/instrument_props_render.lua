local M=Layercake
return M.composition{width=704,height=464,fps=60,duration_in_frames=480,
 inputs={component=M.inputs.enum{choices={'speed_gauge','hourglass','dashed_outline'},default='speed_gauge'},
  variant=M.inputs.enum{choices={'default','custom','frozen','offset','reverse','reverse_offset','baseline','empty','invisible','moving','soft_union','soft_baseline','wide_marks','bright_marks','solid_marks','stable_union','smooth_corner','tiny','open_line','open_curve','open_faint','open_text','open_scaled','open_color_alpha','open_masked'},default='default'}},
 setup=function(scene,inputs)
  local ui=scene.add:with_theme{font_family='DejaVu Sans',foreground='#f6eee4',surface='#213348',accent='#84d7a5'}
  local name,variant=inputs.component,inputs.variant
  if name=='speed_gauge'then
   local o={x=32,y=32,width=640,height=400,value=M.state.derived(function(ctx)return 110+100*math.sin(ctx.time)end)}
   if variant=='custom'then o.start_angle=180;o.sweep_angle=180;o.max=300;o.unit='mph';o.needle_color='#8ebeff' end
   ui:speed_gauge(o)
  elseif name=='hourglass'then
   local o={x=232,y=32,width=240,height=400,at=0,duration=6}
   if variant=='custom'then o.sand_color='#f095af';o.frame_color='#8ebeff';o.progress=.25 end
   ui:hourglass(o)
  else
   local o={x=32,y=32,width=640,height=400,color='#ff6633',stroke_width=12}
   if variant=='frozen'then o.speed=0 end
   if variant=='offset'then o.speed=0;o.dash_offset=72 end
   if variant=='reverse'then o.speed=-36 end
   if variant=='reverse_offset'then o.speed=0;o.dash_offset=-72 end
   if variant=='custom'then o.dash_length=6;o.gap_length=12;o.stroke_width=8;o.color='#84dfba' end
   if variant=='wide_marks'then o.dash_width=6 end
   if variant=='bright_marks'then o.dash_color='#ffffff' end
   if variant=='solid_marks'then o.gap_length=0 end
   local moving=variant=='moving'
   local alpha=variant=='invisible'and 0 or 1
   local soft=variant=='soft_union'or variant=='soft_baseline'
   o.children={
    M.add:rectangle{ref='one',x=80,y=100,width=220,height=140,radius=18,fill='#2a7fbe',opacity=soft and .2 or alpha},
    M.add:rectangle{ref='two',x=moving and M.state.derived(function(ctx)return 200+35*math.sin(ctx.time)end)or 200,
     y=150,width=200,height=140,radius=18,fill='#2a7fbe',opacity=alpha},
    M.add:path{ref='hole',data='M 440 90 L 560 90 L 560 210 L 440 210 Z M 465 115 L 465 185 L 535 185 L 535 115 Z',fill='#2a7fbe',opacity=alpha},
    M.add:battery_indicator{ref='battery',x=430,y=285,width=180,height=85,charge=.65,opacity=alpha},
   }
   if variant=='stable_union'then
    o.speed=0
    o.children={M.add:rectangle{x=80,y=100,width=300,height=180,radius=30,fill='#2a7fbe'},
     M.add:ellipse{x=M.state.derived(function(ctx)return 260+ctx.time*35 end),y=180,width=180,height=150,fill='#2a7fbe'}}
   end
   if variant=='smooth_corner'then
    o.speed=0;o.gap_length=0;o.stroke_width=14
    o.children={M.add:rectangle{x=100,y=100,width=320,height=180,radius=45,fill='#2a7fbe'}}
   end
   if variant=='tiny'then o.children={M.add:rectangle{x=120,y=120,width=1,height=1,fill='#2a7fbe'}}end
   if variant:match('^open_')then
    o.stroke_width=16;o.dash_width=4;o.dash_length=18;o.gap_length=12;o.speed=30
    o.children={M.add:path{data=variant=='open_curve'and'M 100 280 C 220 50 400 370 520 100'or'M 100 200 L 500 200',
     fill='#00000000',stroke='#2a7fbe',stroke_width=12,stroke_cap='round',opacity=variant=='open_faint'and .2 or 1}}
    if variant=='open_text'then o.children[2]=M.add:text{x=80,y=10,width=400,height=70,text='DISTANT TEXT',font_size=40,color='#ffffff'}end
    if variant=='open_scaled'then o.children[1]=M.add:path{data='M 50 100 L 250 100',scale=2,fill='#00000000',
     stroke='#2a7fbe',stroke_width=6,stroke_cap='round'}end
    if variant=='open_color_alpha'then o.children[1]=M.add:path{data='M 100 200 L 500 200',fill='#00000000',
     stroke='#332a7fbe',stroke_width=12,stroke_cap='round'}end
    if variant=='open_masked'then o.children={M.add:mask{width=640,height=400,mode='add',children=o.children}}end
   end
   if variant=='open_masked'then ui:mask{width=260,height=400,children={M.add:dashed_outline(o)}};return end
   if variant=='empty'then o.children={}end
   if variant=='baseline'or variant=='soft_baseline'then o.color=nil;o.stroke_width=nil;ui:group(o)else ui:dashed_outline(o)end
  end
 end}
