
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local common={x=true,y=true,width=true,height=true,color=true,opacity=true,name=true,layer_id=true,
  font_family=true,font_size=true,font_weight=true,font_style=true,font_stretch=true,letter_spacing=true}
local beatOptions={beats=true,period=true,punch=true,punch_duration=true}
local crashOptions={text=true,start=true,duration=true,strength=true,seed=true,accent=true,debris=true}
local zipperOptions={text=true,start=true,duration=true,angle=true,tooth_size=true,tooth_color=true,
  tape_color=true,slider_color=true}
local outlineOptions={text=true,start=true,duration=true,offset=true,stroke_width=true,accent=true,
  second_color=true}

local function titleOptions(o,theme,kind,extra,height)
  for key in pairs(o) do
    assert(common[key] or extra[key],'unsupported '..kind..' option: '..tostring(key))
  end
  local family=U.string(o.font_family,'font_family',theme.font_family)
  assert(family:find('%S') and not family:find('%z'),'font_family must be nonempty')
  local style=U.string(o.font_style,'font_style','normal')
  assert(style=='normal' or style=='italic' or style=='oblique','invalid font_style')
  if o.name~=nil then U.string(o.name,'name') end
  if o.layer_id~=nil then U.string(o.layer_id,'layer_id') end
  return {x=U.number(o.x,'x',0,-1e9,1e9),y=U.number(o.y,'y',0,-1e9,1e9),
    width=U.number(o.width,'width',720,1,100000),height=U.number(o.height,'height',height,1,100000),
    opacity=U.number(o.opacity,'opacity',1,0,1),layer_id=o.layer_id or o.name,
    color=U.color(o.color,theme.foreground),font={font_family=family,font_style=style,
      font_size=U.integer(o.font_size,'font_size',112,1,512),
      font_weight=U.integer(o.font_weight,'font_weight',800,1,1000),
      font_stretch=U.integer(o.font_stretch,'font_stretch',100,50,200),
      letter_spacing=U.number(o.letter_spacing,'letter_spacing',0,-5,50)}}
end

