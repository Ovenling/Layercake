
return function(M)
local presets = {
  quiet_rise={duration=.64,stagger=.09,family='Source Serif 4 Display',weight=500},
  elastic_pop={duration=.52,stagger=.028,family='Inter Display',weight=900},
  ribbon_reveal={duration=.7,stagger=.11,family='Inter Display',weight=900,stretch=75},
  focus_bloom={duration=.8,stagger=.1,family='Inter Display',weight=300},
  flip_cascade={duration=.68,stagger=.035,family='Inter Display',weight=900},
  echo_slide={duration=.56,stagger=.08,family='Inter Display',weight=900,italic=true},
  outline_fill={duration=.9,stagger=.07,family='Inter Display',weight=800},
  word_relay={duration=.96,stagger=.12,family='Inter Display',weight=800},
  slice_assemble={duration=.6,stagger=.045,family='Inter Display',weight=900,stretch=65},
  line_led_reveal={duration=.96,stagger=0,family='Inter Display',weight=700,exit_mode='reverse'},
  sweep_relay={duration=.84,stagger=.08,family='Inter Display',weight=900,stretch=75},
  hinge_duet={duration=.8,stagger=.08,family='Source Serif 4 Display',weight=600,header=.62,sub=.42,delay=.22,subfamily='Inter'},
  cursor_conversation={duration=.9,stagger=.06,family='IBM Plex Mono',weight=600,header=.72,sub=.6,delay=.3,subfamily='IBM Plex Sans'},
  arc_assembly={duration=.9,stagger=.09,family='Inter Display',weight=800,header=.62,sub=.48,delay=.18,subfamily='Inter'},
  stretch_snap={duration=.65,stagger=.055,family='Source Serif 4 Display',weight=600},
  type_rush={duration=.7,stagger=.065,family='Inter Display',weight=900},
  tracking_snap={duration=.7,stagger=.025,family='Inter Display',weight=700},
  center_fold={duration=.9,stagger=.08,family='Source Serif 4 Display',weight=600},
  glyph_swirl={duration=.9,stagger=.025,family='Inter Display',weight=800},
  word_fan={duration=.9,stagger=.08,family='Source Serif 4 Display',weight=600},
  outline_resolve={duration=.45,stagger=.00875,family='Inter Display',weight=900,stretch=65},
}
local kineticControls={
  stretch_snap={stretch={1,6,2.8},overshoot={0,.5,.1}},
  type_rush={depth={1,12,4},blur={0,64,18},overshoot={0,.5,.08}},
  tracking_snap={tracking={0,4,.65}},
  center_fold={fold_angle={1,85,75},perspective={1,8,2}},
  glyph_swirl={radius={0,2048,160},turns={0,3,.75},tilt={0,180,45}},
  word_fan={spread={0,85,50},radius={0,2048,180}},
  outline_resolve={stretch_x={1,8,4},stretch_y={1,12,6},travel={0,3,1},
    stroke_width={.25,12,1.2},settle_at={.2,1,.9},fill_start={0,.99,.82}},
}
local function finite(n,name,min)
  assert(type(n)=='number' and n==n and math.abs(n)<math.huge and (min==nil or n>=min),
    name..' must be a finite number'..(min and ' >= '..min or ''))
  return n
end
local function clamp(p) return math.max(0,math.min(1,p)) end
local function progress(t,at,duration) return clamp((t-at)/duration) end
local function ease(p) return 1-(1-p)^3 end
local function spring(p)
  if p<=0 then return 0 elseif p>=1 then return 1 end
  return 1-math.exp(-7*p)*(math.cos(11*p)+7/11*math.sin(11*p))
