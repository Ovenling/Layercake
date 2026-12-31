
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local options={x=true,y=true,width=true,height=true,opacity=true,name=true,layer_id=true,color=true,
  font_family=true,font_size=true,font_weight=true,font_style=true,font_stretch=true,letter_spacing=true,
  lines=true,period=true,visible_rows=true,edge_blur=true,lane_color=true}

local function placement(o)
  for key in pairs(o) do
    assert(options[key],'unsupported type_shuttle option: '..tostring(key))
  end
  local name=o.name~=nil and U.string(o.name,'name') or nil
  local id=o.layer_id~=nil and U.string(o.layer_id,'layer_id') or name
  assert(not (name and name:find('%z')) and not (id and id:find('%z')),
    'name and layer_id must not contain NUL bytes')
  return {x=U.number(o.x,'x',0,-1e9,1e9),y=U.number(o.y,'y',0,-1e9,1e9),
    width=U.number(o.width,'width',720,1,100000),height=U.number(o.height,'height',300,1,100000),
    opacity=U.number(o.opacity,'opacity',1,0,1),layer_id=id}
end

local function font(o,theme)
  local family=U.string(o.font_family,'font_family',theme.font_family)
  assert(family:find('%S') and not family:find('%z'),'font_family must be nonempty')
  local style=U.string(o.font_style,'font_style','normal')
  assert(style=='normal' or style=='italic' or style=='oblique','invalid font_style')
  return {font_family=family,font_style=style,
    font_size=U.integer(o.font_size,'font_size',76,1,512),
    font_weight=U.integer(o.font_weight,'font_weight',700,1,1000),
    font_stretch=U.integer(o.font_stretch,'font_stretch',100,50,200),
    letter_spacing=U.number(o.letter_spacing,'letter_spacing',0,-5,50)}
end

local function paint(value,label,fallback)
  value=U.string(value,label,fallback)
  assert(not value:find('%z'),label..' must not contain NUL bytes')
  return M.text._math_color(value)
end

local function shape(value,label,style)
  local text=U.string(value,label)
  assert(#text<=4096 and text:find('%S') and not text:find('[%z\r\n]') and
    not text:find('\u{2028}',1,true) and not text:find('\u{2029}',1,true),
    label..' must be one nonempty line of at most 4096 bytes')
  local ink=M.text.shapes(text,style)
  local bounds=ink.ink_bounds
  assert(#ink.glyphs<=256,label..' exceeds 256 graphemes')
  assert(bounds.width>0 and bounds.height>0,label..' requires visible glyph outlines')
  return ink
end

local function smooth(p)
  p=U.clamp(p)
  return p*p*(3-2*p)
end

local function loopPhase(period)
  return M.state.time():map(function(t,ctx)
    local offset=math.max(0,t)%period
    -- Subtracting the sequence origin can round an exact loop boundary.
    local epsilon=8*2^-52*math.max(math.abs(t),math.abs(ctx.global_time or t))
    if offset<=epsilon or period-offset<=epsilon then return 0 end
    return offset/period
  end)
end

local function focusMarks(width,focusY,pitch,stroke)
  local left,right=stroke/2,width-stroke/2
  local span=width*.075
  local top,bottom=focusY-.46*pitch,focusY+.46*pitch
  return ('M %g %g L %g %g M %g %g L %g %g M %g %g L %g %g M %g %g L %g %g')
    :format(left,top,left+span,top,right-span,top,right,top,
      left,bottom,left+span,bottom,right-span,bottom,right,bottom)
end

local function typeShuttle(parent,o,theme)
  local box=placement(o)
  local style=font(o,theme)
  local lines=U.array(o.lines,'lines',2,32)
  local period=U.number(o.period,'period',3.6,.001,1e9)
  local visible=U.integer(o.visible_rows,'visible_rows',math.min(3,#lines),1,math.min(12,#lines))
  local edgeBlur=U.number(o.edge_blur,'edge_blur',3,0,24)
  local color=paint(o.color,'color',theme.foreground)
  local laneColor=paint(o.lane_color,'lane_color',theme.border)
  local pitch,focusY=box.height/visible,box.height/2
  local rows,scale={},1
  for i,line in ipairs(lines) do
    local ink=shape(line,('lines[%d]'):format(i),style)
    local bounds=ink.ink_bounds
    scale=math.min(scale,.82*box.width/bounds.width,.70*pitch/bounds.height)
    rows[i]=ink
  end

  local root=(parent.root or parent):group(box)
  local clip=root:clip{width=box.width,height=box.height}
  local stroke=math.min(1.5,box.width*.02,pitch*.08)
  local lane=clip:path{data=focusMarks(box.width,focusY,pitch,stroke),
    fill='#00000000',stroke=laneColor,stroke_width=stroke,stroke_cap='round'}
  local belt=clip
  if edgeBlur>0 then
    -- Capture the blurred rows inside a bounded surface, then clip the result.
    belt=clip:group{width=box.width,height=box.height,effects={{type='color'}}}
  end
  local parts={clip=clip,lane=lane,rows={},ink={}}
  local phase=loopPhase(period)
  local count,half=#rows,#rows/2
  for i,ink in ipairs(rows) do
    local bounds=ink.ink_bounds
    local width,height=bounds.width*scale,bounds.height*scale
    -- Each row wraps beyond the focus lane while its opacity is zero, so the
    -- clip can reuse one node per supplied line without a visible jump.
    local offset=phase:map(function(p) return ((i-1-count*p+half)%count-half)*pitch end)
    local focus=offset:map(function(y) return smooth(1-math.abs(y)/focusY) end)
    local effects
    if edgeBlur>0 then
      effects={{type='blur',radius=focus:map(function(f) return edgeBlur*(1-f) end)}}
    end
    local row=belt:group{x=(box.width-width)/2,y=focusY-height/2+offset,
      width=width,height=height,opacity=focus,effects=effects}
    parts.rows[i]=row
    parts.ink[i]=row:path{data=ink.path,x=-bounds.x*scale,y=-bounds.y*scale,scale=scale,fill=color}
  end
  return {root=root,parts=parts,layout={width=box.width,height=box.height,pitch=pitch,focus_y=focusY}}
end

H.named('type_shuttle',function(parent,o,theme)
  return M._component_in_context(parent,function() return typeShuttle(parent,o,theme) end)
end)
end
