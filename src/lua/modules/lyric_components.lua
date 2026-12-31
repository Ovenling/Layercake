
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local common={text=true,x=true,y=true,width=true,font_family=true,font_size=true,font_weight=true,
  color=true,opacity=true,start=true,name=true,layer_id=true}
local counterpointOptions={alternate_font_family=true,alternate_font_weight=true,alternate_scale=true,
  alternate_color=true,gap=true,blur=true,lift=true,duration=true,stagger=true,exit_at=true,
  exit_duration=true,exit_mode=true,fit=true,text_align=true}
local spiralOptions={height=true,radius=true,inner_radius=true,turns=true,period=true,
  direction=true,clockwise=true,start_angle=true,copies=true,show_path=true,path_color=true}

local function smooth(p)
  p=U.clamp(p)
  return p*p*(3-2*p)
end

local function family(value,key,fallback)
  local name=U.string(value,key,fallback)
  assert(name:find('%S'),key..' must be nonempty')
  return name
end

local function titleOptions(o,theme,kind,extra,fontSize)
  for key in pairs(o) do
    assert(common[key] or extra[key],'unsupported '..kind..' option: '..tostring(key))
  end
  local text=U.string(o.text,'text')
  assert(text:find('%S') and not text:find('[\r\n]') and
    not text:find('\u{2028}',1,true) and not text:find('\u{2029}',1,true),
    kind..' text must be nonempty and one line')
  if o.name~=nil then U.string(o.name,'name') end
  if o.layer_id~=nil then U.string(o.layer_id,'layer_id') end
  return {text=text,width=U.number(o.width,'width',960,1,100000),
    x=U.number(o.x,'x',0,-1e9,1e9),y=U.number(o.y,'y',0,-1e9,1e9),
    opacity=U.number(o.opacity,'opacity',1,0,1),start=U.number(o.start,'start',0,0,1e9),
    color=U.color(o.color,theme.foreground),
    font={font_family=family(o.font_family,'font_family',theme.font_family),
      font_size=U.integer(o.font_size,'font_size',fontSize,1,512),
      font_weight=U.integer(o.font_weight,'font_weight',700,1,1000)}}
end

local function alignX(align,space)
  if align=='center' then return space/2 end
  if align=='right' then return space end
  return 0
end

local function titleRoot(parent,o,title,height)
  parent=parent.root or parent
  return parent:group{x=title.x,y=title.y,width=title.width,height=height,
    opacity=title.opacity,layer_id=o.layer_id or o.name}
end