local function shapeTitle(value,label,font,fallback)
  local text=U.string(value,label,fallback)
  assert(#text<=4096 and text:find('%S') and not text:find('[%z\r\n]') and
    not text:find('\u{2028}',1,true) and not text:find('\u{2029}',1,true),
    label..' must be one nonempty line of at most 4096 bytes')
  local shape=M.text.shapes(text,font)
  local b=shape.ink_bounds
  assert(#shape.glyphs<=256,label..' exceeds 256 graphemes')
  assert(b.width>0 and b.height>0,label..' must have visible glyph outlines')
  return shape
end

local function fitTitle(shape,options,width,height)
  local b=shape.ink_bounds
  local scale=math.min(1,width/b.width,height/b.height)
  local cx,cy=b.x+b.width/2,b.y+b.height/2
  return {path=shape.path,bounds=b,scale=scale,cx=cx,cy=cy,
    x=options.width/2-cx*scale,y=options.height/2-cy*scale,
    width=b.width*scale,height=b.height*scale}
end

local function titleRoot(parent,options)
  parent=parent.root or parent
  return parent:group{x=options.x,y=options.y,width=options.width,height=options.height,
    opacity=options.opacity,layer_id=options.layer_id}
end

local function inkPath(parent,ink,fill,opacity)
  return parent:path{data=ink.path,x=ink.x,y=ink.y,scale=ink.scale,fill=fill,opacity=opacity}
end

local function motionPose(sample)
  local lastTime,lastGlobal,pose
  return M.state.time():map(function(time,ctx)
    local global=ctx.global_time or time
    if time~=lastTime or global~=lastGlobal then
      -- Follow the sequence clock's tolerance for decimal cuts after local-time subtraction.
      pose=sample(time,8*2^-52*math.max(math.abs(time),math.abs(global)))
      lastTime,lastGlobal=time,global
    end
    return pose
  end)
end

local function beatReplace(parent,o,theme)
  local title=titleOptions(o,theme,'beat_replace',beatOptions,200)
  local period=o.period~=nil and U.number(o.period,'period',nil,.001,1e9) or nil
  local punch=U.number(o.punch,'punch',.16,0,1)
  local settle=U.number(o.punch_duration,'punch_duration',.2,.001,1e9)
  local beats,previous={},-1
  for i,beat in ipairs(U.array(o.beats,'beats',1,64)) do
    assert(type(beat)=='table','beats entries must be records')
    for key in pairs(beat) do
      assert(key=='at' or key=='text' or key=='color','unsupported beat option: '..tostring(key))
    end
    local at=U.number(beat.at,'beat at',nil,0,1e9)
    assert(at>previous,'beat times must be strictly increasing')
    assert(not period or at<period,'period must exceed the last beat time')
    local color=U.color(beat.color,title.color)
    local shape=shapeTitle(beat.text,'beat text',title.font)
    local ink=fitTitle(shape,title,title.width/(1+punch),title.height/(1+punch))
    beats[i]={at=at,ink=ink,color=color}
    previous=at
  end

  local root=titleRoot(parent,title)
  local parts={beats={}}
  local pose=motionPose(function(time,tolerance)
    if time < -tolerance then return {index=0,scale=1} end
    local phase=math.max(0,time)
    if period then
      phase=phase%period
      if period-phase<=tolerance then phase=0 end
    end
    for i=#beats,1,-1 do
      local age=phase-beats[i].at
      if age>=-tolerance then
        return {index=i,scale=1+punch*(1-U.clamp(age/settle))^3}
      end
    end
    return {index=0,scale=1}
  end)
  for i,beat in ipairs(beats) do
    local ink=beat.ink
    local scale=pose:map(function(value) return value.index==i and ink.scale*value.scale or ink.scale end)
    parts.beats[i]=root:path{data=ink.path,fill=beat.color,scale_x=scale,scale_y=scale,
      x=title.width/2-ink.cx*scale,y=title.height/2-ink.cy*scale,
      opacity=pose:map(function(value) return value.index==i and 1 or 0 end)}
  end
  return {root=root,parts=parts,layout={width=title.width,height=title.height,beat_count=#beats}}
end

-- Each index and tick has its own reproducible 32-bit value.
local function crashHash(seed,index,tick)
  local value=(seed+index*0x9e3779b1+tick*0x85ebca6b)&0xffffffff
  value=((value~(value>>16))*0x7feb352d)&0xffffffff
  value=((value~(value>>15))*0x846ca68b)&0xffffffff
  return value~(value>>16)
end

local function crashFragments(ink,seed)
  local b=ink.bounds
  local rows=5
  local columns=U.clamp(math.floor(4*b.width/b.height+.5),4,16)
  local fragments={}
  for row=1,rows do
    local y0=b.y+(row-1)*b.height/rows-(row==1 and 1 or 0)
    local y1=b.y+row*b.height/rows+(row==rows and 1 or 0)
    local x0=b.x-1
    for column=1,columns do
      local index=(row-1)*columns+column
      local stagger=((crashHash(seed,index,0)&255)/255-.5)*.54
      local x1=column==columns and b.x+b.width+1 or b.x+(column+stagger)*b.width/columns
      local path=ink.path:clip_rect(x0,y0,x1-x0,y1-y0)
      local bounds=path:bounds()
      if bounds.width>0 and bounds.height>0 then
        fragments[#fragments+1]={path=path,index=index}
      end
      x0=x1
    end
  end
  return fragments
end

local function pixelCrash(parent,o,theme)
  local title=titleOptions(o,theme,'pixel_crash',crashOptions,240)
  local start=U.number(o.start,'start',0,0,1e9)
  local duration=U.number(o.duration,'duration',.64,.001,1e9)
  local strength=U.number(o.strength,'strength',1,0,1)
  local seed=U.integer(o.seed,'seed',1,0,2147483647)
  local accent=U.color(o.accent,theme.accent)
  local debris=U.boolean(o.debris,'debris',true)
  local shape=shapeTitle(o.text,'text',title.font)
  local ink=fitTitle(shape,title,title.width*.86,title.height*.68)
  local fragments=strength>0 and crashFragments(ink,seed) or {}
  local unit=math.min(12,ink.height/11,title.width/52,title.height/36)
  local ticks=12

  local root=titleRoot(parent,title)
  local viewport=root:clip{width=title.width,height=title.height}
  local pose=motionPose(function(time,tolerance)
    local active=strength>0 and time>=start-tolerance and time<start+duration-tolerance
    local tick=math.floor(ticks*U.clamp((time-start)/duration))
    return {active=active,tick=tick,amplitude=unit*strength*(1-.62*tick/ticks)}
  end)
  local parts={fragments={},debris={}}
  parts.title=inkPath(viewport,ink,title.color,pose:map(function(value) return value.active and 0 or 1 end))
  parts.fragment_layer=viewport:group{opacity=pose:map(function(value) return value.active and 1 or 0 end)}
  for i,fragment in ipairs(fragments) do
    local block=pose:map(function(value)
      local hash=crashHash(seed,fragment.index,value.tick+1)
      return {x=ink.x+((hash&15)-7)*value.amplitude,
        y=ink.y+(((hash>>4)&7)-3)*value.amplitude*.48,
        fill=((hash>>7)&7)==0 and accent or title.color}
    end)
    parts.fragments[i]=parts.fragment_layer:path{data=fragment.path,scale=ink.scale,
      x=block.x,y=block.y,fill=block.fill}
  end
  if debris and strength>0 then
    for i=1,16 do
      local bits=crashHash(seed,80+i,0)
      local x=title.width/2+((bits&255)/255-.5)*ink.width
      local y=title.height/2+(((bits>>8)&7)/7-.5)*ink.height
      local block=pose:map(function(value)
        local hash=crashHash(seed,80+i,value.tick+1)
        return {x=x+((hash&31)-15)*value.amplitude,
          y=y+(((hash>>5)&15)-7)*value.amplitude*.6,opacity=((hash>>9)&3)==0 and 0 or .88}
      end)
      parts.debris[i]=parts.fragment_layer:rectangle{x=block.x,y=block.y,opacity=block.opacity,
        width=unit*strength*(1+((bits>>11)&3))*.78,height=unit*strength*(1+((bits>>13)&1))*.68,
        fill=i%3==0 and title.color or accent}
    end
  end
  return {root=root,parts=parts,layout={width=title.width,height=title.height,ink_width=ink.width,
    ink_height=ink.height,fragment_count=#parts.fragments,debris_count=#parts.debris}}
end

local function smooth(p)
  return p*p*(3-2*p)
end

local function progressAt(time,tolerance,start,duration)
  if time<=start+tolerance then return 0 end
  if time>=start+duration-tolerance then return 1 end
  return U.clamp((time-start)/duration)
end

local function centeredOutline(ink)
  return ink.path:transformed{x=-ink.cx*ink.scale,y=-ink.cy*ink.scale,
    scale_x=ink.scale,scale_y=ink.scale}
end

local function outlineOffset(parent,o,theme)
  local title=titleOptions(o,theme,'outline_offset',outlineOptions,220)
  local start=U.number(o.start,'start',0,0,1e9)
  local duration=U.number(o.duration,'duration',.72,.001,1e9)
  local offset=U.number(o.offset,'offset',24,0,512)
  local stroke=U.number(o.stroke_width,'stroke_width',2,.1,20)
  local accent=U.color(o.accent,theme.accent)
  local second=U.color(o.second_color,theme.error)
  local shape=shapeTitle(o.text,'text',title.font,'OFFSET')
  local ink=fitTitle(shape,title,title.width*.86,title.height*.72)
  local outline=centeredOutline(ink)

  local root=titleRoot(parent,title)
  local pose=motionPose(function(time,tolerance)
    local p=progressAt(time,tolerance,start,duration)
    local amount=offset>0 and smooth(U.clamp(math.min(p/.32,(1-p)/.68))) or 0
    return {distance=offset*amount,opacity=.94*amount,zoom=1+.06*amount}
  end)
  local parts={outlines={}}
  local zoom=pose.zoom
  local strokeWidth=stroke/zoom
  for i,color in ipairs{accent,second} do
    local side=i==1 and 1 or -1
    parts.outlines[i]=root:path{data=outline,fill='#00000000',stroke=color,stroke_width=strokeWidth,
      stroke_join='round',scale=zoom,opacity=pose.opacity,
      x=title.width/2+(.8*side)*pose.distance,y=title.height/2-(.6*side)*pose.distance}
  end
  local scale=ink.scale*zoom
  parts.title=root:path{data=ink.path,fill=title.color,scale=scale,
    x=title.width/2-ink.cx*scale,y=title.height/2-ink.cy*scale}
  return {root=root,parts=parts,layout={width=title.width,height=title.height,
    ink_width=ink.width,ink_height=ink.height}}
end

local function zipperGap(zip,u,head)
  local p=U.clamp((head-u)/zip.spread)
  return zip.gap*smooth(p),-zip.gap*6*p*(1-p)/zip.spread
end

-- The tape, teeth and title opening share a cubic profile behind the slider.
local function traceGap(path,zip,head,from,to,side,offset)
  local first,second=head-zip.spread,head
  local direction=1
  if from>to then first,second,direction=second,first,-1 end
  local function segment(endpoint)
    local dx=(endpoint-from)/3
    local y0,slope0=zipperGap(zip,from,head)
    local y1,slope1=zipperGap(zip,endpoint,head)
    path:cubic_to(from+dx,side*(y0+offset+slope0*dx),endpoint-dx,side*(y1+offset-slope1*dx),
      endpoint,side*(y1+offset))
    from=endpoint
  end
  for _,cut in ipairs{first,second} do
    if (cut-from)*direction>0 and (to-cut)*direction>0 then segment(cut) end
  end
  if from~=to then segment(to) end
end

local function zipperTitle(parent,o,theme)
  local title=titleOptions(o,theme,'zipper_title',zipperOptions,320)
  local start=U.number(o.start,'start',0,0,1e9)
  local duration=U.number(o.duration,'duration',1.2,.001,1e9)
  local angle=(U.number(o.angle,'angle',-18,-1e9,1e9)+180)%360-180
  local side=math.min(title.width,title.height)
  local size=U.number(o.tooth_size,'tooth_size',math.min(22,side*.072),.05,math.min(128,side/4))
  local toothColor=U.color(o.tooth_color,theme.muted)
  local tapeColor=U.color(o.tape_color,theme.border)
  local sliderColor=U.color(o.slider_color,theme.accent)
  local shape=shapeTitle(o.text,'text',title.font)
  local ink=fitTitle(shape,title,title.width*.86,title.height*.74)
  local c,s=math.abs(math.cos(math.rad(angle))),math.abs(math.sin(math.rad(angle)))
  local u=(ink.width*c+ink.height*s)/2
  local v=(ink.width*s+ink.height*c)/2
  local gap=v+size*.85
  local zip={gap=gap,spread=math.max(size*4.6,math.min(gap*.9,u*.6+size*2))}
  local first,last=-u-size*2,u+zip.spread+size*1.65
  local railFrom,railTo=first-size*2.6,last+size*1.45
  local count=U.clamp(math.ceil((railTo-railFrom)/(size*1.16)),2,72)
  local pitch=(railTo-railFrom)/count

  local tooth=M._path_from_svg('M -.42 -.29 L .35 -.29 L .44 -.19 L .44 .13 L .17 .13 L .17 .48 L -.17 .48 L -.17 .13 L -.42 .13 Z')
  local body=M._path_from_svg('M -1.19 -1 L -.96 -1.13 L .64 -.62 Q 1.04 -.5 1.04 -.16 L 1.04 .16 Q 1.04 .5 .64 .62 L -.96 1.13 L -1.19 1 Z')
  local tab=M._path_from_svg('M -.7 .15 Q -.64 -.11 -.33 -.12 L .12 -.12 Q .38 -.1 .44 .18 L .73 1.56 Q .8 2.02 .4 2.06 L -.52 2.06 Q -.91 2.04 -.87 1.6 Z')
  local hole=M._path_from_svg('M -.46 1.29 L .28 1.29 L .39 1.7 L -.54 1.7 Z')
  local pull=tab:subtracted(hole)
  local empty=M.path()
  local maskTransform={x=(title.width/2-ink.x)/ink.scale,y=(title.height/2-ink.y)/ink.scale,
    rotation=angle,scale_x=1/ink.scale,scale_y=1/ink.scale}

  local root=titleRoot(parent,title)
  local viewport=root:clip{width=title.width,height=title.height}
  local pose=motionPose(function(time,tolerance)
    local progress=time>=start+duration-tolerance and 1 or U.clamp((time-start)/duration)
    return {head=first+(last-first)*smooth(progress),finished=progress==1,
      opacity=1-smooth(U.clamp((progress-.86)/.14))}
  end)
  local parts={teeth={{},{}},tapes={}}
  parts.title=inkPath(viewport,ink,title.color,pose:map(function(value) return value.finished and 1 or 0 end))
  parts.reveal=viewport:path{x=ink.x,y=ink.y,scale=ink.scale,fill=title.color,
    opacity=pose:map(function(value) return not value.finished and value.head>-u and 1 or 0 end),
    data=pose:map(function(value)
      local head=value.head
      if value.finished or head<=-u then return empty end
      if head>=u+zip.spread then return ink.path end
      -- Subtract the fabric on both sides of the opening in one native path operation.
      local edge=gap+size*2
      local leftGap=zipperGap(zip,railFrom,head)
      local fabric=M.path():move_to(railFrom,-edge):line_to(railTo,-edge):line_to(railTo,edge)
        :line_to(railFrom,edge):line_to(railFrom,leftGap)
      traceGap(fabric,zip,head,railFrom,head,1,0)
      traceGap(fabric,zip,head,head,railFrom,-1,0)
      fabric:close()
      return ink.path:subtracted(fabric:transformed(maskTransform))
    end)}
  local hardware=viewport:group{x=title.width/2,y=title.height/2,anchor_x=0,anchor_y=0,
    rotation=angle,opacity=pose.opacity}
  parts.hardware=hardware
  for row=1,2 do
    local sign=row==1 and -1 or 1
    parts.tapes[row]=hardware:path{stroke=tapeColor,stroke_width=size*.84,stroke_cap='round',
      fill='#00000000',data=pose:map(function(value)
        local offset=size*.88
        local leftGap=zipperGap(zip,railFrom,value.head)
        local path=M.path():move_to(railFrom,sign*(leftGap+offset))
        traceGap(path,zip,value.head,railFrom,railTo,sign,offset)
        return path
      end)}
  end
  for row=1,2 do
    local sign=row==1 and -1 or 1
    for i=1,count do
      local x=railFrom+pitch*(i-.75+(row-1)*.5)
      local place=pose:map(function(value)
        local displacement,slope=zipperGap(zip,x,value.head)
        return {y=sign*(displacement+size*.32),rotation=math.deg(math.atan(sign*slope))}
      end)
      parts.teeth[row][i]=hardware:path{data=tooth,fill=toothColor,x=x,y=place.y,rotation=place.rotation,
        anchor_x=0,anchor_y=0,scale_x=size,scale_y=-sign*size}
    end
  end
  parts.slider=hardware:group{x=pose.head}
  parts.slider_body=parts.slider:path{data=body,scale=size,fill=sliderColor,stroke=tapeColor,stroke_width=.09}
  parts.pull=parts.slider:path{data=pull,scale=size,fill=sliderColor,stroke=tapeColor,stroke_width=.09}
  return {root=root,parts=parts,layout={width=title.width,height=title.height,ink_width=ink.width,
    ink_height=ink.height,angle=angle,tooth_size=size,teeth_per_row=count}}
end

H.named('beat_replace',function(parent,o,theme)
  return M._component_in_context(parent,function() return beatReplace(parent,o,theme) end)
end)
H.named('pixel_crash',function(parent,o,theme)
  return M._component_in_context(parent,function() return pixelCrash(parent,o,theme) end)
end)
H.named('zipper_title',function(parent,o,theme)
  return M._component_in_context(parent,function() return zipperTitle(parent,o,theme) end)
end)
H.named('outline_offset',function(parent,o,theme)
  return M._component_in_context(parent,function() return outlineOffset(parent,o,theme) end)
end)
end
