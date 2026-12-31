
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local mosaicOptions={x=true,y=true,width=true,height=true,opacity=true,start=true,duration=true,
  font_family=true,font_size=true,font_weight=true,color=true,name=true,layer_id=true,blocks=true}
local blockOptions={text=true,x=true,y=true,width=true,height=true,font_family=true,font_size=true,
  font_weight=true,color=true}
local splitOptions={text=true,second_text=true,bridge_text=true,accent=true,
  x=true,y=true,width=true,height=true,opacity=true,start=true,duration=true,
  font_family=true,font_size=true,font_weight=true,color=true,name=true,layer_id=true}

local function font(o,defaults,maxSize)
  local family=U.string(o.font_family,'font_family',defaults.font_family)
  assert(family:find('%S'),'font_family must be nonempty')
  return {font_family=family,
    font_size=U.integer(o.font_size,'font_size',defaults.font_size,1,maxSize or 4096),
    font_weight=U.integer(o.font_weight,'font_weight',defaults.font_weight,1,1000)}
end

local function settings(o,theme)
  for key in pairs(o) do
    assert(mosaicOptions[key],'unsupported type_mosaic option: '..tostring(key))
  end
  local layerId
  if o.name~=nil then layerId=U.string(o.name,'name') end
  if o.layer_id~=nil then layerId=U.string(o.layer_id,'layer_id') end
  return {placement={x=U.number(o.x,'x',0,-1e9,1e9),y=U.number(o.y,'y',0,-1e9,1e9),
      width=U.number(o.width,'width',960,1,100000),
      height=U.number(o.height,'height',540,1,100000),
      opacity=U.number(o.opacity,'opacity',1,0,1),layer_id=layerId},
    start=U.number(o.start,'start',0,0,1e9),duration=U.number(o.duration,'duration',.9,.001,1e9),
    color=U.color(o.color,theme.foreground),font=font(o,{font_family=theme.font_family,font_size=96,font_weight=800})}
end