end
local function lines(text)
  local result={}
  for line in (text..'\n'):gmatch('(.-)\n') do result[#result+1]=line end
  return result
end
-- Geometry is created only during setup. Every binding samples absolute scene
-- time, so forward playback, reverse seeks and repeated exports agree.
local function createTextEntrance(parent,o)
  assert(type(parent)=='table' and type(parent.group)=='function','text entrance requires a scene node')
  assert(type(o)=='table','text entrance requires options')
  local style=o.style or 'quiet_rise'
  local preset=assert(presets[style],'unknown text entrance: '..tostring(style))
  assert(type(o.text)=='string' and o.text:find('%S'),'text entrance requires nonempty text')
  assert(o.subtext==nil or type(o.subtext)=='string','subtext must be a string')
  local paired=preset.header~=nil
  if o.subtext~=nil then assert(style=='line_led_reveal' or style=='sweep_relay' or paired,'this style does not support subtext') end
  local width=finite(o.width or 1100,'width',1)
  local size=finite(o.font_size or 160,'font_size',1)
  assert(size<=4096 and size%1==0,'font_size must be an integer from 1 to 4096')
  local start=finite(o.start or 0,'start',0)
  local duration=finite(o.duration or preset.duration,'duration',.001)
  local exitAt=o.exit_at~=nil and finite(o.exit_at,'exit_at',start+duration) or nil
  local exitDuration=finite(o.exit_duration or duration,'exit_duration',.001)
  assert(o.exit_duration==nil or exitAt~=nil,'exit_duration requires exit_at')
  local exitMode=o.exit_mode or preset.exit_mode or 'opposite'
  assert(exitMode=='opposite' or exitMode=='reverse','exit_mode must be opposite or reverse')
  local stagger=finite(o.stagger or preset.stagger,'stagger',0)
  local kinetic=kineticControls[style]
  if kinetic then
    for key,range in pairs(kinetic) do
      local value=finite(o[key]==nil and range[3] or o[key],key,range[1])
      assert(value<=range[2],key..' exceeds its supported range')
    end
  end
  local align=o.text_align or 'left'
  assert(align=='left' or align=='center' or align=='right','invalid text_align')
  assert(o.fit==nil or type(o.fit)=='boolean','fit must be boolean')
  assert(o.line_colors==nil or type(o.line_colors)=='table','line_colors must be an array')
  local family=o.font_family or preset.family
  local weight=o.font_weight or preset.weight
  local fontStyle=o.font_style or (preset.italic and 'italic' or 'normal')
  local strings=lines(o.text)
  local shaped,maxWidth={},0
  local function shape()
    shaped,maxWidth={},0
    for i,line in ipairs(strings) do
      shaped[i]=M.text.shapes(line,{font_family=family,font_size=math.floor(size),
        font_weight=weight,font_style=fontStyle,font_stretch=o.font_stretch or preset.stretch or 100,letter_spacing=o.letter_spacing or 0})
      maxWidth=math.max(maxWidth,shaped[i].width)
    end
  end
  shape()
  if o.fit~=false and maxWidth>width then
    size=math.max(1,math.floor(size*width/maxWidth));shape()
  end
  local lineHeight=finite(o.line_height or size*1.15,'line_height',1)
  local kineticWords=0
  if kinetic then
    for _,line in ipairs(shaped) do
      kineticWords=kineticWords+(style=='center_fold' and 1 or
        (style=='tracking_snap' or style=='glyph_swirl' or style=='outline_resolve') and #line.glyphs or #line.words)
    end
    assert((kineticWords-1)*stagger<duration,'duration must exceed the total animated-unit stagger')
    if style=='outline_resolve' then
      assert((kineticWords-1)*stagger<duration*(o.settle_at or .9),
        'outline_resolve total stagger must fit before settle_at')
    end
  end
  local textHeight=(#shaped-1)*lineHeight+shaped[#shaped].height
  local subDelay,subDuration,subAlign,subGap
  if style=='sweep_relay' then
    assert((#shaped-1)*stagger<duration,'duration must exceed the total stagger')
    subDelay=finite(o.subtext_delay or duration*(.22/.84),'subtext_delay',0)
    subDuration=finite(o.subtext_duration or duration*(.44/.84),'subtext_duration',.001)
    assert(subDelay+subDuration<=duration+1e-9,'subtext timing must fit within duration')
    subAlign=o.subtext_align or 'right'
    assert(subAlign=='left' or subAlign=='center' or subAlign=='right','invalid subtext_align')
    subGap=finite(o.subtext_gap or 20,'subtext_gap',0)
  end
  local headerDuration,subShape,subStagger,arcX,arcY,arcAngle
  if paired then
    local scale=duration/preset.duration
    headerDuration=finite(o.header_duration or preset.header*scale,'header_duration',.001)
    subDelay=finite(o.subtext_delay or preset.delay*scale,'subtext_delay',0)
    subDuration=finite(o.subtext_duration or preset.sub*scale,'subtext_duration',.001)
    subStagger=finite(o.subtext_stagger or (style=='arc_assembly' and .05 or 0),'subtext_stagger',0)
    subAlign=o.subtext_align or align
    assert(subAlign=='left' or subAlign=='center' or subAlign=='right','invalid subtext_align')
    subGap=finite(o.subtext_gap or 24,'subtext_gap',0)
    local count=#shaped
    if style=='arc_assembly' then
      count=0;for _,line in ipairs(shaped) do count=count+#line.words end
      arcX=finite(o.arc_x or size*.45,'arc_x',0)
      arcY=finite(o.arc_y or size*.45,'arc_y',0)
      arcAngle=finite(o.arc_angle or 12,'arc_angle',0)
    end
    assert(math.max(0,count-1)*stagger+headerDuration<=duration+1e-9,'header timing must fit within duration')
    assert(subDelay+subDuration<=duration+1e-9,'subtext timing must fit within duration')
    if o.subtext and o.subtext:find('%S') then
      local subSize=math.floor(finite(o.subtext_font_size or math.max(1,size*.3),'subtext_font_size',1))
      local function shapeSub()
        return M.text.shapes(o.subtext,{font_family=o.subtext_font_family or preset.subfamily,
          font_size=subSize,font_weight=o.subtext_font_weight or 400,font_stretch=o.subtext_font_stretch or 100})
      end
      subShape=shapeSub()
      if o.fit~=false and subShape.width>width then subSize=math.max(1,math.floor(subSize*width/subShape.width));subShape=shapeSub() end
      local subCount=style=='arc_assembly' and #subShape.words or 1
      assert(subDelay+math.max(0,subCount-1)*subStagger+subDuration<=duration+1e-9,'subtext stagger must fit within duration')
    end
  end
  local color=o.color or '#111111'
  local accent=o.accent or '#ff635d'
  local resolveColors,resolveOutlines={},{}
  if style=='outline_resolve' then
    for i=1,#shaped do
      resolveColors[i]=M.text._math_color(o.line_colors and o.line_colors[i] or color)
      resolveOutlines[i]=M.text._math_color(o.outline_color==nil and resolveColors[i] or o.outline_color)
    end
  end
  local parts={lines={},clips={},glyphs={},ribbons={},echoes={},slices={},outlines={},settled={},words={},carets={},folds={},fills={}}
  local root=parent:group{x=o.x or 0,y=o.y or 0,width=width,height=textHeight,
    layer_id=o.layer_id}
  local clock=M.state.time()
  local function bind(fn) return clock:map(function(t)
    -- Timing reverses, while directional geometry can leave through the far
    -- side. Non-directional effects and explicit reverse mode retrace entry.
    local localTime=t-start
    local exiting=exitAt and t>=exitAt
    if exiting then
      localTime=duration*(1-clamp((t-exitAt)/exitDuration))
    end
    return fn(math.min(duration,localTime),exiting and exitMode=='opposite')
  end) end
  local function lineX(line)
    if align=='center' then return (width-line.width)/2
    elseif align=='right' then return width-line.width end
    return 0
  end
  local function ink(parent,path,x,y,c)
    return parent:path{data=path,x=x or 0,y=y or 0,fill=c or color}
  end
  local function lineColor(i) return o.line_colors and o.line_colors[i] or color end
  local function interval(last)
    assert(last<duration,'duration must exceed the total stagger; reduce stagger or increase duration')
    return duration-last
  end
  if paired then
    local function hinge(shape,x,y,at,span,sub,c)
      local pivot=sub and shape.ink_bounds.y+shape.ink_bounds.height or shape.ink_bounds.y
      local node=ink(root,shape.path,x,y,c)
      node:set{data=bind(function(t,out)
        local p=ease(progress(t,at,span))
        if p>=1 then return shape.path end
        local angle=(sub and 1 or -1)*(out and -1 or 1)*90*(1-p)
        return shape.path:rotate_x(angle,shape.width/2,pivot,math.max(1024,size*8))
      end),opacity=bind(function(t) return progress(t,at,span)>1e-9 and 1 or 0 end)}
      return node
    end
    local function typing(shape,x,y,at,span,c)
      local group=root:group{x=x,y=y}
      local count=#shape.glyphs
      local function completed(t) return math.min(count,math.floor(progress(t,at,span)*count+1e-8)) end
      local function erased(t) return math.min(count,math.floor((1-progress(t,at,span))*count+1e-8)) end
      for j,glyph in ipairs(shape.glyphs) do
        local node=ink(group,glyph.path,glyph.x,0,c)
        node:set{opacity=bind(function(t,out)
          return (out and j>erased(t) or not out and j<=completed(t)) and 1 or 0
        end)}
        parts.glyphs[#parts.glyphs+1]=node
      end
      local caret=group:rectangle{y=shape.ink_bounds.y,width=math.max(2,size*.012),height=shape.ink_bounds.height,fill=c,
        x=bind(function(t,out)
          local n=out and erased(t) or completed(t)
          local glyph=shape.glyphs[n]
          return glyph and glyph.x+glyph.width or 0
        end),opacity=bind(function(t)
          local p=progress(t,at,span);return p>1e-9 and p<1-1e-9 and 1 or 0
        end)}
      parts.carets[#parts.carets+1]=caret
      return group
    end
    local function arcs(shape,x,y,at,span,step,sub,c)
      local line=root:group{x=x,y=y}
      for j,word in ipairs(shape.words) do
        local delay=at+(j-1)*step
        local sign=sub and -1 or 1
        local dx,dy=arcX*(sub and .6 or 1),arcY*(sub and .6 or 1)
        local tilt=arcAngle*(sub and 2/3 or 1)
        local holder=line:group{anchor_x=word.width/2,anchor_y=shape.height/2,
          x=bind(function(t,out)
            local q=1-ease(progress(t,delay,span));return word.x-sign*(out and -1 or 1)*dx*q
          end),
          y=bind(function(t,out)
            local q=1-ease(progress(t,delay,span))
            return -sign*(out and -1 or 1)*dy*(q*q+.15*math.sin(math.pi*q))
          end),
          rotation=bind(function(t,out) return -sign*(out and -1 or 1)*tilt*(1-ease(progress(t,delay,span))) end),
          opacity=bind(function(t) return math.min(1,progress(t,delay,span)*3) end)}
        ink(holder,word.path,0,0,c)
        parts.words[#parts.words+1]=holder
      end
      return line
    end
    local index=0
    for i,line in ipairs(shaped) do
      local x,y,at=lineX(line),(i-1)*lineHeight,index*stagger
      if style=='hinge_duet' then parts.lines[i]=hinge(line,x,y,at,headerDuration,false,lineColor(i));index=index+1
      elseif style=='cursor_conversation' then parts.lines[i]=typing(line,x,y,at,headerDuration,lineColor(i));index=index+1
      else parts.lines[i]=arcs(line,x,y,at,headerDuration,stagger,false,lineColor(i));index=index+#line.words end
    end
    if subShape then
      local last=shaped[#shaped]
      local bottom=(#shaped-1)*lineHeight+last.ink_bounds.y+last.ink_bounds.height
      local x=subAlign=='right' and width-subShape.width or (subAlign=='center' and (width-subShape.width)/2 or 0)
      local y=bottom+subGap-subShape.ink_bounds.y
      local c=o.subtext_color or color
      if style=='hinge_duet' then parts.subtext=hinge(subShape,x,y,subDelay,subDuration,true,c)
      elseif style=='cursor_conversation' then parts.subtext=typing(subShape,x,y,subDelay,subDuration,c)
      else parts.subtext=arcs(subShape,x,y,subDelay,subDuration,subStagger,true,c) end
      root:set{height=y+subShape.height}
    end
  elseif style=='sweep_relay' then
    local each=interval((#shaped-1)*stagger)
    -- The letters stay anchored. Entry grows the near-side clip; the default
    -- exit advances its trailing boundary toward the opposite side.
    local function wipe(parent,shape,x,y,at,span,fromRight,c)
      local clip=parent:clip{y=y,height=shape.height,
        x=bind(function(t,out)
          local visible=shape.width*ease(progress(t,at,span))
          return x+((fromRight~=(out==true)) and shape.width-visible or 0)
        end),
        width=bind(function(t) return shape.width*ease(progress(t,at,span)) end)}
      local node=ink(clip,shape.path,0,0,c)
      node:set{x=bind(function(t,out)
        local visible=shape.width*ease(progress(t,at,span))
        return (fromRight~=(out==true)) and visible-shape.width or 0
      end)}
      parts.clips[#parts.clips+1]=clip
      return node
    end
    for i,line in ipairs(shaped) do
      parts.lines[i]=wipe(root,line,lineX(line),(i-1)*lineHeight,(i-1)*stagger,each,false,lineColor(i))
    end
    if o.subtext and o.subtext:find('%S') then
      local subSize=math.floor(finite(o.subtext_font_size or math.max(1,size*.23),'subtext_font_size',1))
      local function shapeSub()
        return M.text.shapes(o.subtext,{font_family=o.subtext_font_family or family,
          font_size=subSize,font_weight=o.subtext_font_weight or 500,font_stretch=o.subtext_font_stretch or 100})
      end
      local sub=shapeSub()
      if o.fit~=false and sub.width>width then subSize=math.max(1,math.floor(subSize*width/sub.width));sub=shapeSub() end
      local x=subAlign=='right' and width-sub.width or (subAlign=='center' and (width-sub.width)/2 or 0)
      local last=shaped[#shaped]
      local bottom=(#shaped-1)*lineHeight+last.ink_bounds.y+last.ink_bounds.height
      parts.subtext=wipe(root,sub,x,bottom+subGap,subDelay,subDuration,true,o.subtext_color or color)
      root:set{height=bottom+subGap+sub.height}
    end
  elseif style=='line_led_reveal' then
    local h=finite(o.line_thickness or 8,'line_thickness',.1)
    local mark=finite(o.mark_width or 5,'mark_width',.1)
    assert(mark<=width,'mark_width must not exceed width')
    local gap=finite(o.gap or 16,'gap',0)
    local subgap=finite(o.subtext_gap or 20,'subtext_gap',0)
    local hasSub=o.subtext and o.subtext:find('%S')~=nil
    -- Proportions of the overall duration; phases never overlap.
    local grow,expand,head=duration*.125,duration*.25,duration*.375
    local lineY=textHeight+gap
    parts.line=root:rectangle{fill=accent,
      x=bind(function(t) return (width-(mark+(width-mark)*ease(progress(t,grow,expand))))/2 end),
      y=lineY,width=bind(function(t) return mark+(width-mark)*ease(progress(t,grow,expand)) end),
      height=bind(function(t) return h*ease(progress(t,0,grow)) end)}
    local clip=root:clip{x=0,y=0,width=width,height=lineY}
    parts.clips[1]=clip
    local title=clip:group{y=bind(function(t,out) return (out and -1 or 1)*lineY*(1-ease(progress(t,grow+expand,head))) end),
      opacity=bind(function(t) return progress(t,grow+expand,head)>1e-9 and 1 or 0 end)}
    for i,line in ipairs(shaped) do parts.lines[i]=ink(title,line.path,lineX(line),(i-1)*lineHeight,lineColor(i)) end
    if hasSub then
      local sub=M.text.shapes(o.subtext,{font_family=o.subtext_font_family or family,
        font_size=math.floor(finite(o.subtext_font_size or size*.3,'subtext_font_size',1)),font_weight=o.subtext_font_weight or 400,
        font_stretch=o.subtext_font_stretch or 100})
      if o.fit~=false and sub.width>width then
        sub=M.text.shapes(o.subtext,{font_family=o.subtext_font_family or family,
          font_size=math.max(1,math.floor((o.subtext_font_size or size*.3)*width/sub.width)),font_weight=o.subtext_font_weight or 400,
          font_stretch=o.subtext_font_stretch or 100})
      end
      local subClip=root:clip{x=0,y=lineY+h,width=width,height=sub.height+subgap}
      parts.clips[2]=subClip
      local subAlign=o.subtext_align or align
      local subX=subAlign=='right' and width-sub.width or (subAlign=='center' and (width-sub.width)/2 or 0)
      parts.subtext=ink(subClip,sub.path,subX,0,o.subtext_color or color)
      parts.subtext:set{y=bind(function(t,out)
          local p=ease(progress(t,grow+expand+head,duration*.25))
          return out and subgap+(sub.height+subgap)*(1-p) or -sub.height+(sub.height+subgap)*p
        end),
        opacity=bind(function(t) return progress(t,grow+expand+head,duration*.25)>1e-9 and 1 or 0 end)}
      root:set{height=lineY+h+subgap+sub.height}
    else root:set{height=lineY+h} end
  elseif style=='outline_resolve' then
    local settle=duration*(o.settle_at or .9)
    local fillStart=duration*(o.fill_start or .82)
    local each=settle-(kineticWords-1)*stagger
    local stretchX,stretchY=o.stretch_x or 4,o.stretch_y or 6
    local xPattern={.15,1,0,1,0,.1,.15,0}
    local yPattern={.55,.9,0,.08,0,0,1,0}
    local index=0
    for i,line in ipairs(shaped)do
      local visual={}
      for j,g in ipairs(line.glyphs)do visual[j]={index=j,glyph=g,center=g.x+g.width/2}end
      table.sort(visual,function(a,b)return a.center==b.center and a.index<b.index or a.center<b.center end)
      local ranks={}
      for rank,v in ipairs(visual)do ranks[v.index]=rank end
      local first=index;index=index+#line.glyphs
      local sample=bind(function(t,out)
        local s={x={},sx={},sy={},show={}}
        local extra=0
        for rank,v in ipairs(visual)do
          local at=(first+rank-1)*stagger
          local p=progress(t,at,each)
          local q=1-ease(p)
          local pattern=(rank-1)%8+1
          -- Height relaxes early; width closes later, as the fill begins.
          local sx=1+(stretchX-1)*xPattern[pattern]*(1-p^3)
          s.x[v.index]=v.glyph.x+extra
          s.sx[v.index]=sx
          s.sy[v.index]=1+(stretchY-1)*yPattern[pattern]*q
          s.show[v.index]=t<duration and math.min(1,progress(t,at,math.min(.025,each))) or 0
          extra=extra+v.glyph.width*(sx-1)
        end
        s.width=line.width+extra
        s.travel=(out and 1 or -1)*(o.travel or 1)*width*(1-ease(progress(t,0,settle)))
        local f=progress(t,fillStart,duration-fillStart)
        s.fill=f*f*(3-2*f)
        s.rest=t>=duration and 1 or 0
        return s
      end)
      local group=root:group{y=(i-1)*lineHeight,x=sample:map(function(s)
        local x=align=='center' and (width-s.width)/2 or align=='right' and width-s.width or 0
        return x+s.travel
      end)}
      parts.lines[i]=group
      local settled=ink(group,line.path,0,0,resolveColors[i])
      settled:set{opacity=sample:map(function(s)return s.rest end)}
      parts.settled[i]=settled
      for j,glyph in ipairs(line.glyphs)do
        local b=glyph.path:bounds()
        local pivot=(ranks[j]-1)%8==1 and b.y+b.height*.65 or line.line_ascent
        local left,band,right,cut,bandWidth
        if b.width>0 and xPattern[(ranks[j]-1)%8+1]==1 then
          bandWidth=math.max(.02,b.width*.025)
          cut=b.x+b.width*.9-bandWidth/2
          -- Give Boolean unions positive overlap so touching slices leave no stroke seams.
          local join=math.min(.01,bandWidth*.01)
          left=glyph.path:clip_rect(b.x-1,b.y-1,cut-b.x+1+join,b.height+2)
          band=glyph.path:clip_rect(cut,b.y-1,bandWidth,b.height+2)
          right=glyph.path:clip_rect(cut+bandWidth-join,b.y-1,b.x+b.width+1-cut-bandWidth+join,b.height+2)
        end
        local holder=group:group{y=0,x=sample:map(function(s)return s.x[j]end),
          opacity=sample:map(function(s)return s.show[j]end)}
        local data=sample:map(function(s)
          if s.sx[j]==1 and s.sy[j]==1 then return glyph.path end
          -- Deform geometry before stroking, keeping the outline width constant.
          local path=glyph.path
          local dx=glyph.width*(s.sx[j]-1)
          if band and dx>1e-9 then
            -- Extend a narrow band, preserving the left profile and moving the right.
            path=left:united(band:transformed{scale_x=1+dx/bandWidth,anchor_x=cut})
              :united(right:transformed{x=dx})
          elseif dx>1e-9 then
            path=path:transformed{scale_x=s.sx[j],anchor_x=b.x}
          end
          return s.sy[j]==1 and path or path:transformed{scale_y=s.sy[j],anchor_y=pivot}
        end)
        parts.outlines[#parts.outlines+1]=holder:path{data=data,fill='#00000000',stroke=resolveOutlines[i],
          stroke_width=o.stroke_width or 1.2,opacity=sample:map(function(s)return 1-s.fill end)}
        parts.fills[#parts.fills+1]=holder:path{data=data,fill=resolveColors[i],opacity=sample:map(function(s)return s.fill end)}
        parts.glyphs[#parts.glyphs+1]=holder
      end
    end
  elseif style=='word_fan' then
    local each=duration-(kineticWords-1)*stagger
    local index=0
    for i,line in ipairs(shaped)do
      local group=root:group{x=lineX(line),y=(i-1)*lineHeight}
      parts.lines[i]=group
      local settled=ink(group,line.path,0,0,lineColor(i))
      settled:set{opacity=bind(function(t)return t>=duration and 1 or 0 end)}
      parts.settled[i]=settled
      local visual,rank={},{}
      for j,word in ipairs(line.words)do visual[j]={index=j,center=word.x+word.width/2}end
      table.sort(visual,function(a,b)return a.center==b.center and a.index<b.index or a.center<b.center end)
      for j,word in ipairs(visual)do rank[word.index]=j end
      for j,word in ipairs(line.words)do
        local at=index*stagger;index=index+1
        local side=#line.words==1 and -.6 or (rank[j]-(#line.words+1)/2)/math.max(1,(#line.words-1)/2)
        local angle=side*(o.spread or 50)
        local dx=(o.radius or 180)*math.sin(angle*math.pi/180)
        local dy=(o.radius or 180)*(1-math.cos(angle*math.pi/180))
        local b=word.path:bounds()
        local holder=group:group{anchor_x=b.x+b.width/2,anchor_y=b.y+b.height}
        ink(holder,word.path,0,0,lineColor(i))
        holder:set{x=bind(function(t,out)return word.x+(out and -1 or 1)*dx*(1-ease(progress(t,at,each)))end),
          y=bind(function(t,out)return (out and -1 or 1)*dy*(1-ease(progress(t,at,each)))end),
          rotation=bind(function(t,out)return (out and -1 or 1)*angle*(1-ease(progress(t,at,each)))end),
          scale=bind(function(t,out)local q=1-ease(progress(t,at,each));return out and 1+.25*q or 1-.18*q end),
          opacity=bind(function(t)return t<duration and math.min(1,progress(t,at,each)*6) or 0 end)}
        parts.words[#parts.words+1]=holder
      end
    end
  elseif style=='center_fold' then
    local each=duration-(#shaped-1)*stagger
    for i,line in ipairs(shaped)do
      local group=root:group{x=lineX(line),y=(i-1)*lineHeight}
      parts.lines[i]=group
      local b=line.ink_bounds
      local cx,cy=b.x+b.width/2,b.y+b.height/2
      local at=(i-1)*stagger
      local settled=ink(group,line.path,0,0,lineColor(i))
      settled:set{opacity=bind(function(t)return progress(t,at,each)>=1 and 1 or 0 end)}
      parts.settled[i]=settled
      for side=1,2 do
        local half=line.path:clip_rect(side==1 and b.x-1 or cx,b.y-1,b.width/2+1,b.height+2)
        local rotated=half:transformed{rotation=90,anchor_x=cx,anchor_y=cy}
        local node=ink(group,half,0,0,lineColor(i))
        node:set{data=bind(function(t,out)
            local angle=(side==1 and 1 or -1)*(out and -1 or 1)*(o.fold_angle or 75)*(1-ease(progress(t,at,each)))
            -- Conjugate the X projection to turn around a vertical hinge.
            return rotated:rotate_x(angle,cx,cy,math.max(1024,b.width*(o.perspective or 2)))
              :transformed{rotation=-90,anchor_x=cx,anchor_y=cy}
          end),opacity=bind(function(t)
            local p=progress(t,at,each);return p>0 and p<1 and 1 or 0
          end)}
        parts.folds[#parts.folds+1]=node
      end
    end
  elseif style=='glyph_swirl' then
    local each=duration-(kineticWords-1)*stagger
    local index=0
    for i,line in ipairs(shaped)do
      local group=root:group{x=lineX(line),y=(i-1)*lineHeight}
      parts.lines[i]=group
      local settled=ink(group,line.path,0,0,lineColor(i))
      settled:set{opacity=bind(function(t)return t>=duration and 1 or 0 end)}
      parts.settled[i]=settled
      for _,glyph in ipairs(line.glyphs)do
        local at=index*stagger
        local phase=index*math.pi*(3-math.sqrt(5))
        local sign=index%2==0 and 1 or -1
        index=index+1
        local b=glyph.path:bounds()
        local holder=group:group{anchor_x=b.x+b.width/2,anchor_y=b.y+b.height/2}
        ink(holder,glyph.path,0,0,lineColor(i))
        local function spiral(t,out)
          local p=progress(t,at,each)
          local angle=phase+(out and -1 or 1)*(o.turns or .75)*2*math.pi*p
          return (out and -1 or 1)*(o.radius or 160)*(1-ease(p)),angle,p
        end
        holder:set{x=bind(function(t,out)
            local r,a=spiral(t,out);return glyph.x+r*math.cos(a)
          end),y=bind(function(t,out)local r,a=spiral(t,out);return .65*r*math.sin(a)end),
          rotation=bind(function(t,out)
            return sign*(out and -1 or 1)*(o.tilt or 45)*(1-ease(progress(t,at,each)))
          end),scale=bind(function(t,out)
            local q=1-ease(progress(t,at,each));return out and 1+.35*q or 1-.4*q
          end),opacity=bind(function(t)
            return t<duration and math.min(1,progress(t,at,each)*6) or 0
          end)}
        parts.glyphs[#parts.glyphs+1]=holder
      end
    end
  elseif style=='tracking_snap' then
    local each=duration-(kineticWords-1)*stagger
    local index=0
    for i,line in ipairs(shaped) do
      local group=root:group{x=lineX(line),y=(i-1)*lineHeight}
      parts.lines[i]=group
      -- Logical grapheme order can run right-to-left or mix directions. Rank
      -- visual centers so the two sides always spread away from the midpoint.
      local visual,rank={},{}
      for j,glyph in ipairs(line.glyphs)do visual[j]={index=j,center=glyph.x+glyph.width/2}end
      table.sort(visual,function(a,b)return a.center==b.center and a.index<b.index or a.center<b.center end)
      for j,glyph in ipairs(visual)do rank[glyph.index]=j end
      for j,glyph in ipairs(line.glyphs) do
        local at=index*stagger;index=index+1
        local offset=(rank[j]-(#line.glyphs+1)/2)*size*(o.tracking or .65)
        local node=ink(group,glyph.path,0,0,lineColor(i))
        node:set{x=bind(function(t,out)
            return glyph.x+(out and -1 or 1)*offset*(1-ease(progress(t,at,each)))
          end),opacity=bind(function(t)return math.min(1,progress(t,at,each)*6)end)}
        parts.glyphs[#parts.glyphs+1]=node
      end
    end
  elseif kinetic then
    local each=duration-(kineticWords-1)*stagger
    local index=0
    for i,line in ipairs(shaped) do
      local group=root:group{x=lineX(line),y=(i-1)*lineHeight}
      parts.lines[i]=group
      for _,word in ipairs(line.words) do
        local at=index*stagger;index=index+1
        local bounds=word.path:bounds()
        local holder=group:group{x=word.x,anchor_x=bounds.x+bounds.width/2,anchor_y=bounds.y+bounds.height/2}
        ink(holder,word.path,0,0,lineColor(i))
        holder:set{opacity=bind(function(t)return math.min(1,progress(t,at,each)*6)end)}
        if style=='stretch_snap' then
          local stretch,overshoot=o.stretch or 2.8,o.overshoot or .1
          local strain=bind(function(t)
            local p=progress(t,at,each)
            return (1-p)^3+overshoot*math.sin(4*math.pi*p)*(1-p)
          end)
          holder:set{scale_x=strain:map(function(v)return math.max(.05,1+(1/stretch-1)*v)end),
            scale_y=strain:map(function(v)return math.max(.05,1+(stretch-1)*v)end),
            y=bind(function(t,out)return out and -size*.9*(1-ease(progress(t,at,each))) or 0 end)}
        else
          local depth,blur,overshoot=o.depth or 4,o.blur or 18,o.overshoot or .08
          local blurValue=bind(function(t,out)
            local p=progress(t,at,each)
            return blur*(out and (1-p) or (1-p)^2)
          end)
          holder:set{scale=bind(function(t,out)
              local p=progress(t,at,each);local travel=1-ease(p)
              return out and 1+depth*travel or 1/(1+(depth-1)*travel)+overshoot*math.sin(math.pi*p)^2
            end),blur=blurValue,effects={{type='blur',radius=blurValue}}}
        end
        parts.words[#parts.words+1]=holder
      end
    end
  elseif style=='elastic_pop' or style=='flip_cascade' then
    local count=0
    for _,line in ipairs(shaped) do count=math.max(count,#line.glyphs) end
    local lineDelay=style=='elastic_pop' and .07 or .04
    lineDelay=lineDelay*duration/preset.duration
    local each=interval((count-1)*stagger+(#shaped-1)*lineDelay)
    for i,line in ipairs(shaped) do
      local group=root:group{x=lineX(line),y=(i-1)*lineHeight}
      parts.lines[i]=group
      for j,glyph in ipairs(line.glyphs) do
        local at=(i-1)*lineDelay+(j-1)*stagger
        local cx,cy=glyph.width/2,line.height/2
        local holder=group:group{x=glyph.x,y=0,anchor_x=cx,anchor_y=cy}
        local node=ink(holder,glyph.path,0,0,lineColor(i))
        local p=bind(function(t) return progress(t,at,each) end)
        if style=='elastic_pop' then
          holder:set{y=bind(function(t,out) return (out and -1 or 1)*size*.42*(1-spring(progress(t,at,each))) end),
            scale=p:map(function(v) return .72+.28*spring(v) end),
            rotation=bind(function(t,out) return (out and -1 or 1)*((j%2==0) and 5 or -5)*(1-spring(progress(t,at,each))) end),
            opacity=p:map(function(v) return math.min(1,v*5) end)}
        else
          node:set{data=bind(function(t,out)
            local v=progress(t,at,each)
            if v>=1 then return glyph.path end
            local angle=(out and 90 or -90)*(1-spring(v))
            return glyph.path:rotate_x(angle,cx,cy,math.max(1024,size*6))
          end),opacity=p:map(function(v) return v>0 and 1 or 0 end)}
        end
        parts.glyphs[#parts.glyphs+1]=holder
      end
    end
  elseif style=='word_relay' then
    local count=0
    for _,line in ipairs(shaped) do count=count+#line.words end
    local each=interval((count-1)*stagger)
    local index=0
    for i,line in ipairs(shaped) do
      local group=root:group{x=lineX(line),y=(i-1)*lineHeight}
      parts.lines[i]=group
      for _,word in ipairs(line.words) do
        local at=index*stagger;index=index+1
        local node=ink(group,word.path,word.x,0,lineColor(i))
        node:set{y=bind(function(t,out) return (out and -20 or 20)*(1-ease(progress(t,at,each))) end),
          opacity=bind(function(t) return ease(progress(t,at,math.min(.12,each))) end)}
        parts.glyphs[#parts.glyphs+1]=node
      end
    end
    local last=shaped[#shaped]
    parts.underline=root:rectangle{x=lineX(last),y=textHeight+8,height=5,fill=accent,
      width=bind(function(t) return math.min(last.width,size)*ease(progress(t,duration-.16,.16)) end)}
  elseif style=='slice_assemble' then
    local slices=o.slices or 4
    assert(type(slices)=='number' and slices>=2 and slices<=32 and slices%1==0,'slices must be an integer from 2 to 32')
    local each=interval((slices-1)*stagger)
    for i,line in ipairs(shaped) do
      local group=root:group{x=lineX(line),y=(i-1)*lineHeight}
      parts.lines[i]=group
      local settled=ink(group,line.path,0,0,lineColor(i))
      settled:set{opacity=bind(function(t) return t>=duration and 1 or 0 end)}
      parts.settled[#parts.settled+1]=settled
      for j=1,slices do
        local y=(j-1)*line.height/slices
        local clip=group:clip{x=-size*.2,y=y,width=line.width+size*.4,height=line.height/slices}
        local node=ink(clip,line.path,size*.2,-y,lineColor(i))
        local at=(j-1)*stagger
        node:set{x=bind(function(t,out) return size*.2+(out and -1 or 1)*((j%2==0) and 1 or -1)*(line.width+size)*(1-ease(progress(t,at,each))) end),
          opacity=bind(function(t) return t>at and t<duration and 1 or 0 end)}
        parts.slices[#parts.slices+1]=node;parts.clips[#parts.clips+1]=clip
      end
    end
  else
    local each=interval((#shaped-1)*stagger)
    for i,line in ipairs(shaped) do
      local at=(i-1)*stagger
      local group=root:group{x=lineX(line),y=(i-1)*lineHeight}
      parts.lines[i]=group
      if style=='quiet_rise' then
        local clip=group:clip{x=-size*.1,y=0,width=line.width+size*.2,height=line.height}
        local node=ink(clip,line.path,size*.1,0,lineColor(i))
        node:set{y=bind(function(t,out) return (out and -1 or 1)*line.height*(1-ease(progress(t,at,each))) end),
          opacity=bind(function(t) return ease(progress(t,at,each)) end)}
        parts.clips[#parts.clips+1]=clip
      elseif style=='ribbon_reveal' then
        local pad=finite(o.padding or 16,'padding',0)
        local final=line.width+2*pad
        local function band(t,out)
          local p=progress(t,at,each)
          if out then return final*ease(p) end
          if p<.75 then return (final+size*.25)*ease(p/.75) end
          return final+size*.25*(1-ease((p-.75)/.25))
        end
        local clip=group:clip{x=bind(function(t,out) return out and final-band(t,true) or 0 end),width=bind(band),height=line.height+pad}
        local ribbon=clip:rectangle{width=bind(band),height=line.height+pad,fill=accent}
        local node=ink(clip,line.path,pad,pad/2,lineColor(i))
        node:set{x=bind(function(t,out) return out and pad-final+band(t,true) or pad end)}
        parts.clips[#parts.clips+1]=clip;parts.ribbons[#parts.ribbons+1]=ribbon
        local ribbonHeight=math.max(lineHeight,line.height+pad)+16
        group:set{y=(i-1)*ribbonHeight}
        root:set{height=(#shaped-1)*ribbonHeight+line.height+pad}
      elseif style=='focus_bloom' then
        local p=bind(function(t) return ease(progress(t,at,each)) end)
        group:set{opacity=p,blur=p:map(function(v) return 18*(1-v) end),
          scale=p:map(function(v) return 1.04-.04*v end),anchor_x=line.width/2,anchor_y=line.height/2,
          x=lineX(line),y=(i-1)*lineHeight}
        for j,glyph in ipairs(line.glyphs) do
          local node=ink(group,glyph.path,glyph.x,0,lineColor(i))
          node:set{x=p:map(function(v) return glyph.x+(j-(#line.glyphs+1)/2)*size*.065*(1-v) end)}
        end
      elseif style=='echo_slide' then
        local p=bind(function(t) return ease(progress(t,at,each)) end)
        group:set{x=bind(function(t,out) return lineX(line)+(out and 100 or -100)*(1-ease(progress(t,at,each))) end),
          opacity=p:map(function(v) return math.min(1,v*4) end)}
        for j,c in ipairs{o.echo_color_1 or '#26c5d0',o.echo_color_2 or '#ff7769'} do
          local echo=ink(group,line.path,0,0,c)
          echo:set{x=p:map(function(v) return -(3-j)*28*(1-v) end),
            opacity=p:map(function(v) return .65*(1-v) end)}
          parts.echoes[#parts.echoes+1]=echo
        end
        ink(group,line.path,0,0,lineColor(i))
      elseif style=='outline_fill' then
        local outline=group:path{data=line.path,fill='#00000000',stroke=lineColor(i),stroke_width=o.stroke_width or 1.5,
          trim_end=bind(function(t,out) return out and 1 or ease(progress(t,at,each*.55)) end),
          trim_start=bind(function(t,out) return out and 1-ease(progress(t,at,each*.55)) or 0 end),
          opacity=bind(function(t) return t>at and 1 or 0 end)}
        local fill=group:clip{x=-size*.1,width=line.width+size*.2,
          y=bind(function(t,out) return out and 0 or line.height*(1-ease(progress(t,at+each*.45,each*.55))) end),
          height=bind(function(t) return line.height*ease(progress(t,at+each*.45,each*.55)) end)}
        local node=ink(fill,line.path,size*.1,0,lineColor(i))
        node:set{y=bind(function(t,out) return out and 0 or -line.height*(1-ease(progress(t,at+each*.45,each*.55))) end)}
        parts.outlines[#parts.outlines+1]=outline;parts.clips[#parts.clips+1]=fill
      end
    end
  end
  return {root=root,parts=parts,duration=duration,exit_at=exitAt,exit_duration=exitAt and exitDuration or nil,
    exit_mode=exitMode,font_size=math.floor(size),width=maxWidth,height=root.props.height,style=style}
end
local styles={'quiet_rise','elastic_pop','ribbon_reveal','focus_bloom','flip_cascade',
  'echo_slide','outline_fill','word_relay','slice_assemble','line_led_reveal','sweep_relay','hinge_duet','cursor_conversation','arc_assembly',
  'stretch_snap','type_rush','tracking_snap','center_fold','glyph_swirl','word_fan','outline_resolve'}

-- Style descriptors contain only controls belonging to that animation. They
-- can be reused across nodes; content, typography and timing stay on the node.
local styleOptions={
  ribbon_reveal={padding=0}, echo_slide={echo_color_1='color',echo_color_2='color'},
  outline_fill={stroke_width=0}, slice_assemble={slices=2},
  outline_resolve={outline_color='color'},
  line_led_reveal={mark_width=.1,line_thickness=.1,gap=0},
  sweep_relay={subtext_delay=0,subtext_duration=.001},
  hinge_duet={header_duration=.001,subtext_delay=0,subtext_duration=.001},
  cursor_conversation={header_duration=.001,subtext_delay=0,subtext_duration=.001},
  arc_assembly={header_duration=.001,subtext_delay=0,subtext_duration=.001,
    subtext_stagger=0,arc_x=0,arc_y=0,arc_angle=0},
}
for name,controls in pairs(kineticControls) do
  styleOptions[name]=styleOptions[name] or {}
  for key,range in pairs(controls) do styleOptions[name][key]=range[1] end
end
local commonOptions={text=true,subtext=true,x=true,y=true,width=true,style=true,
  font_family=true,font_size=true,font_weight=true,font_style=true,font_stretch=true,
  letter_spacing=true,line_height=true,text_align=true,color=true,accent=true,
  line_colors=true,layer_id=true,fit=true,start=true,duration=true,stagger=true,
  exit_at=true,exit_duration=true,exit_mode=true,subtext_align=true,subtext_gap=true,
  subtext_font_family=true,subtext_font_size=true,subtext_font_weight=true,
  subtext_font_stretch=true,subtext_color=true}
local function validateStyle(name,options)
  assert(presets[name],'unknown text entrance style: '..tostring(name))
  assert(type(options)=='table',name..' expects a style options table')
  local spec=styleOptions[name] or {}
  for key,value in pairs(options) do
    local expected=spec[key]
    assert(expected~=nil,name..' does not accept style parameter '..tostring(key))
    if expected=='color' then
      assert(type(value)=='string' and value:find('%S'),key..' must be a color string')
    else
      finite(value,key,expected)
      local range=kineticControls[name] and kineticControls[name][key]
      if range then assert(value<=range[2],key..' exceeds its supported range') end
      if key=='slices' then assert(value%1==0 and value<=32,'slices must be an integer from 2 to 32') end
    end
  end
end
M.text_entrance={styles=styles}
for name in pairs(presets) do
  M.text_entrance[name]=function(options)
    if options==nil then options={} end
    validateStyle(name,options)
    local params={}
    for key,value in pairs(options) do params[key]=value end
    return {__layercake_type='text-entrance-style',name=name,params=params}
  end
end
function M._create_text_entrance(parent,options)
  assert(type(options)=='table','text_entrance requires an options table')
  local descriptor=options.style
  if descriptor==nil then descriptor=M.text_entrance.quiet_rise {} end
  assert(type(descriptor)=='table' and descriptor.__layercake_type=='text-entrance-style',
    'style must be a Layercake.text_entrance descriptor')
  validateStyle(descriptor.name,descriptor.params)
  local merged={style=descriptor.name}
  for key,value in pairs(options) do
    assert(commonOptions[key],'unknown text_entrance property '..tostring(key)..'; put style controls inside the style constructor')
    if key~='style' then merged[key]=value end
  end
  if merged.subtext_align~=nil then
    assert(merged.subtext_align=='left' or merged.subtext_align=='center' or merged.subtext_align=='right','invalid subtext_align')
  end
  if merged.subtext_font_stretch~=nil then
    finite(merged.subtext_font_stretch,'subtext_font_stretch',50)
    assert(merged.subtext_font_stretch<=200,'subtext_font_stretch must be at most 200')
  end
  for key,value in pairs(descriptor.params) do merged[key]=value end
  return M._component_in_context(parent,function()return createTextEntrance(parent,merged)end)
end
end
