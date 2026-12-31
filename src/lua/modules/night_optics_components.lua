
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local common={x=true,y=true,width=true,height=true,opacity=true,name=true,layer_id=true}

local function layout(o,kind,allowed)
  for key in pairs(o) do
    assert(common[key] or allowed[key],'unsupported '..kind..' option: '..tostring(key))
  end
  local id=o.layer_id
  if id==nil then id=o.name end
  if id~=nil then
    id=U.string(id,'layer_id')
    assert(#id<=256 and not id:find('%z'),'layer_id must be at most 256 bytes without NUL')
  end
  return {x=U.number(o.x,'x',0,-1e9,1e9),y=U.number(o.y,'y',0,-1e9,1e9),
    width=U.number(o.width,'width',960,1,16384),height=U.number(o.height,'height',420,1,16384),
    opacity=U.number(o.opacity,'opacity',1,0,1),layer_id=id}
end

local function transparent(color) return '#00'..color:sub(-6) end
local function halo(color)
  return ('radial-gradient(%s 0%%, %s 100%%)'):format(color,transparent(color))
end
local function wave(phase) return .5-.5*math.cos(2*math.pi*phase) end

H.named('lens_ghosts',function(parent,o,theme)
  return M._component_in_context(parent,function()
    local box=layout(o,'lens_ghosts',{center_x=true,center_y=true,angle=true,period=true,
      reach=true,ghosts=true,strength=true,color=true,accent=true})
    local w,h=box.width,box.height
    local x=U.number(o.center_x,'center_x',.68,0,1)*w
    local y=U.number(o.center_y,'center_y',.48,0,1)*h
    local angle=U.number(o.angle,'angle',-9,-360,360)
    local period=U.number(o.period,'period',2.4,.05,1e6)
    local reach=U.number(o.reach,'reach',.95,.05,2)*w
    local count=U.integer(o.ghosts,'ghosts',4,0,8)
    local strength=U.number(o.strength,'strength',1,0,1)
    local color=U.color(o.color,'#ff448f')
    local accent=U.color(o.accent,'#83b6ff')
    local pulse=M.state.time():map(function(t) return wave(t/period) end)
    local root=(parent.root or parent):group(box)
    local clip=root:clip{width=w,height=h}
    local axis=clip:group{x=x,y=y,rotation=angle,anchor_x=0,anchor_y=0}
    local unit=math.min(w,h)
    local span=reach*(.58+.42*pulse)
    local bloom=axis:ellipse{x=-.33*unit,y=-.33*unit,width=.66*unit,height=.66*unit,
      gradient=halo(color),opacity=strength*(.16+.46*pulse)}
    local function streak(height,tint,opacity)
      -- Stretch the circle and its gradient together so the short edge fades to zero.
      return axis:ellipse{x=-unit/2,y=-unit/2,width=unit,height=unit,anchor_x=unit/2,anchor_y=unit/2,
        scale_x=span/unit,scale_y=height,gradient=halo(tint),opacity=opacity}
    end
    local haze=streak(.186,color,strength*(.27+.57*pulse))
    local beam=streak(.034,'#ffe2ed',strength*(.29+.63*pulse))
    local core=axis:ellipse{x=-.051*unit,y=-.051*unit,width=.102*unit,height=.102*unit,
      gradient=halo('#fff4ef'),opacity=strength*(.51+.49*pulse)}
    local ghosts={}
    for i=1,count do
      local fraction=i/(count+1)
      local size=unit*(.049+.13*fraction)
      local oppositeX=x+(w-2*x)*(1.05+.24*fraction)*fraction
      local oppositeY=y+(h-2*y)*(1.05+.24*fraction)*fraction
      ghosts[i]=clip:ellipse{x=oppositeX-size/2+.075*w*(fraction-.5)*pulse,
        y=oppositeY-size/2+(.04+.10*fraction)*h,
        width=size,height=size,gradient=halo(i%2==0 and color or accent),
        opacity=strength*(.23+.38*pulse)*(1-.46*fraction)}
    end
    return {root=root,parts={core=core,beam=beam,bloom=bloom,haze=haze,ghosts=ghosts},
      layout={width=w,height=h,center_x=x,center_y=y}}
  end)
end)

H.named('bokeh_drift',function(parent,o,theme)
  return M._component_in_context(parent,function()
    local box=layout(o,'bokeh_drift',{count=true,seed=true,speed=true,palette=true,softness=true})
    local w,h=box.width,box.height
    local count=U.integer(o.count,'count',25,1,64)
    local seed=U.integer(o.seed,'seed',41,0,65535)
    local speed=U.number(o.speed,'speed',.65,-5,5)
    local softness=U.number(o.softness,'softness',.65,0,1)
    local palette={}
    local colors=o.palette
    if colors==nil then colors={'#ff68b0','#ffa865','#8c8cff','#49e6dc','#ffc1dd'} end
    for i,color in ipairs(U.array(colors,'palette',1,16)) do palette[i]=U.color(color) end
    local random=seed+1
    local function nextRandom()
      random=(random*48271)%2147483647
      return random/2147483647
    end
    local root=(parent.root or parent):group(box)
    local clip=root:clip{width=w,height=h}
    local time=M.state.time()
    local lights={}
    local unit=math.min(w,h)
    for i=1,count do
      local depth=.22+.78*(i-.5)/count
      local position=nextRandom()
      local vertical=.10+.80*nextRandom()
      local diameter=unit*(.035+.18*depth)*(.58+.55*nextRandom())
      local phase=nextRandom()
      local color=palette[(i-1)%#palette+1]
      local clock=time:map(function(t) return speed*t*(.12+.28*depth) end)
      local x=clock:map(function(t) return (w+2*diameter)*((position+t)%1)-1.5*diameter end)
      local y=clock:map(function(t) return vertical*h-diameter*.5+.053*h*math.sin(2*math.pi*(phase+t)) end)
      local opacity=clock:map(function(t) return (.46+.54*wave(phase+t))*(.32+.37*depth) end)
      local gradient=('radial-gradient(%s %.3f%%, %s 100%%)'):format(color,72-61*softness,transparent(color))
      lights[i]=clip:ellipse{x=x,y=y,width=diameter,height=diameter,gradient=gradient,opacity=opacity}
    end
    return {root=root,parts={lights=lights},layout={width=w,height=h,count=count}}
  end)
end)

H.named('phosphor_title',function(parent,o,theme)
  return M._component_in_context(parent,function()
    local box=layout(o,'phosphor_title',{text=true,font_family=true,font_size=true,font_weight=true,
      color=true,accent=true,rows=true,period=true,duty=true})
    local w,h=box.width,box.height
    local text=U.string(o.text,'text','NIGHT SIGNAL')
    assert(#text<=4096 and text:find('%S') and not text:find('[%z\r\n]') and
      not text:find('\u{2028}',1,true) and not text:find('\u{2029}',1,true),
      'text must be one nonempty line of at most 4096 bytes')
    local family=U.string(o.font_family,'font_family',theme.font_family)
    assert(family:find('%S') and not family:find('%z'),'font_family must be nonempty')
    local font={font_family=family,font_size=U.integer(o.font_size,'font_size',190,1,512),
      font_weight=U.integer(o.font_weight,'font_weight',900,1,1000)}
    local color=U.color(o.color,'#fa389a')
    local accent=U.color(o.accent,'#ffc4e7')
    local rows=U.integer(o.rows,'rows',18,3,32)
    local duty=U.number(o.duty,'duty',.45,.12,.85)
    local period=U.number(o.period,'period',.82,.05,1e6)
    local shape=M.text.shapes(text,font)
    local b=shape.ink_bounds
    assert(#shape.glyphs<=256 and b.width>0 and b.height>0,'text must have 1 to 256 visible shaped graphemes')
    local scale=math.min(w*.90/b.width,h*.63/b.height)
    local x=w/2-(b.x+b.width/2)*scale
    local y=h/2-(b.y+b.height/2)*scale
    local pitch=b.height/rows
    local travel=M.state.time():map(function(t) return pitch*((t/period)%1) end)
    local start=b.y-pitch+travel
    local stops={}
    local clear=transparent(color)
    local function stop(c,fraction)
      stops[#stops+1]=('%s %.6f%%'):format(c,100*fraction/(rows+2))
    end
    for row=0,rows+1 do
      stop(clear,row)
      stop(color,row+.12*duty)
      stop(accent,row+.42*duty)
      stop(color,row+.80*duty)
      stop(clear,row+duty)
    end
    local root=(parent.root or parent):group(box)
    local outline=root:path{data=shape.path,x=x,y=y,scale=scale,fill='#00000000',
      stroke=color,stroke_width=pitch*.13,opacity=.54}
    local ink=root:path{data=shape.path,x=x,y=y,scale=scale,
      gradient='linear-gradient('..table.concat(stops,', ')..')',
      gradient_start_x=b.x,gradient_end_x=b.x,gradient_start_y=start,
      gradient_end_y=start+(rows+2)*pitch}
    return {root=root,parts={outline=outline,ink=ink},layout={width=w,height=h,rows=rows}}
  end)
end)
end