local function shape(value,key,style,maxGlyphs)
  local text=U.string(value,key)
  assert(text:find('%S') and not text:find('[\r\n]') and not text:find('\u{2028}',1,true)
    and not text:find('\u{2029}',1,true),key..' must be nonempty and one line')
  local shaped=M.text.shapes(text,style)
  local b=shaped.ink_bounds
  assert(b.width>0 and b.height>0,key..' requires visible glyph outlines')
  if maxGlyphs then
    assert(#shaped.glyphs<=maxGlyphs,key..' exceeds '..maxGlyphs..' graphemes')
  end
  return {path=shaped.path,bounds=b}
end

local function fit(ink,w,h)
  return math.min(1,w/ink.bounds.width,h/ink.bounds.height)
end

local function draw(parent,ink,scale,x,y,color)
  -- Keep the original Bézier control points in the native shaped path.
  return parent:path{data=ink.path,x=x-ink.bounds.x*scale,y=y-ink.bounds.y*scale,scale=scale,fill=color}
end

local function progress(c)
  local start,finish=c.start,c.start+c.duration
  return M.state.time():map(function(t,ctx)
    local tolerance=8*2^-52*math.max(math.abs(t),math.abs(ctx.global_time or t))
    if t<=start+tolerance then return 0 end
    if t>=finish-tolerance then return 1 end
    return (t-start)/c.duration
  end)
end

local function easeOut(p)
  return 1-(1-p)^3
end

local mosaicDirections={{-1,0},{0,1},{1,0},{0,-1}}
local function typeMosaic(parent,o,theme)
  local c=settings(o,theme)
  local w,h=c.placement.width,c.placement.height
  local blocks,layout={},{}
  for i,block in ipairs(U.array(o.blocks,'blocks',1,32)) do
    assert(type(block)=='table','type_mosaic blocks must be tables')
    for key in pairs(block) do
      assert(blockOptions[key],'unsupported type_mosaic block option: '..tostring(key))
    end
    local label=('blocks[%d].'):format(i)
    local x,y=U.number(block.x,label..'x',nil,0,w),U.number(block.y,label..'y',nil,0,h)
    local bw,bh=U.number(block.width,label..'width',nil,1,w),U.number(block.height,label..'height',nil,1,h)
    assert(x+bw<=w+1e-9 and y+bh<=h+1e-9,label..'clip must lie inside the mosaic')
    local color=U.color(block.color,c.color)
    local ink=shape(block.text,label..'text',font(block,c.font))
    local scale=fit(ink,bw,bh)
    blocks[i]={ink=ink,scale=scale,color=color}
    layout[i]={x=x,y=y,width=bw,height=bh,ink_width=ink.bounds.width*scale,ink_height=ink.bounds.height*scale}
  end

  local root=(parent.root or parent):group(c.placement)
  local parts={blocks={}}
  local clock=progress(c)
  local stagger=#blocks==1 and 0 or .45
  for i,block in ipairs(blocks) do
    local b=layout[i]
    local delay=(i-1)/math.max(1,#blocks-1)*stagger
    local direction=mosaicDirections[(i-1)%#mosaicDirections+1]
    local travel=clock:map(function(p)
      return 1-easeOut(U.clamp((p-delay)/(1-stagger)))
    end)
    local clip=root:clip{x=b.x,y=b.y,width=b.width,height=b.height}
    local holder=clip:group{width=b.width,height=b.height,
      x=travel:map(function(r) return direction[1]*b.width*r end),
      y=travel:map(function(r) return direction[2]*b.height*r end)}
    parts.blocks[i]={clip=clip,root=holder,
      ink=draw(holder,block.ink,block.scale,0,(b.height-b.ink_height)/2,block.color)}
  end
  return {root=root,parts=parts,layout={width=w,height=h,blocks=layout}}
end

H.named('type_mosaic',function(parent,o,theme)
  return M._component_in_context(parent,function() return typeMosaic(parent,o,theme) end)
end)

local function smooth(from,to,p)
  local t=U.clamp((p-from)/(to-from))
  return t*t*(3-2*t)
end

local function centeredInk(value,key,default,style,box)
  local text=U.string(value,key,default)
  assert(#text<=4096 and not text:find('%z'),key..' must be at most 4096 bytes without NUL')
  local ink=shape(text,key,style,256)
  local scale=fit(ink,box.w,box.h)
  local w,h=ink.bounds.width*scale,ink.bounds.height*scale
  return {ink=ink,scale=scale,width=w,x=box.x+(box.w-w)/2,y=box.y+(box.h-h)/2}
end

local function splitHeadline(parent,o,theme)
  for key in pairs(o) do
    assert(splitOptions[key],'unsupported split_headline option: '..tostring(key))
  end
  local w=U.number(o.width,'width',900,1,16384)
  local h=U.number(o.height,'height',430,1,16384)
  local id=o.layer_id
  if id==nil then id=o.name end
  if id~=nil then
    id=U.string(id,'layer_id')
    assert(#id<=256 and not id:find('%z'),'layer_id must be at most 256 bytes without NUL')
  end
  local placement={x=U.number(o.x,'x',0,-1e9,1e9),y=U.number(o.y,'y',0,-1e9,1e9),
    width=w,height=h,opacity=U.number(o.opacity,'opacity',1,0,1),layer_id=id}
  local start=U.number(o.start,'start',0,0,1e9)
  local duration=U.number(o.duration,'duration',1.55,.001,1e9)
  local style=font(o,{font_family=theme.font_family,font_size=160,font_weight=700},512)
  assert(not style.font_family:find('%z'),'font_family must be without NUL')
  local color=U.color(o.color,theme.foreground)
  local accent=U.color(o.accent,theme.accent)
  local first=centeredInk(o.text,'text','FIRST',style,{x=.05*w,y=.33*h,w=.90*w,h=.34*h})
  local second=centeredInk(o.second_text,'second_text','SECOND',style,{x=.05*w,y=.01*h,w=.90*w,h=.34*h})
  local bridge=centeredInk(o.bridge_text,'bridge_text','AND',style,{x=.28*w,y=.45*h,w=.44*w,h=.10*h})
  local p=progress{start=start,duration=duration}

  local root=(parent.root or parent):group(placement)
  local stage=root:clip{width=w,height=h}
  local top=stage:group{y=p:map(function(t) return -.28*h*smooth(0,.73,t) end)}
  draw(top,first.ink,first.scale,first.x,first.y,color)
  local lower=stage:clip{y=h*.60,width=w,height=h*.40}
  local bottom=lower:group{y=p:map(function(t) return h*.36*(1-smooth(.28,1,t)) end),
    opacity=p:map(function(t) return smooth(.28,.65,t) end)}
  draw(bottom,second.ink,second.scale,second.x,second.y,color)
  local divider=stage:group{opacity=p:map(function(t) return smooth(.30,.79,t) end)}
  local gap=w*.025
  local lineWidth=bridge.x-gap-w*.05
  local rule=p:map(function(t) return lineWidth*smooth(.30,1,t) end)
  for _,x in ipairs{w*.05,bridge.x+bridge.width+gap} do
    divider:rectangle{x=x,y=h*.5,width=rule,height=math.max(.5,h*.003),fill=accent}
  end
  draw(divider,bridge.ink,bridge.scale,bridge.x,bridge.y,accent)
  return {root=root,parts={first=top,second=bottom,bridge=divider},layout={width=w,height=h}}
end

H.named('split_headline',function(parent,o,theme)
  return M._component_in_context(parent,function() return splitHeadline(parent,o,theme) end)
end)

local captionOptions={text=true,caption=true,caption_color=true,gap=true,x=true,y=true,width=true,height=true,
  opacity=true,start=true,duration=true,font_family=true,font_size=true,font_weight=true,color=true,name=true,layer_id=true}

local function captionSettings(o,theme)
  for key in pairs(o) do
    assert(captionOptions[key],'unsupported split_caption option: '..tostring(key))
  end
  local id=o.layer_id
  if id==nil then id=o.name end
  if id~=nil then
    id=U.string(id,'layer_id')
    assert(#id<=256 and not id:find('%z'),'layer_id must be at most 256 bytes without NUL')
  end
  local style=font(o,{font_family=theme.font_family,font_size=160,font_weight=800},512)
  assert(not style.font_family:find('%z'),'font_family must be without NUL')
  return {placement={x=U.number(o.x,'x',0,-1e9,1e9),y=U.number(o.y,'y',0,-1e9,1e9),
      width=U.number(o.width,'width',900,1,16384),height=U.number(o.height,'height',300,1,16384),
      opacity=U.number(o.opacity,'opacity',1,0,1),layer_id=id},
    start=U.number(o.start,'start',0,0,1e9),duration=U.number(o.duration,'duration',1.25,.001,1e9),
    color=U.color(o.color,theme.foreground),font=style}
end

H.named('split_caption',function(parent,o,theme)
  return M._component_in_context(parent,function()
    local c=captionSettings(o,theme)
    local w,h=c.placement.width,c.placement.height
    local gap=U.number(o.gap,'gap',.22*h,.02*h,.60*h)
    local captionColor=U.color(o.caption_color,theme.accent)
    local captionFont=font({}, {font_family=theme.mono_family,
      font_size=math.max(1,math.min(512,math.floor(gap))),font_weight=600},512)
    assert(not captionFont.font_family:find('%z'),'caption font family must be without NUL')
    local title=centeredInk(o.text,'text','SPLIT',c.font,{x=.04*w,y=.07*h+gap/2,w=.92*w,h=.86*h-gap})
    local label=centeredInk(o.caption,'caption','IN BETWEEN',captionFont,
      {x=.12*w,y=h/2-gap*.28,w=.76*w,h=gap*.56})
    local clock=progress(c)
    local opening=clock:map(function(t) return gap*.5*smooth(0,1,t) end)
    local split=clock:map(function(t) return t>0 and 1 or 0 end)

    local root=(parent.root or parent):group(c.placement)
    local whole=draw(root,title.ink,title.scale,title.x,title.y,c.color)
    whole:set{opacity=split:map(function(p) return 1-p end)}
    local upper=root:clip{width=w,height=h/2,y=opening:map(function(d) return -d end),opacity=split}
    local lower=root:clip{width=w,height=h/2,y=opening:map(function(d) return h/2+d end),opacity=split}
    draw(upper,title.ink,title.scale,title.x,title.y,c.color)
    draw(lower,title.ink,title.scale,title.x,title.y-h/2,c.color)
    local caption=draw(root,label.ink,label.scale,label.x,label.y,captionColor)
    caption:set{opacity=clock:map(function(t) return smooth(.56,.90,t) end)}
    return {root=root,parts={whole=whole,upper=upper,lower=lower,caption=caption},layout={width=w,height=h,gap=gap}}
  end)
end)
end