local function counterpoint(parent,o,theme)
  local title=titleOptions(o,theme,'counterpoint_type',counterpointOptions,96)
  local align=U.string(o.text_align,'text_align','center')
  assert(align=='left' or align=='center' or align=='right','invalid counterpoint_type text_align')
  local fitWidth=U.boolean(o.fit,'fit',true)
  local alternate={font_family=family(o.alternate_font_family,'alternate_font_family','Serif'),
    font_size=title.font.font_size, font_weight=U.integer(o.alternate_font_weight,'alternate_font_weight',500,1,1000)}
  local alternateScale=U.number(o.alternate_scale,'alternate_scale',1.25,.5,2)
  local alternateColor=U.color(o.alternate_color,title.color)
  local gap=U.number(o.gap,'gap',24,0,512)
  local blur=U.number(o.blur,'blur',14,0,64)
  local lift=U.number(o.lift,'lift',28,0,300)
  local duration=U.number(o.duration,'duration',.72,.001,1e9)
  local stagger=U.number(o.stagger,'stagger',.06,0,1e9)
  local exitAt=o.exit_at~=nil and U.number(o.exit_at,'exit_at',nil,title.start+duration,1e9) or nil
  local exitDuration=U.number(o.exit_duration,'exit_duration',duration,.001,1e9)
  local exitMode=U.string(o.exit_mode,'exit_mode','opposite')
  assert(exitMode=='opposite' or exitMode=='reverse','invalid counterpoint_type exit_mode')

  local primaryShape=M.text.shapes(title.text,title.font)
  local source=primaryShape.words
  assert(#source>=1 and #source<=64,'counterpoint_type needs 1 to 64 words')
  local each=duration-(#source-1)*stagger
  assert(each>=.001,'counterpoint_type stagger must fit inside duration')
  -- Shape in full-line context in both faces, so directional punctuation and
  -- numeric runs keep the same ordering inside each word.
  local alternateShape=#source>1 and M.text.shapes(title.text,alternate) or nil
  local logical,visual={},{}
  local top,bottom=math.huge,-math.huge
  for i,word in ipairs(source) do
    local second=i%2==0
    local shape=second and alternateShape or primaryShape
    local path=shape.words[i].path
    local original=word.path:bounds()
    local bounds=second and path:bounds() or original
    assert(bounds.width>0 and bounds.height>0,'counterpoint_type words need visible glyph outlines')
    local scale=second and alternateScale or 1
    local wordTop=(bounds.y-shape.line_ascent)*scale
    local record={index=i,center=word.x+original.x+original.width/2,path=path,
      bounds=bounds,top=wordTop,width=bounds.width*scale,height=bounds.height*scale,
      scale=scale,color=second and alternateColor or title.color}
    top=math.min(top,wordTop)
    bottom=math.max(bottom,wordTop+record.height)
    logical[i],visual[i]=record,record
  end
  -- Typeface alternation and delays follow logical words. Position follows the
  -- original shaped line, which also gives mixed-direction runs their order.
  table.sort(visual,function(a,b)
    if a.center==b.center then return a.index<b.index end
    return a.center<b.center
  end)
  local lineWidth=0
  for _,word in ipairs(visual) do
    word.x=lineWidth
    lineWidth=lineWidth+word.width+gap
  end
  lineWidth=lineWidth-gap
  local fit=fitWidth and math.min(1,title.width/lineWidth) or 1
  local inkWidth,height=lineWidth*fit,(bottom-top)*fit
  local x=alignX(align,title.width-inkWidth)
  local root=titleRoot(parent,o,title,height)
  local parts={words={},ink={}}
  local clock=M.state.time()
  for i,word in ipairs(logical) do
    local delay=(i-1)*stagger
    local side=i%2==0 and 1 or -1
    local y=(word.top-top)*fit
    local phase=clock:map(function(t)
      local elapsed=t-title.start
      local exiting=exitAt and t>=exitAt
      if exiting then elapsed=duration*(1-U.clamp((t-exitAt)/exitDuration)) end
      local progress=smooth((elapsed-delay)/each)
      return {progress=progress,offset=side*(1-progress)*(exiting and exitMode=='opposite' and -1 or 1)}
    end)
    local radius=phase:map(function(value) return blur*(1-value.progress) end)
    local holder=root:group{x=x+word.x*fit,y=phase:map(function(value) return y+lift*value.offset end),
      width=word.width*fit,height=word.height*fit,opacity=phase:map(function(value) return value.progress end),
      blur=radius,effects=blur>0 and {{type='blur',radius=radius}} or nil}
    local scale=word.scale*fit
    parts.words[i]=holder
    parts.ink[i]=holder:path{data=word.path,x=-word.bounds.x*scale,y=-word.bounds.y*scale,
      scale=scale,fill=word.color}
  end
  return {root=root,parts=parts,layout={width=title.width,height=height,ink_width=inkWidth,baseline=-top*fit}}
end

local function spiralPath(width,height,firstRadius,lastRadius,angle,sweep)
  local radialTravel=lastRadius-firstRadius
  local function point(t)
    local theta=angle+sweep*t
    local r=firstRadius+radialTravel*t
    local c,s=math.cos(theta),math.sin(theta)
    return width/2+r*c,height/2+r*s,radialTravel*c-r*s*sweep,radialTravel*s+r*c*sweep
  end
  local segments=math.ceil(math.abs(sweep)/(math.pi/8))
  local step=1/(3*segments)
  local x,y,dx,dy=point(0)
  local path=M.path():move_to(x,y)
  for i=1,segments do
    local nextX,nextY,nextDx,nextDy=point(i/segments)
    -- Cubic control points use the spiral's tangents at both ends.
    path:cubic_to(x+step*dx,y+step*dy,nextX-step*nextDx,nextY-step*nextDy,nextX,nextY)
    x,y,dx,dy=nextX,nextY,nextDx,nextDy
  end
  return path
end

local function spiral(parent,o,theme)
  local title=titleOptions(o,theme,'spiral_text',spiralOptions,36)
  local height=U.number(o.height,'height',720,1,100000)
  local side=math.min(title.width,height)
  local radius=U.number(o.radius,'radius',side*.42,.01,side/2)
  local inner=U.number(o.inner_radius,'inner_radius',radius*.23,0,radius)
  assert(inner<radius,'spiral_text inner_radius must be smaller than radius')
  local turns=U.number(o.turns,'turns',2.25,.5,4)
  local period=U.number(o.period,'period',6,.001,1e9)
  local direction=U.string(o.direction,'direction','inward')
  assert(direction=='inward' or direction=='outward','spiral_text direction must be inward or outward')
  local inward=direction=='inward'
  local clockwise=U.boolean(o.clockwise,'clockwise',true)
  local angle=math.rad(U.number(o.start_angle,'start_angle',-90,-1e9,1e9)%360)
  local copies=U.integer(o.copies,'copies',3,1,8)
  local showPath=U.boolean(o.show_path,'show_path',false)
  local pathColor=showPath and U.color(o.path_color,theme.border)
  local shape=M.text.shapes(title.text,title.font)
  local ink=shape.ink_bounds
  local center=ink.x+ink.width/2
  local glyphs={}
  for _,glyph in ipairs(shape.glyphs) do
    local bounds=glyph.path:bounds()
    if bounds.width>0 and bounds.height>0 then
      local anchor=bounds.x+bounds.width/2
      -- Ink positions retain visual order and spacing from the shaped line.
      glyphs[#glyphs+1]={path=glyph.path,text=glyph.text,anchor=anchor,offset=glyph.x+anchor-center}
    end
  end
  assert(#glyphs>0 and #glyphs*copies<=256,'spiral_text requires 1 to 256 visible graphemes across all copies')
  local path=spiralPath(title.width,height,inward and radius or inner,inward and inner or radius,
    angle,2*math.pi*turns*(clockwise and 1 or -1))
  local length=path:length()
  local pitch=length/copies
  local turnGap=(radius-inner)/turns
  local fit=math.min(1,.82*pitch/ink.width,.8*turnGap/ink.height)
  local fade=math.min(.23*pitch,.07*length)
  local root=titleRoot(parent,o,title,height)
  local parts={glyphs={}}
  if showPath then
    parts.path=root:path{data=path,fill='#00000000',stroke=pathColor,stroke_width=1}
  end
  local travel=M.state.time():map(function(t)
    return ((math.max(0,t-title.start)/period)%1)*length
  end)
  for copy=1,copies do
    for _,glyph in ipairs(glyphs) do
      local base=(copy-.5)*pitch+glyph.offset*fit
      local lastDistance,point
      local pose=travel:map(function(offset)
        local distance=(base+offset)%length
        if distance~=lastDistance then
          point=path:sample(distance/length)
          -- A glyph crosses the open seam only while invisible.
          point.opacity=smooth(math.min(distance,length-distance)/fade)
          lastDistance=distance
        end
        return point
      end)
      local holder=root:group{x=pose.x,y=pose.y,rotation=pose.rotation,opacity=pose.opacity}
      local glyphInk=holder:path{data=glyph.path,x=-glyph.anchor*fit,y=-shape.line_ascent*fit,scale=fit,fill=title.color}
      parts.glyphs[#parts.glyphs+1]={root=holder,ink=glyphInk,text=glyph.text}
    end
  end
  return {root=root,parts=parts,layout={width=title.width,height=height,path_length=length,
    radius=radius,inner_radius=inner,font_size=title.font.font_size*fit}}
end

H.named('counterpoint_type',function(parent,o,theme)
  return M._component_in_context(parent,function() return counterpoint(parent,o,theme) end)
end)
H.named('spiral_text',function(parent,o,theme)
  return M._component_in_context(parent,function() return spiral(parent,o,theme) end)
end)
end
