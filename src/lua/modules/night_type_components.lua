
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local placement={x=true,y=true,width=true,height=true,opacity=true,start=true,name=true,layer_id=true}
local styleFields={font_family=true,font_size=true,font_weight=true,font_style=true,
  font_stretch=true,letter_spacing=true,color=true}
local relayOptions={chunks=true,stagger=true,duration=true,gap=true}
local chunkFields={text=true,at=true,duration=true}
local duetOptions={upper=true,lower=true,upper_style=true,lower_style=true,
  delay=true,duration=true,travel=true,pulse_color=true}
local starOptions={text=true,sparkles=true,sparkle_size=true,sparkle_color=true,period=true}
local handoffOptions={outgoing=true,incoming=true,outgoing_style=true,incoming_style=true,duration=true,gap=true}
local defocusOptions={text=true,direction=true,amount=true,duration=true,ghosts=true,ghost_color=true}
local stutterOptions={prefix=true,suffix=true,pulses=true,interval=true,duty=true}
local creditOptions={lines=true,upper_credit=true,lower_credit=true,credit_style=true,stagger=true,duration=true}
local lineFields={text=true}

local function color(value,key,fallback)
  local text=U.string(value,key,fallback)
  assert(not text:find('%z'),key..' must not contain NUL bytes')
  return M.text._math_color(text)
end

local function style(o,defaults)
  local family=U.string(o.font_family,'font_family',defaults.font_family)
  assert(family:find('%S') and not family:find('%z'),'font_family must be nonempty')
  local face=U.string(o.font_style,'font_style',defaults.font_style or 'normal')
  assert(face=='normal' or face=='italic' or face=='oblique','invalid font_style')
  return {
    font_family=family,font_style=face,
    font_size=U.integer(o.font_size,'font_size',defaults.font_size,1,512),
    font_weight=U.integer(o.font_weight,'font_weight',defaults.font_weight or 800,1,1000),
    font_stretch=U.integer(o.font_stretch,'font_stretch',defaults.font_stretch or 100,50,200),
    letter_spacing=U.number(o.letter_spacing,'letter_spacing',defaults.letter_spacing or 0,-5,50),
    color=color(o.color,'color',defaults.color),
  }
end

local function record(o,label,fields)
  assert(type(o)=='table',label..' must be a table')
  for key in pairs(o) do
    assert(styleFields[key] or fields and fields[key],label..' has an unknown field: '..tostring(key))
  end
  return o
end

local function styleOverride(o,label,defaults)
  if o==nil then return style({},defaults) end
  return style(record(o,label),defaults)
end

local function item(o,label,fields)
  if type(o)=='string' then return {text=o} end
  return record(o,label,fields)
end

local function settings(o,theme,kind,allowed,height,size,defaultStart,stretch)
  for key in pairs(o) do
    assert(placement[key] or styleFields[key] or allowed[key],
      'unsupported '..kind..' option: '..tostring(key))
  end
  local name=U.string(o.name,'name')
  local id=U.string(o.layer_id,'layer_id',name)
  assert(not name:find('%z') and not id:find('%z'),'name and layer_id must not contain NUL bytes')
  local box={
    x=U.number(o.x,'x',0,-1e9,1e9),y=U.number(o.y,'y',0,-1e9,1e9),
    width=U.number(o.width,'width',960,1,100000),height=U.number(o.height,'height',height,1,100000),
    opacity=U.number(o.opacity,'opacity',1,0,1),layer_id=id~='' and id or nil,
  }
  local font=style(o,{font_family=theme.font_family,font_size=size,font_stretch=stretch,color=theme.foreground})
  return box,font,U.number(o.start,'start',defaultStart or 0,0,1e9)
end

local function line(value,label,fallback)
  local text=U.string(value,label,fallback)
  assert(#text<=4096 and text:find('%S') and not text:find('[%z\r\n\v\f]') and
    not text:find('\u{85}',1,true) and not text:find('\u{2028}',1,true) and not text:find('\u{2029}',1,true),
    label..' must be one nonempty line of at most 4096 bytes')
  return text
end

