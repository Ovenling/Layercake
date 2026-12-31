
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local options={text=true,x=true,y=true,width=true,height=true,font_size=true,font_family=true,font_weight=true,
  color=true,opacity=true,start=true,duration=true,name=true,layer_id=true,
  stroke_width=true,guide_opacity=true}
local clear='#00000000'

local function identifier(value,key,default)
  if value==nil and default==nil then return nil end
  local id=U.string(value,key,default)
  assert(#id<=256 and not id:find('%z'),key..' must be at most 256 bytes without NUL')
  return id
end

local function titleOptions(o,theme)
  for key in pairs(o) do
    assert(options[key],'unsupported trace_title option: '..tostring(key))
  end
  local family=identifier(o.font_family,'font_family',theme.font_family)
  assert(family and family:find('%S'),'font_family must be nonempty')
  local name=identifier(o.name,'name')
  local layer=identifier(o.layer_id,'layer_id')
  local paint=U.string(o.color,'color',theme.accent)
  assert(not paint:find('%z'),'color must not contain NUL')
  return {x=U.number(o.x,'x',0,-1e9,1e9),y=U.number(o.y,'y',0,-1e9,1e9),
    width=U.number(o.width,'width',720,1,100000),height=U.number(o.height,'height',200,1,100000),
    opacity=U.number(o.opacity,'opacity',1,0,1),layer_id=layer or name,
    start=U.number(o.start,'start',0,0,1e9),duration=U.number(o.duration,'duration',1.4,.001,1e9),
    color=M.text._math_color(paint),font={font_family=family,
      font_size=U.integer(o.font_size,'font_size',112,1,512),
      font_weight=U.integer(o.font_weight,'font_weight',800,1,1000)}}
end

local function fitTitle(value,title)
  local text=U.string(value,'text')
  assert(#text<=4096 and text:find('%S') and not text:find('[%z\r\n]') and
    not text:find('\u{2028}',1,true) and not text:find('\u{2029}',1,true),
    'text must be one nonempty line of at most 4096 bytes')
  local shape=M.text.shapes(text,title.font)
  local b=shape.ink_bounds
  assert(#shape.glyphs<=256,'text exceeds 256 graphemes')
  assert(b.width>0 and b.height>0,'text must have visible glyph outlines')
  local scale=math.min(1,title.width*.88/b.width,title.height*.8/b.height)
  return {path=shape.path,scale=scale,
    x=title.width/2-(b.x+b.width/2)*scale,y=title.height/2-(b.y+b.height/2)*scale,
    width=b.width*scale,height=b.height*scale}
end

local function titleRoot(parent,title)
  parent=parent.root or parent
  return parent:group{x=title.x,y=title.y,width=title.width,height=title.height,
    opacity=title.opacity,layer_id=title.layer_id}
end

local function titleLayout(title,ink)
  return {width=title.width,height=title.height,ink_width=ink.width,ink_height=ink.height}
end

local function progress(title)
  local finish=title.start+title.duration
  return M.state.time():map(function(time,ctx)
    -- Local time may be the difference of two decimal sequence times.
    local tolerance=8*2^-52*math.max(math.abs(time),math.abs(ctx.global_time or time))
    if time<=title.start+tolerance then return 0 end
    if time>=finish-tolerance then return 1 end
    return (time-title.start)/title.duration
  end)
end

local function traceTitle(parent,o,theme)
  local title=titleOptions(o,theme)
  local stroke=U.number(o.stroke_width,'stroke_width',2.5,.1,128)
  local guideOpacity=U.number(o.guide_opacity,'guide_opacity',.24,0,1)
  local ink=fitTitle(o.text,title)
  local phase=progress(title)
  local root=titleRoot(parent,title)
  local function outline(width,opacity,trim)
    return root:path{data=ink.path,x=ink.x,y=ink.y,scale=ink.scale,fill=clear,
      stroke=title.color,stroke_width=width/ink.scale,stroke_cap='round',stroke_join='round',
      opacity=opacity,trim_end=trim}
  end
  local parts={}
  parts.guide=outline(stroke,phase:map(function(p) return guideOpacity*(1-p) end),1)
  -- One trim spans all contours, including the inner contours of counters.
  parts.glow=outline(stroke*3,phase:map(function(p) return p>0 and .22 or 0 end),phase)
  parts.trace=outline(stroke,phase:map(function(p) return p>0 and 1 or 0 end),phase)
  return {root=root,parts=parts,layout=titleLayout(title,ink)}
end

H.named('trace_title',function(parent,o,theme)
  return M._component_in_context(parent,function() return traceTitle(parent,o,theme) end)
end)
end
