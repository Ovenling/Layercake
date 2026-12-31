
return function(M,H,UI)
local U,ease,mix,icon=UI.U,UI.ease,UI.mix,UI.icon
local pi,cos,sin=math.pi,math.cos,math.sin
local ink='#132139'
local function border(col,w) return {stroke=col,stroke_width=w or 1.5} end
local function left(weight) return {text_align='left',font_weight=weight or 600} end
local function stroke(v) return {stroke=v.accent} end
local function panel(g,t,w,h)
  g:rect('shadow',8,13,w-16,h-18,t.shadow,24,{opacity=.42})
  g:rect('panel',8,5,w-16,h-18,t.surface,24,border(t.border))
end
local function single(value,key,default,limit)
  local s=U.string(value,key,default)
  assert(s:find('%S') and not s:find('[\r\n]') and utf8.len(s)<=limit,key..' must be one short line')
  return s
end
local function point(v) return v.pointer end
local function grid(g,x,y,w,h)
  local lines={}
  for i=x,x+w,28 do lines[#lines+1]=('M%d %d v%d'):format(i,y,h) end
  for i=y,y+h,28 do lines[#lines+1]=('M%d %d h%d'):format(x,i,w) end
  g:path('grid',table.concat(lines,' '),nil,border('#10B6CFEE',1))
end

-- The primary tool opens a second ring. The same path drives both the pen
-- tip and the length of the ink, so a scrub always lands on the stroke.
local tools={'paintbrush','eraser','hand','mouse-pointer-2','shapes','type','pipette','pen-tool'}
local function wedge()
  local a=pi/8-.023
  local c,s=cos(a),sin(a)
  return ('M%g %g L%g %g A148 148 0 0 1 %g %g L%g %g A61 61 0 0 0 %g %gZ')
    :format(61*c,-61*s,148*c,-148*s,148*c,148*s,61*c,61*s,61*c,-61*s)
end
local brushStroke
local function penPath()
  if brushStroke then return brushStroke end
  brushStroke=M.path():move_to(142,301):cubic_to(205,264,283,94,336,150)
    :cubic_to(388,205,205,367,351,320):cubic_to(507,262,566,144,636,182)
    :cubic_to(705,216,549,318,521,302):cubic_to(489,284,652,243,693,247)
  return brushStroke
end
H.named('radial_menu',UI.builder(828,474,{sizes=true,choice=true,color=true},
  function(s,v,t)
    local p=v.p
    local sizes=U.array(s.sizes==nil and {4,9,16,24} or s.sizes,'sizes',2,5)
    for _,n in ipairs(sizes) do U.integer(n,'brush size',nil,1,32) end
    v.sizes=sizes
    v.choice=U.integer(s.choice,'choice',math.min(#sizes,3),1,#sizes)
    v.color=U.color(s.color,v.accent)
    v.open=ease(p,.065,.205)-ease(p,.62,.71)
    v.over=ease(p,.21,.315)
    v.more=ease(p,.29,.425)-ease(p,.60,.68)
    v.highlight=ease(p,.425,.54)
    v.draw=ease(p,.744,.985)
    local theta=(v.choice-(#sizes+1)/2)*.305
    local x,y=322+222*cos(theta),231+222*sin(theta)
    local toChoice=ease(p,.355,.53)
    local px=mix(322+113*v.over,x,toChoice)
    local py=mix(231,y,toChoice)
    local tip=penPath():sample(v.draw)
    local move=ease(p,.621,.744)
    v.pointer={x=mix(px,tip.x,move),y=mix(py,tip.y,move),
      press=ease(p,0,.065)-ease(p,.59,.625)+ease(p,.716,.75)-ease(p,.96,1)}
  end,
  function(g,t,first)
    panel(g,t,828,474)
    grid(g,36,36,756,392)
    g:path('sample',penPath(),nil,{stroke=t.accent,stroke_width=1},function(v)
      return {trim_end=v.draw,opacity=v.draw>0 and 1 or 0,stroke_width=v.sizes[v.choice],stroke=v.color}
    end)
    local label=g:group('status',{x=34,y=28})
    label:rect('status_bg',0,0,164,41,t.background,13,border(t.border,1))
    icon(label,'brush','paintbrush',23,20,20,t.accent,stroke)
    label:text('size','',44,0,112,41,16,t.foreground,left(),function(v)
      return {text=v.p<.60 and 'Brushes' or ('Brush  %d px'):format(v.sizes[v.choice])}
    end)
    g:circle('press',322,231,14,t.accent,nil,function(v)
      return {fill=v.accent,opacity=(1-v.open)*(1-ease(v.p,.20,.21))*.65}
    end)
    local menu=g:group('menu',{x=322,y=231},function(v)
      return {scale=.3+.7*v.open,opacity=v.open}
    end)
    menu:circle('halo',0,0,158,t.shadow,{opacity=.66})
    menu:circle('rim',0,0,153,t.background,border(t.border))
    for i,symbol in ipairs(tools) do
      local a=(i-1)*pi/4
      local sector=menu:group('tool_'..i,{rotation=(i-1)*45})
      sector:path('sector_'..i,wedge(),t.surface_alt,nil,i==1 and function(v)
        return {fill=v.over>.5 and v.accent or t.surface_alt}
      end or nil)
      icon(menu,'glyph_'..i,symbol,104*cos(a),104*sin(a),32,t.foreground,i==1 and function(v)
        return {stroke=v.over>.5 and ink or t.foreground}
      end or nil)
    end
    menu:circle('hub',0,0,55,t.surface,border(t.border))
    menu:text('tool','',-50,-21,100,42,18,t.foreground,nil,function(v)
      return {text=v.highlight>.45 and v.sizes[v.choice]..' px' or v.over>.5 and 'Brush' or 'Tools'}
    end)
    for i=1,#first.sizes do
      local a=(i-(#first.sizes+1)/2)*.305
      local item=menu:group('item_'..i,nil,function(v)
        local r=144+78*v.more
        return {x=r*cos(a),y=r*sin(a),scale=.6+.4*v.more,opacity=v.more}
      end)
      item:circle('swatch_'..i,0,0,29,t.surface,border(t.border),function(v)
        return {fill=v.choice==i and v.highlight>.5 and v.color or t.surface_alt}
      end)
      item:circle('dot_'..i,0,0,2,t.foreground,nil,function(v)
        local d=v.sizes[i]
        return {x=-d/2,y=-d/2,width=d,height=d,fill=i==v.choice and v.highlight>.5 and ink or t.foreground}
      end)
    end
    UI.pointer(g,'pointer',point)
  end,{'sizes'}))

local axes={
  {label='Weight',min=100,max=900,suffix=''},
  {label='Width',min=60,max=140,suffix='%'},
  {label='Slant',min=-20,max=0,suffix='°'},
}
H.named('variable_font_inspector',UI.builder(808,474,
  {text=true,family=true,weight=true,stretch=true,slant=true},
  function(s,v,t,initial)
    if s==initial then
      local text=single(s.text,'text','Forma',60)
      local family=single(s.family,'family','Inter Variable',160)
      -- Reserve enough room at the widest and heaviest combination, so the
      -- preview keeps one point size while the width slider is scrubbed.
      v.specimen=M.text.fit_text(text,{font_family=family,font_weight=900,
        width=474,height=162,min_font_size=8,max_font_size=130,max_lines=1,wrap='none'})
      assert(v.specimen.text==text,'sample text must fit the preview')
      v.family=M.text.shapes(text,{font_family=family,font_weight=400,font_size=24}).font_family
    end
    local p=v.p
    v.axes={
      U.number(s.weight,'weight',300+560*ease(p,.06,.249)-140*ease(p,.25,.32),100,900),
      U.number(s.stretch,'stretch',100-34*ease(p,.419,.536)+50*ease(p,.536,.649),60,140),
      U.number(s.slant,'slant',-16*ease(p,.756,.944),-20,0),
    }
    v.knobs={}
    for i,axis in ipairs(axes) do
      v.axes[i]=math.floor(v.axes[i]+.5)
      v.knobs[i]=mix(204,656,(v.axes[i]-axis.min)/(axis.max-axis.min))
    end
    local w,slope=ease(p,.328,.41),ease(p,.651,.75)
    v.pointer={x=mix(mix(v.knobs[1],v.knobs[2],w),v.knobs[3],slope),
      y=288+57*(w+slope)+9*ease(p,.96,1),
      press=ease(p,.015,.058)-ease(p,.31,.34)+ease(p,.399,.42)-ease(p,.635,.66)
            +ease(p,.727,.758)-ease(p,.944,.978)}
  end,
  function(g,t,first)
    panel(g,t,808,474)
    icon(g,'type','type',55,44,27,t.accent,stroke)
    g:text('title','Variable type',83,24,260,40,23,t.foreground,left(700))
    g:text('family','',412,24,340,40,17,t.muted,{text_align='right',font_weight=500},
      function()return {text=first.family}end)
    g:rect('proof',36,80,736,166,t.background,18)
    for i,y in ipairs{117,208} do
      g:path('guide_'..i,'M55 '..y..' h698',nil,
        {stroke=t.border,stroke_width=1,stroke_dash_array='4 5',opacity=.52})
    end
    local preview=g:group('preview',{x=404,y=161},function(v)
      return {scale_x=v.axes[2]/100,skew_x=v.axes[3]}
    end)
    preview:text('specimen',first.specimen.text,-245,-81,490,162,first.specimen.font_size,t.foreground,
      {font_family=first.family},function(v)return {font_weight=v.axes[1]}end)
    for i,a in ipairs(axes) do
      local y=288+(i-1)*57
      g:text('axis_'..i,a.label,50,y-22,143,44,19,t.foreground,left(550))
      g:rect('track_'..i,204,y-3,452,6,t.border,3)
      g:rect('amount_'..i,204,y-3,1,6,t.accent,3,nil,function(v)
        return {width=math.max(.01,v.knobs[i]-204),fill=v.accent}
      end)
      g:circle('knob_'..i,204,y,11,t.foreground,border(t.background,2),function(v)
        return {x=v.knobs[i]-11}
      end)
      g:rect('field_'..i,688,y-18,76,36,t.background,9)
      g:text('value_'..i,'',688,y-18,76,36,17,t.foreground,{font_family=t.mono_family},function(v)
        return {text=v.axes[i]..a.suffix}
      end)
    end
    UI.pointer(g,'pointer',point)
  end,{'text','family'}))
end