local function shape(value,label,font,fallback)
  local glyphs=M.text.shapes(line(value,label,fallback),font)
  local bounds=glyphs.ink_bounds
  assert(#glyphs.glyphs<=256,label..' exceeds 256 graphemes')
  assert(bounds.width>0 and bounds.height>0,label..' requires visible glyph outlines')
  return glyphs
end

local function fit(shaped,fill,cx,cy,maxWidth,maxHeight)
  local b=shaped.ink_bounds
  local scale=math.min(1,maxWidth/b.width,maxHeight/b.height)
  return {path=shaped.path,color=fill,scale=scale,width=b.width*scale,
    x=cx-(b.x+b.width/2)*scale,y=cy-(b.y+b.height/2)*scale}
end

local function rootFor(parent,box)
  return (parent.root or parent):group(box)
end

local function inkPath(parent,ink,opacity,dx,dy,fill)
  return parent:path{data=ink.path,x=ink.x+(dx or 0),y=ink.y+(dy or 0),
    scale=ink.scale,fill=fill or ink.color,opacity=opacity}
end

local function smooth(p)
  p=U.clamp(p)
  return p*p*(3-2*p)
end

local function clock(start)
  return M.state.time():map(function(time,ctx)
    -- Preserve exact cue boundaries after subtracting a nested sequence origin.
    local epsilon=8*2^-52*math.max(math.abs(time),math.abs(ctx.global_time or time),start)
    local age=time-start
    return {age=math.abs(age)<=epsilon and 0 or age,epsilon=epsilon}
  end)
end

local function progress(time,offset,duration)
  local age=time.age-offset
  if age<=time.epsilon then return 0 end
  if age>=duration-time.epsilon then return 1 end
  return age/duration
end

local function captionRelay(parent,o,theme)
  local box,font,start=settings(o,theme,'caption_relay',relayOptions,240,122)
  local gap=U.number(o.gap,'gap',24,0,10000)
  local stagger=U.number(o.stagger,'stagger',.23,0,1e9)
  local duration=U.number(o.duration,'duration',.15,.001,1e9)
  local chunks=o.chunks
  if chunks==nil then chunks={'MEET','ME','AFTER','MIDNIGHT'} end
  local words,totalWidth,top,bottom={},0,math.huge,-math.huge
  for i,value in ipairs(U.array(chunks,'chunks',1,8)) do
    local label=('chunks[%d]'):format(i)
    local entry=item(value,label,chunkFields)
    local face=style(entry,font)
    local at=U.number(entry.at,label..'.at',(i-1)*stagger,0,7e9)
    local span=U.number(entry.duration,label..'.duration',duration,.001,1e9)
    local shaped=shape(entry.text,label..'.text',face)
    local b=shaped.ink_bounds
    local inkTop=b.y-shaped.line_ascent
    top,bottom=math.min(top,inkTop),math.max(bottom,inkTop+b.height)
    words[i]={shape=shaped,color=face.color,at=at,duration=span,x=totalWidth}
    totalWidth=totalWidth+b.width+gap
  end
  totalWidth=totalWidth-gap
  local scale=math.min(1,.92*box.width/totalWidth,.72*box.height/(bottom-top))
  local width=totalWidth*scale
  local left=(box.width-width)/2
  local baseline=(box.height-(bottom+top)*scale)/2
  local root=rootFor(parent,box)
  local parts={chunks={}}
  local time=clock(start)
  for i,word in ipairs(words) do
    local shaped=word.shape
    local ink={path=shaped.path,color=word.color,scale=scale,
      x=left+(word.x-shaped.ink_bounds.x)*scale,y=baseline-shaped.line_ascent*scale}
    parts.chunks[i]=inkPath(root,ink,time:map(function(t) return smooth(progress(t,word.at,word.duration)) end))
  end
  return {root=root,parts=parts,layout={width=box.width,height=box.height,ink_width=width,baseline=baseline}}
end

local function lyricDuet(parent,o,theme)
  local box,font,start=settings(o,theme,'lyric_duet',duetOptions,340,164,nil,86)
  local upperStyle=styleOverride(o.upper_style,'upper_style',{font_family='Serif',
    font_size=math.max(1,math.floor(font.font_size*.64+.5)),font_weight=400,font_style='italic',color=theme.muted})
  local lowerStyle=styleOverride(o.lower_style,'lower_style',font)
  local delay=U.number(o.delay,'delay',.32,0,1e9)
  local duration=U.number(o.duration,'duration',.44,.001,1e9)
  local travel=U.number(o.travel,'travel',box.width*.09,0,100000)
  local pulseColor=color(o.pulse_color,'pulse_color','#fff7ff')
  local upper=fit(shape(o.upper,'upper',upperStyle,'Through the quiet'),upperStyle.color,
    box.width/2,box.height*.34,.84*box.width,.24*box.height)
  local lower=fit(shape(o.lower,'lower',lowerStyle,'NEON WAKES'),lowerStyle.color,
    box.width/2,box.height*.64,.88*box.width,.28*box.height)
  local root=rootFor(parent,box)
  local viewport=root:clip{width=box.width,height=box.height}
  local time=clock(start)
  local upperPhase=time:map(function(t) return smooth(progress(t,0,duration)) end)
  local lowerPhase=time:map(function(t) return smooth(progress(t,delay,duration)) end)
  local pulse=time:map(function(t)
    local p=progress(t,delay+.39*duration,.85*duration)
    return .9*smooth(p/.52)*smooth((1-p)/.48)
  end)
  local lowerOffset=travel*(1-lowerPhase)
  local parts={
    upper=inkPath(viewport,upper,upperPhase,-travel*(1-upperPhase)),
    lower=inkPath(viewport,lower,lowerPhase,lowerOffset),
    pulse=inkPath(viewport,lower,pulse,lowerOffset,nil,pulseColor),
  }
  return {root=root,parts=parts,layout={width=box.width,height=box.height}}
end

local function starPunctuation(parent,o,theme)
  local box,font,start=settings(o,theme,'star_punctuation',starOptions,260,146)
  local count=U.integer(o.sparkles,'sparkles',4,0,8)
  local size=U.number(o.sparkle_size,'sparkle_size',math.min(box.width,box.height)*.072,.001,10000)
  local tint=color(o.sparkle_color,'sparkle_color','#ffd1f1')
  local period=U.number(o.period,'period',2.5,.001,1e9)
  local maxWidth=(count==0 and .92 or .74)*box.width
  local ink=fit(shape(o.text,'text',font,'AFTER HOURS'),font.color,box.width/2,box.height/2,maxWidth,.59*box.height)
  local margin=(box.width-ink.width)/2
  local radius=math.min(size,margin*.20,box.height*.09)
  local paths={
    M._path_from_svg('M 0 -1 Q .16 -.14 .86 0 Q .16 .14 0 1 Q -.16 .14 -.86 0 Q -.16 -.14 0 -1 Z'),
    M._path_from_svg('M -.83 -.94 L 0 -.13 L .83 -.94 L .94 -.83 L .13 0 L .94 .83 L .83 .94 L 0 .13 L -.83 .94 L -.94 .83 L -.13 0 L -.94 -.83 Z'),
  }
  local root=rootFor(parent,box)
  local time=clock(start)
  local parts={title=inkPath(root,ink,time:map(function(t) return t.age>=0 and 1 or 0 end)),sparkles={}}
  for i=1,count do
    local left=i%2==1
    local row=math.floor((i-1)/2)
    local rows=left and math.ceil(count/2) or math.floor(count/2)
    local inset=margin*(row%2==0 and .57 or .40)
    local x=left and inset or box.width-inset
    local y=box.height*(.5+(row-(rows-1)/2)*.17+(left and -.046 or .046))
    local pose=time:map(function(t)
      local turn=math.max(0,t.age)/period
      local pulse=(.5+.5*math.cos(2*math.pi*((turn+i*.183)%1)))^3
      return {opacity=t.age>=0 and .18+.82*pulse or 0,
        scale=.62+.38*pulse,rotation=(i*23+(left and 64 or -71)*turn)%360}
    end)
    local twinkle=root:group{x=x,y=y,anchor_x=0,anchor_y=0,scale=pose.scale,
      rotation=pose.rotation,opacity=pose.opacity}
    local path=paths[row%2+1]
    twinkle:path{data=path,anchor_x=0,anchor_y=0,scale=radius*1.38,fill=tint,opacity=.14}
    twinkle:path{data=path,anchor_x=0,anchor_y=0,scale=radius,fill=tint}
    parts.sparkles[i]=twinkle
  end
  return {root=root,parts=parts,layout={width=box.width,height=box.height,ink_width=ink.width}}
end

local function lyricHandoff(parent,o,theme)
  local box,font,start=settings(o,theme,'lyric_handoff',handoffOptions,260,152,.72,83)
  local outgoingStyle=styleOverride(o.outgoing_style,'outgoing_style',font)
  local incomingStyle=styleOverride(o.incoming_style,'incoming_style',font)
  local duration=U.number(o.duration,'duration',1.22,.001,1e9)
  local gap=U.number(o.gap,'gap',box.width*.085,0,box.width*.75)
  local lane=(box.width-gap)/2
  local center=box.width/2
  local outgoing=fit(shape(o.outgoing,'outgoing',outgoingStyle,'GO SOFT'),outgoingStyle.color,
    center,box.height*.46,.80*lane,.63*box.height)
  local incoming=fit(shape(o.incoming,'incoming',incomingStyle,'BURN BRIGHT'),incomingStyle.color,
    center,box.height*.54,.80*lane,.63*box.height)
  local root=rootFor(parent,box)
  local pose=clock(start):map(function(t)
    local p=progress(t,0,duration)
    -- Both lines occupy their own side lanes during the opacity overlap.
    return {
      outgoing_x=(lane/2-center)*smooth(p/.24)-.08*lane*smooth((p-.24)/.47),
      outgoing_opacity=1-smooth((p-.19)/.52),
      incoming_x=(center-lane/2)*(1-smooth((p-.72)/.28))+.095*lane*(1-smooth((p-.25)/.38)),
      incoming_opacity=smooth((p-.26)/.44),
    }
  end)
  local parts={outgoing=inkPath(root,outgoing,pose.outgoing_opacity,pose.outgoing_x),
    incoming=inkPath(root,incoming,pose.incoming_opacity,pose.incoming_x)}
  return {root=root,parts=parts,layout={width=box.width,height=box.height,gap=gap}}
end

local function defocusExit(parent,o,theme)
  local box,font,start=settings(o,theme,'defocus_exit',defocusOptions,260,158,.94,86)
  local direction=U.string(o.direction,'direction','right')
  assert(direction=='left' or direction=='right','direction must be left or right')
  local amount=U.number(o.amount,'amount',box.width*.12,0,box.width*.48)
  local travel=direction=='left' and -amount or amount
  local duration=U.number(o.duration,'duration',.84,.001,1e9)
  local count=U.integer(o.ghosts,'ghosts',4,1,8)
  local tint=color(o.ghost_color,'ghost_color','#eca7dc')
  local ink=fit(shape(o.text,'text',font,'GOING QUIET'),font.color,box.width/2,box.height/2,
    box.width*.84,box.height*.66)
  local root=rootFor(parent,box)
  local viewport=root:clip{width=box.width,height=box.height}
  local phase=clock(start):map(function(t) return progress(t,0,duration) end)
  local parts={ghosts={}}
  for i=1,count do
    local delay=(i-1)*.025
    local opacity=phase:map(function(p)
      if amount==0 then return 0 end
      local age=U.clamp((p-delay)/(1-delay))
      return .38*(4*age*(1-age))^1.35*(1-.55*p)/math.sqrt(i)
    end)
    local offset=phase:map(function(p) return travel*i/count*(.28*p+.72*smooth(p)) end)
    parts.ghosts[i]=inkPath(viewport,ink,opacity,offset,nil,tint)
  end
  local drift=phase:map(function(p) return .08*travel*smooth(p) end)
  parts.title=inkPath(viewport,ink,phase:map(function(p) return 1-smooth(p/.72) end),drift)
  return {root=root,parts=parts,layout={width=box.width,height=box.height,ink_width=ink.width}}
end

local function syllableStutter(parent,o,theme)
  local box,font,start=settings(o,theme,'syllable_stutter',stutterOptions,260,164,.15,84)
  local prefix=line(o.prefix,'prefix','AF')
  local suffix=line(o.suffix,'suffix','TERLIGHT')
  local pulses=U.integer(o.pulses,'pulses',3,1,8)
  local interval=U.number(o.interval,'interval',.17,.001,1e9)
  local duty=U.number(o.duty,'duty',.56,.1,.95)
  local shaped=shape(prefix..suffix,'title',font)
  local prefixGlyphs,bytes,visibleSuffix={},0,false
  for _,glyph in ipairs(shaped.glyphs) do
    local first,last=bytes,bytes+#glyph.text
    assert(first>=#prefix or last<=#prefix,'prefix and suffix must meet at a grapheme boundary')
    bytes=last
    local b=glyph.path:bounds()
    if b.width>0 and b.height>0 then
      if last<=#prefix then
        prefixGlyphs[#prefixGlyphs+1]=glyph
      else
        visibleSuffix=true
      end
    end
  end
  assert(#prefixGlyphs>0 and visibleSuffix,'prefix and suffix each require visible glyph outlines')
  local ink=fit(shaped,font.color,box.width/2,box.height/2,box.width*.88,box.height*.72)
  local root=rootFor(parent,box)
  local pose=clock(start):map(function(t)
    if t.age>=interval*pulses-t.epsilon then return {prefix=0,title=1} end
    if t.age<0 then return {prefix=0,title=0} end
    local cycle=t.age/interval
    local beat=math.floor(cycle+.5)
    if math.abs(t.age-beat*interval)<=t.epsilon then cycle=beat end
    local phase=cycle%1
    return {prefix=1-smooth((phase-.74*duty)/(.26*duty)),title=0}
  end)
  local parts={prefix=root:group{opacity=pose.prefix},title=inkPath(root,ink,pose.title)}
  -- Use graphemes from the complete shaping run so the resolved word keeps its advance.
  for _,glyph in ipairs(prefixGlyphs) do
    parts.prefix:path{data=glyph.path,x=ink.x+glyph.x*ink.scale,y=ink.y,scale=ink.scale,fill=ink.color}
  end
  return {root=root,parts=parts,layout={width=box.width,height=box.height,ink_width=ink.width}}
end

local function creditLockup(parent,o,theme)
  local box,font,start=settings(o,theme,'credit_lockup',creditOptions,390,152,nil,76)
  local stagger=U.number(o.stagger,'stagger',.18,0,1e9)
  local duration=U.number(o.duration,'duration',.30,.001,1e9)
  local creditStyle=styleOverride(o.credit_style,'credit_style',{font_family=font.font_family,
    font_size=math.max(1,math.floor(font.font_size*.17+.5)),font_weight=650,
    letter_spacing=2,color=theme.muted})
  local serifStyle={font_family='Serif',font_size=math.max(1,math.floor(font.font_size*.62+.5)),
    font_weight=400,font_style='italic',color=font.color}
  local values=o.lines
  if values==nil then values={'The','NIGHT LETTER','Sessions'} end
  local slots={{.42,.328,.66,.14},{.50,.505,.88,.195},{.58,.683,.66,.14}}
  local rows={}
  for i,value in ipairs(U.array(values,'lines',3,3)) do
    local label=('lines[%d]'):format(i)
    local entry=item(value,label,lineFields)
    local face=style(entry,i==2 and font or serifStyle)
    local slot=slots[i]
    rows[i]=fit(shape(entry.text,label..'.text',face),face.color,
      box.width*slot[1],box.height*slot[2],box.width*slot[3],box.height*slot[4])
  end
  local upper=fit(shape(o.upper_credit,'upper_credit',creditStyle,'AFTER HOURS'),creditStyle.color,
    box.width/2,box.height*.155,.84*box.width,.07*box.height)
  local lower=fit(shape(o.lower_credit,'lower_credit',creditStyle,'OVENLING MOTION STUDIES'),creditStyle.color,
    box.width/2,box.height*.846,.84*box.width,.07*box.height)
  local root=rootFor(parent,box)
  local parts={lines={}}
  local time=clock(start)
  local function arrive(ink,index,side)
    local phase=time:map(function(t) return smooth(progress(t,index*stagger,duration)) end)
    return inkPath(root,ink,phase,side*.032*box.width*(1-phase),.024*box.height*(1-phase))
  end
  parts.upper_credit=arrive(upper,0,0)
  for i,ink in ipairs(rows) do parts.lines[i]=arrive(ink,i,i-2) end
  parts.lower_credit=arrive(lower,4,0)
  return {root=root,parts=parts,layout={width=box.width,height=box.height}}
end

local function scoped(builder)
  return function(parent,o,theme)
    return M._component_in_context(parent,function() return builder(parent,o,theme) end)
  end
end
H.named('caption_relay',scoped(captionRelay))
H.named('lyric_duet',scoped(lyricDuet))
H.named('star_punctuation',scoped(starPunctuation))
H.named('lyric_handoff',scoped(lyricHandoff))
H.named('defocus_exit',scoped(defocusExit))
H.named('syllable_stutter',scoped(syllableStutter))
H.named('credit_lockup',scoped(creditLockup))
end
