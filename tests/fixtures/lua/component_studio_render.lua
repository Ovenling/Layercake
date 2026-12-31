local M = Layercake
local components = {}
local charts = {}

-- Typography
do
  local function clock(fn)return M.state.derived(function(ctx)return fn(ctx.time)end)end
  local function reveal(t,start,duration)return math.max(0,math.min(1,(t-start)/duration))end

  function components.typewriter_text(w, h)
    return{width=w,height=h,padding=math.floor(h*.12),font_size=math.floor(math.min(54,w*.065)),font_weight=600,line_height=math.floor(h*.21),
     text='Ideas take shape.\nOne character at a time.\nThen we begin again.',caret_color='#dfbc80',
     progress=clock(function(t)if t<4.9 then return reveal(t,.15,4.2)end;return 1-reveal(t,5.1,1.6)end)}
  end

  function components.scramble_text(w, h)
    return{width=w,height=h,padding=math.floor(h*.13),font_family='DejaVu Sans Mono',font_size=math.floor(math.min(64,w*.075)),font_weight=600,line_height=math.floor(h*.23),
     text='DECODE THE SIGNAL\nMAKE IT LEGIBLE\nKEEP IT NATIVE',seed='component-studio',rate=14,scramble_color='#85dec5',
     progress=clock(function(t)return reveal(t,.65,5.8)end)}
  end

  function components.text_highlighter(w, h)
    return{width=w,height=h,padding=math.floor(h*.13),font_size=math.floor(math.min(52,w*.058)),font_weight=500,line_height=math.floor(h*.22),
     text='Focus on the essential.\nMake every word count.\nKeep the motion clear.',highlight_height=math.floor(h*.09),highlight_opacity=.65,
     ranges={{id='essential',from=14,to=22,color='#dfbc80',progress=clock(function(t)return reveal(t,.1,1.9)end)},
      {id='count',from=29,to=44,color='#85dec5',progress=clock(function(t)return reveal(t,2,2.1)end)},
      {id='motion',from=54,to=67,color='#8ebeff',progress=clock(function(t)return reveal(t,4.2,2.4)end)}}}
  end

  function components.text_cylinder(w, h)
    return{width=w,height=h,padding=math.floor(h*.1),radius=math.min(w*.29,h*.72),perspective=math.min(w*.29,h*.72)*5,
     font_size=math.floor(math.min(64,h*.17)),min_font_size=20,repeat_count=3,gap=28,line_gap=14,font_weight=700,
     lines={{id='shape',text='SHAPE / MOTION',color='#dfbc80'},
      {id='vector',text='NATIVE / VECTOR',color='#85dec5',phase=18},
      {id='time',text='PURE / TIME',color='#8ebeff',phase=-18}},rotation=clock(function(t)return t*43 end)}
  end
end

-- Statistics
do
  local function clock(fn)return M.state.derived(function(ctx)return fn(ctx.time)end)end
  local function reveal()return clock(function(t)return math.min(1,t/1.2)end)end

  function charts.correlogram(w, h)
    local variables={};for i,name in ipairs{'Reach','Quality','Cost','Speed','Trust'}do variables[i]={id=name,label=name}end
    local matrix={};for i=1,#variables do matrix[i]={};for j=1,#variables do matrix[i][j]=clock(function(t)
     local a=i*.9+.45*math.sin(t*.7+i);local b=j*.9+.45*math.sin(t*.7+j);return math.cos(a-b)
    end)end end
    return{width=w,height=h,variables=variables,matrix=matrix,positive_color='#82b9ff',negative_color='#ef8f92',show_values=true,progress=reveal()}
  end

  function charts.ternary_plot(w, h)
    local points={};for i,name in ipairs{'Alpha','Beta','Gamma','Delta','Epsilon'}do points[i]={id=name,label=name,
     a=clock(function(t)return 1.2+math.sin(t*.8+i*.9)end),
     b=clock(function(t)return 1.2+math.sin(t*.65+i*1.8+1)end),
     c=clock(function(t)return 1.2+math.cos(t*.7+i*1.3)end)}end
    return{width=w,height=h,vertices={{id='a',label='Design'},{id='b',label='Build'},{id='c',label='Research'}},
     points=points,grid_steps=5,radius=6,show_labels=true,progress=reveal()}
  end
end

-- Physical
do
  local function clock(fn)return M.state.derived(function(ctx)return fn(ctx.time or 0)end)end

  function components.camera_aperture(w, h)
    return{width=math.min(w*.64,h*.94),height=h*.96,blades=9,opening=clock(function(t)return .12+.78*(.5+.5*math.sin(t*.8))end),rotation=clock(function(t)return t*3 end),blade_color='#52677d',rim_color='#243548',edge_color='#9aafc3',aperture_color='#0b1420',label='CAMERA / NINE-BLADE IRIS'}
  end
end

-- Controls
do
  local function clock(fn)return M.state.derived(function(ctx)return fn(ctx.time)end)end
  local function wave(t)return .5-.5*math.cos(t*1.2)end

  function components.gradient_legend(w, h)
    return{width=w*.88,height=math.min(h,220),min=-20,max=40,value=clock(function(t)return -20+60*wave(t)end),
     unit=' °C',decimals=1,ticks=7,label='TEMPERATURE',stops={{at=0,color='#4567bd'},{at=.35,color='#83c6dd'},
      {at=.6,color='#f4efbd'},{at=1,color='#db626c'}}}
  end

  function components.color_wheel(w, h)
    return{width=math.min(w,h),height=h,hue=clock(function(t)return(t*58+205)%360 end),
     saturation=clock(function(t)return .45+.4*math.sin(t*.8)^2 end),value=clock(function(t)return .82+.18*math.cos(t*.65)^2 end)}
  end
end

-- Paper
do
  local function phase(speed,offset)return M.state.derived(function(ctx)return .5-.5*math.cos((ctx.time*(speed or 1)+(offset or 0))*math.pi/3)end)end

  function components.folder_files(w, h)
    return{width=math.min(w,590),height=h,progress=phase(.85,.2),accent='#c4aa72',label='STUDIO / WORK IN PROGRESS',
     files={{id='brief',label='01 / THE BRIEF',subtitle='Find the useful question'},{id='research',label='02 / RESEARCH',subtitle='Gather the little discoveries'},{id='draft',label='03 / FIRST DRAFT',subtitle='Make something worth sharing'}}}
  end
end

return require('component_render') {
  components=components, charts=charts,
  frames=240, default='typewriter_text',
}
