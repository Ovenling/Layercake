
return function(M)
local C, B = {}, {}
local defaults = {
  background="#101827", surface="#202e40", surface_alt="#2b3e54",
  foreground="#f5f7fb", muted="#a9b8c9", accent="#83dfbf",
  border="#496078", shadow="#0c1420", success="#7de0ad",
  warning="#f2cb77", error="#ef8f92", info="#82b9ff", font_family="Sans Serif",
  mono_family="Monospace", radius=12, spacing=12,
}
local function options(o)
  if o == nil then return {} end
  assert(type(o)=="table", "component options must be a table")
  return o
end
local function finite(n, label, fallback)
  if n == nil then n=fallback end
  assert(type(n)=="number" and n==n and math.abs(n)<math.huge,
         label.." must be finite")
  return n
end
local function size(o, key, fallback)
  local n=finite(o[key], key, fallback)
  assert(n>=0, key.." must be non-negative")
  return n
end
local function labelBackground(o,paddingX,paddingY)
  local color=o.label_background_color or '#00000000'
  assert(type(color)=='string','label_background_color must be a color string')
  return {background_color=M.text._math_color(color),
    background_radius=size(o,'label_background_radius',0),
    background_padding_x=paddingX or 0,background_padding_y=paddingY or 0}
end
local function parentNode(parent)
  if type(parent)=="table" and parent.root then parent=parent.root end
  assert(type(parent)=="table" and type(parent.group)=="function",
         "component requires a Layercake parent node")
  return parent
end
local function root(parent,o,w,h)
  local node=parentNode(parent):group {
    x=finite(o.x,"x",0), y=finite(o.y,"y",0), width=w, height=h,
    opacity=o.opacity, name=o.name,
  }
  return node
end
local function result(node, parts)
  return {root=node, parts=parts or {}}
end
local function rect(parent,x,y,w,h,fill,radius,extra)
  local p={x=x,y=y,width=w,height=h,fill=fill,radius=radius or 0}
  for k,v in pairs(extra or {}) do p[k]=v end
  return parent:rectangle(p)
end
local function text(parent,value,x,y,w,h,t,px,color,extra)
  local p={text=tostring(value or ""),x=x,y=y+2,width=w,height=h,
           font_family=t.font_family,font_size=px or 20,color=color or t.foreground,
           vertical_align="center",wrap="none"}
  for k,v in pairs(extra or {}) do p[k]=v end
  return parent:text(p)
end
local function topRoundedPath(w,h,r)
  r=math.max(0,math.min(r,w/2,h))
  return ("M 0 %g Q 0 0 %g 0 L %g 0 Q %g 0 %g %g L %g %g L 0 %g Z")
    :format(r,r,w-r,w,w,r,w,h,h)
end
local function bottomRoundedPath(w,h,r)
  r=math.max(0,math.min(r,w/2,h))
  return ("M 0 0 L %g 0 L %g %g Q %g %g %g %g L %g %g Q 0 %g 0 %g Z")
    :format(w,w,h-r,w,h,w-r,h,r,h,h,h-r)
end
local function rightRoundedPath(w,h,r)
  r=math.max(0,math.min(r,w,h/2))
  return ("M 0 0 L %g 0 Q %g 0 %g %g L %g %g "..
    "Q %g %g %g %g L 0 %g Z")
    :format(w-r,w,w,r,w,h-r,w,h,w-r,h,h)
end
local function line(parent,x1,y1,x2,y2,color,thickness)
  return parent:path {data=("M %g %g L %g %g"):format(x1,y1,x2,y2),
                      stroke=color,stroke_width=thickness or 2,
                      stroke_cap="round",stroke_join="round"}
end
local function arcPath(cx,cy,r,start,sweep,steps)
  local out={}
  for i=0,steps do
    local angle=start+sweep*i/steps
    out[#out+1]=(i==0 and "M %g %g" or "L %g %g")
      :format(cx+math.cos(angle)*r,cy+math.sin(angle)*r)
  end
  return table.concat(out," ")
end
local function ringSectorPath(cx,cy,outer,inner,start,sweep,steps)
  local out={}
  for i=0,steps do
    local angle=start+sweep*i/steps
    out[#out+1]=(i==0 and "M %g %g" or "L %g %g")
      :format(cx+outer*math.cos(angle),cy+outer*math.sin(angle))
  end
  for i=steps,0,-1 do
    local angle=start+sweep*i/steps
    out[#out+1]=("L %g %g")
      :format(cx+inner*math.cos(angle),cy+inner*math.sin(angle))
  end
  out[#out+1]="Z"
  return table.concat(out," ")
end
local function accentRail(parent,w,h,r,color)
  local clip=parent:mask{x=0,y=0,width=w,height=h,shape="Rectangle",radius=r}
  return rect(clip,0,0,5,h,color)
end
local function entries(value,label)
  if value == nil then return {} end
  assert(type(value)=="table", label.." must be an array")
  return value
end
local function clamp01(value)
  return math.max(0,math.min(1,value))
end
local function ease(p,kind)
  p=clamp01(p)
  if kind=="linear" then return p end
  if kind=="ease_in_out" then return p*p*(3-2*p) end
  assert(kind==nil or kind=="ease_out","unknown component easing")
  return 1-(1-p)^3
end
local function transition(ctx,at,duration,kind)
  return ease(duration==0 and (ctx.time>=at and 1 or 0) or
    (ctx.time-at)/duration,kind)
end
local function semanticColor(kind,t)
  return kind=="error" and t.error or kind=="warning" and t.warning or
    kind=="success" and t.success or kind=="info" and t.info or t.accent
end
local function prettyJson(value)
  local raw=type(value)=="table" and M.data.to_json(value) or tostring(value)
  raw=M.data.to_json(M.data.from_json(raw))
  local result,depth,quoted,escaped={},0,false,false
  local function newline()
    result[#result+1]="\n"..string.rep("  ",depth)
  end
  for i=1,#raw do
    local char=raw:sub(i,i)
    if quoted then
      result[#result+1]=char
      if escaped then escaped=false
      elseif char=="\\" then escaped=true
      elseif char=='"' then quoted=false end
    elseif char=='"' then quoted=true;result[#result+1]=char
    elseif char=="{" or char=="[" then
      result[#result+1]=char
      if raw:sub(i+1,i+1)~=(char=="{" and "}" or "]") then
        depth=depth+1;newline()
      end
    elseif char=="}" or char=="]" then
      if raw:sub(i-1,i-1)~=(char=="}" and "{" or "[") then
        depth=depth-1;newline()
      end
      result[#result+1]=char
    elseif char=="," then result[#result+1]=char;newline()
    elseif char==":" then result[#result+1]=": "
    else result[#result+1]=char end
  end
  return table.concat(result)
end
local function mixColor(a,b,p)
  if type(a)~="string" or type(b)~="string" or
    not a:match("^#%x%x%x%x%x%x$") or not b:match("^#%x%x%x%x%x%x$") then
    return p<.5 and a or b
  end
  local channels={}
  for i=2,6,2 do
    local first=tonumber(a:sub(i,i+1),16)
    local last=tonumber(b:sub(i,i+1),16)
    channels[#channels+1]=math.floor(first+(last-first)*p+.5)
  end
  return ("#%02x%02x%02x"):format(table.unpack(channels))
end
local function selectionMotion(initial,paint)
  local tracks,owner={},nil
  local baseline
  local function sample(time)
    local value=baseline
    for _,track in ipairs(tracks) do
      if time<track.at then break end
      local p=transition({time=time},track.at,track.duration,track.easing)
      value=track.from+(track.to-track.from)*p
    end
    return value
  end
  return function(stage,timing,to)
    stage=parentNode(stage)
    assert(owner==nil or owner==stage,"selection animations must share a stage")
    local at=finite(timing.at,"animation at",0)
    if #tracks==0 then baseline=type(initial)=="function" and initial() or initial end
    assert(#tracks==0 or at>=tracks[#tracks].at,"selection animations must be scheduled in time order")
    local from=finite(timing.from,"from",sample(at))
    tracks[#tracks+1]={at=at,duration=size(timing,"duration",.25),
      easing=timing.easing,from=from,to=to}
    if not owner then
      owner=stage
      owner:on_frame(function(ctx) paint(sample(ctx.time)) end)
    end
  end
end
local function animatedSelection(component,indicator,labels,count,initial,position,colors)
  local selected=initial or 1
  local function apply(from,to,p)
    assert(to>=1 and to<=count and to%1==0,"selected item is out of range")
    from=math.max(1,math.min(count,from))
    indicator:show(true)
    local ax,ay,aw,ah=position(from)
    local bx,by,bw,bh=position(to)
    indicator:set{x=ax+(bx-ax)*p,y=ay+(by-ay)*p,
      width=aw+(bw-aw)*p,height=ah+(bh-ah)*p}
    local active=math.floor((p<.5 and from or to)+.5)
    for i,label in pairs(labels) do
      if label then label:set{color=i==active and colors[1] or colors[2]} end
    end
  end
  if count>0 then apply(selected,selected,1) else indicator:show(false) end
  function component:set_state(state)
    state=options(state)
    local next=finite(state.selected,"selected",selected)
    local from=finite(state.from,"from",selected)
    local progress=state.progress==nil and 1 or clamp01(finite(state.progress,"progress"))
    if count>0 then apply(from,next,progress) end
    selected=next
    return self
  end
  local schedule=selectionMotion(function() return selected end,function(value)
    apply(value,math.floor(value+.5),0)
  end)
  function component:animate_to(stage,timing)
    timing=options(timing)
    local to=finite(timing.selected,"selected")
    assert(to>=1 and to<=count and to%1==0,"selected item is out of range")
    schedule(stage,timing,to)
    selected=to
    return self
  end
  return component
end
local function named(name, builder)
  B[name]=builder
  C[name]=function(parent,o) return builder(parent,options(o),defaults) end
end
function C.with_theme(overrides)
  overrides=options(overrides)
  local theme={}
  for k,v in pairs(defaults) do theme[k]=v end
  for k,v in pairs(overrides) do
    assert(defaults[k]~=nil, "unknown component theme key: "..tostring(k))
    theme[k]=v
  end
  local bound={theme=theme,pretty_json=prettyJson}
  for name,builder in pairs(B) do
    bound[name]=function(parent,o) return builder(parent,options(o),theme) end
  end
  return bound
end
function C.names()
  local names={}
  for name in pairs(B) do names[#names+1]=name end
  table.sort(names)
  return names
end
function C.pretty_json(value) return prettyJson(value) end

-- Shared vector icons avoid dependence on installed icon fonts.


named("surface", function(parent,o,t)
  local w=size(o,"width",320)
  local h=size(o,"height",180)
  local n=root(parent,o,w,h)
  local bg=rect(n,0,0,w,h,o.fill or t.surface,o.radius or t.radius,
    {stroke=o.stroke or t.border,stroke_width=o.stroke_width or 0})
  if type(o.content)=="function" then o.content(n) end
  return result(n,{surface=bg,content=n})
end)

named("app_window", function(parent,o,t)
  local w=size(o,"width",720)
  local h=size(o,"height",460)
  local n=root(parent,o,w,h)
  local body=rect(n,0,0,w,h,o.fill or t.surface,o.radius or t.radius)
  local header=n:path{data=topRoundedPath(w,44,o.radius or t.radius),
    fill=o.header_fill or t.surface_alt}
  for i,color in ipairs({t.error,t.warning,t.success}) do
    n:ellipse{x=16+(i-1)*20,y=16,width=10,height=10,fill=color}
  end
  local title=text(n,o.title or "Application",86,5,w-172,34,t,17,t.foreground,
    {text_align="center"})
  local content=n:group{x=0,y=44,width=w,height=h-44}
  if type(o.content)=="function" then o.content(content) end
  return result(n,{surface=body,header=header,title=title,content=content})
end)

named("browser_window", function(parent,o,t)
  local w=size(o,"width",720)
  local h=size(o,"height",460)
  local n=root(parent,o,w,h)
  local body=rect(n,0,0,w,h,o.fill or t.surface,o.radius or t.radius)
  local header=n:path{data=topRoundedPath(w,44,o.radius or t.radius),
    fill=o.header_fill or t.surface_alt}
  for i,color in ipairs({t.error,t.warning,t.success}) do
    n:ellipse{x=16+(i-1)*20,y=16,width=10,height=10,fill=color}
  end
  local address=rect(n,84,6,w-100,32,o.address_fill or t.background,8)
  local url=text(n,o.url or "example.com",98,6,w-128,32,t,14,t.muted)
  local content=n:group{x=0,y=44,width=w,height=h-44}
  if type(o.page)=="function" then o.page(content)
  elseif type(o.content)=="function" then o.content(content) end
  return result(n,{surface=body,header=header,address=address,url=url,content=content})
end)

named("device_frame", function(parent,o,t)
  local kind=o.kind or "phone"
  assert(kind=="phone" or kind=="tablet" or kind=="monitor" or kind=="tv" or
    kind=="laptop","unknown device frame kind")
  local portable=kind=="phone" or kind=="tablet"
  local w=size(o,"width",kind=="phone" and 300 or kind=="tablet" and 480 or 640)
  local h=size(o,"height",kind=="phone" and 560 or kind=="tablet" and 640 or 400)
  local n=root(parent,o,w,h)
  local shellH=portable and h or h*.82
  local radius=size(o,"radius",kind=="phone" and 34 or kind=="tablet" and 24 or 12)
  local inset=size(o,"bezel",portable and 12 or 14)
  assert(w>2*inset and shellH>2*inset,"device bezel must leave a visible screen")
  local screenRadius=size(o,"screen_radius",portable and math.max(0,radius-inset) or 4)
  local parts={buttons={}}
  parts.shell=rect(n,0,0,w,shellH,o.fill or t.shadow,radius)
  parts.screen=rect(n,inset,inset,w-2*inset,shellH-2*inset,o.screen_fill or t.background,screenRadius)
  parts.content=n:mask{x=inset,y=inset,width=w-2*inset,height=shellH-2*inset,
    shape="Rectangle",radius=screenRadius}
  if type(o.content)=="function" then o.content(parts.content) end
  if kind=="monitor" then
    parts.stand=n:group{y=shellH,width=w,height=h-shellH}
    rect(parts.stand,w*.45,0,w*.1,h-shellH-8,o.fill or t.shadow,3)
    rect(parts.stand,w*.3,h-shellH-10,w*.4,10,o.fill or t.shadow,4)
  elseif kind=="tv" then
    parts.stand=n:group{y=shellH,width=w,height=h-shellH}
    line(parts.stand,w*.2,0,w*.14,h-shellH-3,o.fill or t.shadow,8)
    line(parts.stand,w*.8,0,w*.86,h-shellH-3,o.fill or t.shadow,8)
  elseif kind=="laptop" then
    parts.base=rect(n,0,shellH+3,w,h-shellH-3,o.base_fill or t.surface_alt,7)
    rect(n,w*.4,shellH+5,w*.2,5,o.fill or t.shadow,3)
  end
  local function accessory(spec,notch)
    local edge=spec.edge or (notch and (o.notch_position or "top") or "right")
    assert(edge=="top" or edge=="bottom" or edge=="left" or edge=="right","unknown device accessory edge")
    local position=finite(spec.position,"accessory position",.5)
    assert(position>=0 and position<=1,"accessory position must be between zero and one")
    local horizontal=edge=="top" or edge=="bottom"
    local length=size(spec,"length",notch and size(spec,"width",portable and w*.2 or 24) or 30)
    local thickness=size(spec,"thickness",notch and size(spec,"height",8) or 4)
    local aw,ah=horizontal and length or thickness,horizontal and thickness or length
    local x=horizontal and math.max(0,math.min(w-aw,w*position-aw/2)) or
      (edge=="left" and (notch and inset or -thickness) or (notch and w-inset-thickness or w))
    local y=horizontal and (edge=="top" and (notch and inset or -thickness) or
      (notch and shellH-inset-thickness or shellH)) or
      math.max(0,math.min(shellH-ah,shellH*position-ah/2))
    return rect(n,x,y,aw,ah,spec.fill or o.fill or t.shadow,size(spec,"radius",thickness/2))
  end
  if o.notch~=false and (o.notch~=nil or kind=="phone") then
    parts.notch=accessory(type(o.notch)=="table" and o.notch or {},true)
  end
  local buttons=o.side_buttons
  if buttons==nil or buttons==true then
    buttons=portable and {{edge="left",position=.25,length=24},
      {edge="left",position=.34,length=40},{edge="right",position=.3,length=42}} or {}
  end
  if buttons~=false then
    for i,spec in ipairs(entries(buttons,"side buttons")) do
      if spec.enabled~=false then parts.buttons[#parts.buttons+1]=accessory(spec,false) end
    end
  end
  return result(n,parts)
end)

named("dialog", function(parent,o,t)
  local w=size(o,"width",420)
  local h=size(o,"height",220)
  local n=root(parent,o,w,h)
  local bg=rect(n,0,0,w,h,t.surface,t.radius,{stroke=t.border,stroke_width=1})
  local title=text(n,o.title or "Confirm",24,20,w-48,36,t,24)
  local body=text(n,o.message or "",24,64,w-48,h-126,t,17,t.muted,{wrap="word"})
  local content=n:group{x=24,y=64,width=w-48,height=h-126}
  return result(n,{surface=bg,title=title,message=body,content=content})
end)

named("split_pane", function(parent,o,t)
  local w=size(o,"width",720)
  local h=size(o,"height",420)
  local n=root(parent,o,w,h)
  local fraction=finite(o.fraction,"fraction",.32)
  assert(fraction>0 and fraction<1,"split pane fraction must be between zero and one")
  rect(n,0,0,w,h,t.surface,t.radius)
  local boundary=w*fraction
  rect(n,boundary,0,1,h,t.border)
  local left=n:group{x=0,y=0,width=boundary,height=h}
  local right=n:group{x=boundary+1,y=0,width=w-boundary-1,height=h}
  if type(o.left)=="function" then o.left(left) end
  if type(o.right)=="function" then o.right(right) end
  return result(n,{left=left,right=right})
end)

named("button", function(parent,o,t)
  local w=size(o,"width",148)
  local h=size(o,"height",44)
  local variant=o.variant or "primary"
  local raised=variant=="raised"
  assert(variant=="primary" or variant=="secondary" or variant=="destructive" or
         variant=="icon" or variant=="raised" or variant=="flat",
         "unknown button variant")
  local d=raised and size(o,"depth",5) or 0
  local radius=o.radius or 10
  local n=root(parent,o,w,h+d)
  local parts={}
  local fill=o.fill or (variant=="secondary" and t.surface_alt or
    variant=="destructive" and t.error or t.accent)
  if raised then
    parts.bottom=rect(n,0,d,w,h,o.edge_fill or mixColor(fill,t.shadow,.4),radius)
    parts.right=parts.bottom
  end
  local face=n:group{x=0,y=0,width=w,height=h}
  local foreground=o.color or (variant=="secondary" and t.foreground or t.background)
  parts.face=rect(face,0,0,w,h,fill,radius)
  if variant=="icon" then
    parts.icon=B.icon(face,{x=(w-24)/2,y=(h-24)/2,width=24,height=24,
      symbol=o.icon or "plus",color=foreground},t).root
  else
    parts.label=text(face,o.text or "Button",12,0,w-24,h,t,o.font_size or 17,
                     foreground,{text_align="center",font_weight=650})
  end
  parts.face_group=face
  local c=result(n,parts)
  function c:set_state(state)
    state=options(state)
    local press=state.press
    if press==nil then press=state.pressed and 1 or 0 end
    press=finite(press,"press",0)
    assert(press>=0 and press<=1,"button press must be between zero and one")
    face:set{y=d*press}
    if state.text~=nil and parts.label then parts.label:set{text=tostring(state.text)} end
    return self
  end
  function c:click(stage,timing)
    timing=options(timing)
    local at=finite(timing.at,"click at",0)
    local down=size(timing,"press_duration",.08)
    local hold=size(timing,"hold_duration",.04)
    local up=size(timing,"release_duration",.12)
    assert(down>0 and up>0,"click press and release durations must be positive")
    local duration=down+hold+up
    local pulse=parentNode(stage):sequence{start=at,duration=duration+.001}
    pulse:on_frame(function(ctx)
      local time=ctx.time
      local p=0
      if time>=0 and time<down then p=ease(time/down,timing.easing)
      elseif time<down+hold then p=1
      elseif time<down+hold+up then p=1-ease((time-down-hold)/up,timing.easing) end
      self:set_state{press=math.max(0,math.min(1,p))}
    end)
    return self
  end
  c:set_state{press=o.press,pressed=o.pressed}
  return c
end)

named("button_group", function(parent,o,t)
  local items=entries(o.items,"button group items")
  local w=size(o,"width",500)
  local h=size(o,"height",44)
  local n=root(parent,o,w,h)
  local parts={buttons={}}
  local gap=size(o,"gap",8)
  local itemWidth=(w-math.max(0,#items-1)*gap)/math.max(1,#items)
  for i,item in ipairs(items) do
    local spec=type(item)=="table" and item or {text=item}
    parts.buttons[i]=B.button(n,{x=(i-1)*(itemWidth+gap),width=itemWidth,height=h,
      text=spec.text,variant=spec.variant or o.variant,fill=spec.fill},t)
  end
  return result(n,parts)
end)
named("tabs", function(parent,o,t)
  local items=entries(o.items,"tabs items")
  local w=size(o,"width",500)
  local h=size(o,"height",42)
  local n=root(parent,o,w,h)
  local parts={tabs={}}
  local variant=o.variant or "underline"
  assert(variant=="underline" or variant=="pills" or variant=="segmented",
    "unknown tabs variant")
  if variant=="segmented" then rect(n,0,0,w,h,t.surface_alt,9) end
  local itemWidth=w/math.max(1,#items)
  parts.indicator=rect(n,variant=="underline" and 0 or 3,
    variant=="underline" and h-3 or 3,
    variant=="underline" and itemWidth or itemWidth-6,
    variant=="underline" and 3 or h-6,t.accent,variant=="underline" and 1 or 8)
  for i,item in ipairs(items) do
    local x=(i-1)*itemWidth
    local label=text(n,item,x,0,itemWidth,h-3,t,16,i==(o.selected or 1) and t.foreground or t.muted,
      {text_align="center"})
    parts.tabs[i]=label
  end
  return animatedSelection(result(n,parts),parts.indicator,parts.tabs,#items,
    o.selected or 1,function(i)
      return (i-1)*itemWidth+(variant=="underline" and 0 or 3),
        variant=="underline" and h-3 or 3,
        variant=="underline" and itemWidth or itemWidth-6,
        variant=="underline" and 3 or h-6
    end,{t.foreground,t.muted})
end)
named("sidebar", function(parent,o,t)
  local w=size(o,"width",230)
  local h=size(o,"height",420)
  local n=root(parent,o,w,h)
  local parts={rows={}}
  local items=entries(o.items,"sidebar items")
  parts.surface=rect(n,0,0,w,h,t.surface,t.radius)
  parts.title=text(n,o.title or "Workspace",18,13,w-36,38,t,18)
  parts.indicator=rect(n,8,58,w-16,38,t.surface_alt,8)
  for i,item in ipairs(items) do
    local y=58+(i-1)*43
    parts.rows[i]=text(n,type(item)=="table" and item.title or item,22,y,w-44,38,t,16)
  end
  return animatedSelection(result(n,parts),parts.indicator,parts.rows,#items,
    o.selected or 1,function(i) return 8,58+(i-1)*43,w-16,38 end,
    {t.foreground,t.muted})
end)
named("toolbar", function(parent,o,t)
  local w=size(o,"width",600)
  local h=size(o,"height",52)
  local n=root(parent,o,w,h)
  local parts={buttons={}}
  local items=entries(o.items,"toolbar items")
  rect(n,0,0,w,h,t.surface,t.radius)
  for i,item in ipairs(items) do
    parts.buttons[i]=B.button(n,{x=8+(i-1)*100,y=6,width=92,height=h-12,
      text=type(item)=="table" and item.text or item,fill=t.surface_alt,color=t.foreground},t)
  end
  return result(n,parts)
end)
named("breadcrumb", function(parent,o,t)
  local items=entries(o.items,"breadcrumb items")
  local w,h=size(o,"width",600),size(o,"height",34)
  local capacity=size(o,"max_items",math.max(#items,8))
  assert(capacity%1==0 and capacity>=#items,"max_items must fit breadcrumb items")
  local n=root(parent,o,w,h)
  local parts={items={},segments={}}
  local gap=size(o,"gap",8)
  local px=size(o,"font_size",15)
  for i=1,capacity do
    local clip=n:clip{width=w,height=h}
    local group=clip:group{width=w,height=h}
    local separator=i>1 and text(group,"›",0,-2,10,h,t,px+3,t.muted,{text_align="center"})
    local label=text(group,"",0,-2,w,h,t,px)
    parts.items[i]=label
    parts.segments[i]={root=group,clip=clip,label=label,separator=separator}
  end
  local current,baseline={},{}
  local tracks,owner={},nil
  local function copy(value)
    local out={};for i,item in ipairs(value) do out[i]=item end;return out
  end
  local measurements,measurementCount={},0
  local function paint(values,opacity)
    local x=0
    local last=0
    for i,item in ipairs(values) do
      if item~=nil and (not opacity or opacity[i]>0) then last=i end
    end
    for i,part in ipairs(parts.segments) do
      local item=values[i]
      local value=type(item)=="table" and (item.text or item.label or "") or item
      local alpha=opacity and opacity[i] or (item~=nil and 1 or 0)
      if item~=nil then
        local label=tostring(value)
        local measure=measurements[label]
        if not measure then
          local shape=M.text.shapes(label,{font_size=math.max(1,math.floor(px+.5)),
            font_family=t.font_family,font_weight=400})
          local ink=shape.ink_bounds
          local advance=M.text.measure_text(label,{width=100000,font_size=px,
            font_family=t.font_family,wrap="none"}).width
          measure={left=math.max(0,-ink.x),width=math.max(1,advance,ink.x+ink.width)}
          if measurementCount>=128 then measurements={};measurementCount=0 end
          measurementCount=measurementCount+1
          measurements[label]=measure
        end
        local prefix=i>1 and 10+gap*2 or 0
        local extent=prefix+measure.left+measure.width
        part.clip:set{x=x,width=extent}
        part.root:set{x=-extent*(1-alpha),y=0,width=extent,opacity=1}
        part.label:set{text=label,x=prefix+measure.left,width=measure.width,color=i==last and t.foreground or t.muted}
        if part.separator then part.separator:set{x=gap} end
        x=x+extent
      else part.root:set{opacity=1} end
      part.clip:show(item~=nil and alpha>0)
    end
  end
  local function sample(time)
    local active
    for _,track in ipairs(tracks) do if time>=track.at then active=track else break end end
    if not active then return copy(baseline),nil end
    local values,alpha,ranks,order={},{},{},0
    for i=1,capacity do
      local a,b=active.from[i],active.to[i]
      local first=active.from_alpha and active.from_alpha[i] or (a and 1 or 0)
      if b and (a~=b or first~=1) then ranks[i]=order;order=order+1 end
    end
    -- Retract the outermost branch into its predecessor before retracting that predecessor.
    for i=capacity,1,-1 do
      local first=active.from_alpha and active.from_alpha[i] or (active.from[i] and 1 or 0)
      if active.from[i] and not active.to[i] and first>0 then ranks[i]=order;order=order+1 end
    end
    for i=1,capacity do
      local a,b=active.from[i],active.to[i]
      local first=active.from_alpha and active.from_alpha[i] or (a and 1 or 0)
      local last=b and 1 or 0
      if a~=b or first~=last then
        local p=transition({time=time},active.at+(ranks[i] or 0)*active.stagger,active.duration,active.easing)
        values[i]=a and b and (p<.5 and a or b) or (a or b)
        alpha[i]=first+(last-first)*p
      else values[i]=b;alpha[i]=last end
    end
    return values,alpha
  end
  local c=result(n,parts)
  function c:set_state(state)
    state=options(state)
    local values=entries(state.items or current,"breadcrumb items")
    assert(#values<=capacity,"breadcrumb items exceed max_items")
    current=copy(values);baseline=copy(values);paint(values)
    return self
  end
  function c:animate_to(stage,timing)
    timing=options(timing)
    local target=copy(entries(timing.items,"breadcrumb items"))
    assert(#target<=capacity,"breadcrumb items exceed max_items")
    local at=finite(timing.at,"animation at",0)
    assert(#tracks==0 or at>=tracks[#tracks].at,"breadcrumb animations must be scheduled in time order")
    local from,fromAlpha=sample(at)
    if fromAlpha then for i=1,capacity do if fromAlpha[i]==0 then from[i]=nil end end end
    tracks[#tracks+1]={from=from,from_alpha=fromAlpha,to=target,at=at,duration=size(timing,"duration",.25),
      stagger=size(timing,"stagger",0),easing=timing.easing}
    current=target
    local stageNode=parentNode(stage)
    assert(owner==nil or owner==stageNode,"breadcrumb animations must share a stage")
    if not owner then
      owner=stageNode
      owner:on_frame(function(ctx)
        local values,alpha=sample(ctx.time);paint(values,alpha)
      end)
    end
    return self
  end
  c:set_state{items=items}
  return c
end)
named("menu", function(parent,o,t)
  local items=entries(o.items,"menu items")
  local w,row=size(o,"width",260),size(o,"row_height",38)
  local h=size(o,"height",#items*row+16)
  local n=root(parent,o,w,h)
  local gap=size(o,"submenu_gap",8)
  local panels,count={},0
  local maxDepth,maxHeight=0,h
  local function build(parentItems,x,y,depth,owner)
    assert(depth<=8,"nested menu depth exceeds eight levels")
    local height=depth==0 and h or #parentItems*row+16
    local viewport=depth>0 and n:clip{x=x,y=y,width=w,height=height} or nil
    local canvas=viewport or n
    local panel=depth>0 and canvas:group{width=w,height=height,opacity=0} or n
    local parts={rows={},submenus={},surface=rect(panel,0,0,w,height,t.surface,t.radius,
      {stroke=t.border,stroke_width=1})}
    parts.indicator=rect(panel,6,8,w-12,row,t.surface_alt,7)
    local c=animatedSelection(result(panel,parts),parts.indicator,parts.rows,#parentItems,
      1,function(i)return 6,8+(i-1)*row,w-12,row end,{t.foreground,t.muted})
    -- Labels must exist before the selection helper paints their colors.
    for i,entry in ipairs(parentItems) do
      count=count+1;assert(count<=256,"nested menu exceeds 256 items")
      local item=type(entry)=="table" and entry or {title=entry}
      local py=8+(i-1)*row
      if item.separator then line(panel,10,py+row/2,w-10,py+row/2,t.border,1)
      else
        parts.rows[i]=text(panel,item.title or "",14,py-2,w-82,row,t,16)
        if item.shortcut then text(panel,item.shortcut,w-78,py-2,66,row,t,13,t.muted,{text_align="right"}) end
        if item.children then
          assert(type(item.children)=="table","menu children must be an item list")
          text(panel,"›",w-20,py-2,14,row,t,18,t.muted)
          parts.submenus[i]=build(entries(item.children,"submenu items"),x+w+gap,y+py,depth+1,c)
        end
      end
    end
    if depth>0 and #parentItems>0 then c:set_state{selected=1}
    else parts.indicator:show(false) end
    if viewport then viewport:show(false);parts.clip=viewport end
    panels[#panels+1]={component=c,viewport=viewport,depth=depth,owner=owner}
    maxDepth=math.max(maxDepth,depth);maxHeight=math.max(maxHeight,y+height)
    return c
  end
  local c=build(items,0,0,0)
  local selected=o.selected
  local selectedState=c.set_state
  if selected then selectedState(c,{selected=selected}) end
  -- The menu extent includes all floating panels, so callers can reserve space before opening.
  n:set{width=(maxDepth+1)*w+maxDepth*gap,height=maxHeight}
  local function copy(path)
    local out={};for i,v in ipairs(path)do out[i]=v end;return out
  end
  local function branches(path)
    local set,node={},c
    for _,index in ipairs(entries(path,"menu open_path")) do
      index=finite(index,"submenu index")
      assert(index%1==0 and node.parts.submenus[index],"menu path must refer to nested menus")
      node=node.parts.submenus[index];set[node]=true
    end
    return set
  end
  local openPath=copy(o.open_path or {})
  local baseline,tracks,owner=copy(openPath),{},nil
  local function sample(time)
    local active
    for _,track in ipairs(tracks) do if time>=track.at then active=track else break end end
    local alpha={}
    if not active then
      for panel in pairs(branches(baseline)) do alpha[panel]=1 end
    else
      local p=transition({time=time},active.at,active.duration,active.easing)
      for _,record in ipairs(panels) do
        local panel=record.component
        local first,last=active.from[panel] or 0,active.to[panel] or 0
        alpha[panel]=first+(last-first)*p
      end
    end
    return alpha
  end
  local function paint(alpha)
    for _,record in ipairs(panels) do
      if record.viewport then
        local value=alpha[record.component] or 0
        record.viewport:show(value>0)
        record.component.root:set{opacity=value,x=-size(o,"open_distance",20)*(1-value)}
      end
    end
  end
  function c:set_state(state)
    state=options(state)
    if state.selected~=nil then selectedState(self,state) end
    if state.open_path~=nil then
      branches(state.open_path);openPath=copy(state.open_path);baseline=copy(openPath)
      paint(sample(-math.huge))
    end
    return self
  end
  function c:animate_open(stage,timing)
    timing=options(timing)
    local path=copy(entries(timing.path or timing.open_path or {},"menu path"))
    branches(path)
    local at=finite(timing.at,"animation at",0)
    assert(#tracks==0 or at>=tracks[#tracks].at,"menu animations must be scheduled in time order")
    local target={};for panel in pairs(branches(path))do target[panel]=1 end
    tracks[#tracks+1]={from=sample(at),to=target,at=at,duration=size(timing,"duration",.25),easing=timing.easing}
    openPath=path
    local stageNode=parentNode(stage)
    assert(owner==nil or owner==stageNode,"menu animations must share a stage")
    if not owner then
      owner=stageNode;owner:on_frame(function(ctx)paint(sample(ctx.time))end)
    end
    return self
  end
  paint(sample(-math.huge))
  return c
end)

local function fieldFontSize(o,h)
  return size(o,"font_size",math.floor(math.max(16,math.min(20,h*.28))+.5))
end
named("text_field", function(parent,o,t)
  local w,h=size(o,"width",320),size(o,"height",44)
  local px,padding=fieldFontSize(o,h),size(o,"padding",14)
  local n=root(parent,o,w,h)
  local parts={}
  parts.surface=rect(n,0,0,w,h,o.fill or t.surface_alt,o.radius or 9,
    {stroke=o.focused and t.accent or t.border,stroke_width=1})
  parts.value=text(n,o.value or o.placeholder or "",padding,-2,math.max(0,w-padding*2),h,t,px,
    o.value and t.foreground or t.muted)
  parts.caret=rect(n,padding,(h-px*1.2)/2,2,px*1.2,t.accent)
  parts.caret:show(o.focused==true)
  local value,caret=tostring(o.value or ""),o.caret
  local c=result(n,parts)
  local function place()
    local count=utf8.len(value) or #value
    local index=math.max(0,math.min(count,math.floor(finite(caret,"caret",count))))
    local boundary=utf8.offset(value,index+1) or (#value+1)
    local width=M.text.measure_text(value:sub(1,boundary-1),{width=100000,
      font_size=px,font_family=t.font_family,wrap="none"}).width
    parts.caret:set{x=math.min(w-padding,parts.value.props.x+width)}
  end
  function c:set_state(state)
    state=options(state)
    if state.value~=nil then
      value=tostring(state.value);parts.value:set{text=value,color=t.foreground}
      if state.caret==nil then caret=nil end
    end
    if state.caret~=nil then caret=state.caret end
    if state.focused~=nil then
      parts.caret:show(state.focused)
      parts.surface:set{stroke=state.focused and t.accent or t.border}
    end
    place();return self
  end
  place()
  return c
end)
named("search_field", function(parent,o,t)
  local c=B.text_field(parent,o,t)
  local w,h=size(o,"width",320),size(o,"height",44)
  local px=fieldFontSize(o,h)
  local iconSize=size(o,"icon_size",px+3)
  local padding=size(o,"padding",14)
  local start=padding+iconSize+size(o,"icon_gap",9)
  c.parts.value:set{x=start,y=0,width=math.max(0,w-start-padding),height=h}
  c.parts.icon=B.icon(c.root,{x=padding,y=(h-iconSize)/2,width=iconSize,
    height=iconSize,symbol="search",color=t.muted},t).root
  c:set_state{}
  return c
end)

named("text_area", function(parent,o,t)
  local w=size(o,"width",360)
  local h=size(o,"height",120)
  local n=root(parent,o,w,h)
  local bg=rect(n,0,0,w,h,t.surface_alt,t.radius,{stroke=t.border,stroke_width=1})
  local value=text(n,o.value or o.placeholder or "",14,12,w-28,h-24,t,16,
                   o.value and t.foreground or t.muted,{wrap="word",vertical_align="top"})
  return result(n,{surface=bg,value=value})
end)


named("form_panel", function(parent,o,t)
  local fields=entries(o.fields,"form fields")
  local w=size(o,"width",520)
  local pad=size(o,"padding",28)
  local gap=size(o,"field_gap",12)
  local title=o.title or "Form"
  local description=o.description
  local descriptionH=description and size(o,"description_height",36) or 0
  local cursor=pad+48+descriptionH
  local heights={}
  for i,field in ipairs(fields) do
    assert(type(field)=="table","form field must be a table")
    local kind=field.type or "text"
    assert(kind=="text" or kind=="textarea" or
      kind=="checkbox","unknown form field type")
    heights[i]=size(field,"height",kind=="textarea" and 148 or
      kind=="checkbox" and 52 or 96)
    cursor=cursor+heights[i]+gap
  end
  local minimum=cursor+pad+44
  local h=size(o,"height",minimum)
  assert(h>=minimum,"form panel height is too small for its fields")
  local n=root(parent,o,w,h)
  local parts={fields={}}
  parts.surface=rect(n,0,0,w,h,o.fill or t.surface,o.radius or t.radius,
    {stroke=o.border_color or t.border,stroke_width=1})
  parts.title=text(n,title,pad,pad,w-pad*2,44,t,o.title_size or 25,
    t.foreground,{font_weight=700})
  if description then
    parts.description=text(n,description,pad,pad+43,w-pad*2,descriptionH,t,
      o.description_size or 15,
      t.muted,{wrap="word"})
  end
  local y=pad+48+descriptionH
  for i,field in ipairs(fields) do
    local kind=field.type or "text"
    local width=w-pad*2
    local entry={}
    if kind=="checkbox" then
      entry.control=B.checkbox(n,{x=pad,y=y+4,width=width,
        label=field.label or "Option",checked=field.checked},t)
      entry.helper=text(n,field.helper or "",pad+34,y+30,width-34,18,t,13,
        t.muted)
    else
      local above=field.helper_position=="above"
      entry.label=text(n,field.label or "",pad,y,width,23,t,
        field.label_size or 15,t.foreground,
        {font_weight=650})
      if above and field.helper then
        entry.helper=text(n,field.helper,pad,y+25,width,22,t,
          field.helper_size or 13,t.muted)
      end
      local cy=y+(above and 52 or 27)
      local prefix=field.prefix
      local prefixW=prefix and size(field,"prefix_width",130) or 0
      if prefix then
        entry.prefix_surface=rect(n,pad,cy,prefixW+5,
          kind=="textarea" and 90 or 43,field.prefix_fill or t.surface_alt,7,
          {stroke=t.border,stroke_width=1})
        entry.prefix=text(n,prefix,pad+12,cy,prefixW-16,43,t,
          field.value_size or 15,t.muted)
      end
      local input={x=pad+prefixW,y=cy,width=width-prefixW,
        height=kind=="textarea" and 90 or 43,
        value=field.value,placeholder=field.placeholder,
        focused=field.focused,fill=field.fill}
      entry.control=(kind=="textarea" and B.text_area or B.text_field)(n,input,t)
      if field.fill and entry.control.parts.surface then
        entry.control.parts.surface:set{fill=field.fill}
      end
      local hintY=cy+input.height+3
      if field.error then
        entry.error=text(n,(field.error_icon and "!  " or "")..field.error,
          pad,hintY,width,19,t,field.error_size or 13,t.error)
        if not above then entry.helper=entry.error end
      elseif not above then
        entry.helper=text(n,field.helper or "",pad,hintY,
          width,19,t,field.helper_size or 13,t.muted)
      end
      if field.error and entry.control.parts.surface then
        entry.control.parts.surface:set{stroke=t.error}
      end
    end
    parts.fields[i]=entry
    y=y+heights[i]+gap
  end
  local submitY=h-pad-44
  parts.submit=B.button(n,{x=pad,y=submitY,width=w-pad*2,height=44,
    text=o.submit_text or "Submit",variant="primary"},t)
  if o.submit_icon then
    parts.submit_icon=text(n,o.submit_icon,w-pad-60,submitY,32,44,t,23,
      t.background,{font_weight=700})
  end
  local c=result(n,parts)
  function c:set_state(state)
    state=options(state)
    local status=state.submit_state or o.submit_state or "ready"
    assert(status=="ready" or status=="disabled" or
      status=="loading" or status=="success","unknown submit state")
    parts.submit.root:set{opacity=status=="disabled" and .5 or 1}
    parts.submit.parts.label:set{text=status=="loading" and
      (o.loading_text or "Submitting…") or status=="success" and
      (o.success_text or "Done") or (o.submit_text or "Submit")}
    for i,update in pairs(state.fields or {}) do
      local entry=parts.fields[i]
      assert(entry,"form field index is out of range")
      if update.value~=nil then
        if entry.control.set_state then entry.control:set_state{value=update.value}
        elseif entry.control.parts.value then
          entry.control.parts.value:set{text=tostring(update.value)} end
      end
      if update.checked~=nil and entry.control.set_state then
        entry.control:set_state{checked=update.checked}
      end
      if update.error~=nil then
        local target=entry.error or entry.helper
        if target then target:set{text=tostring(update.error),
          color=update.error~="" and t.error or t.muted} end
        if entry.control.parts.surface then
          entry.control.parts.surface:set{stroke=update.error~="" and
            t.error or t.border}
        end
      end
    end
    return self
  end
  c:set_state{submit_state=o.submit_state}
  return c
end)
named("checkbox", function(parent,o,t)
  local w=size(o,"width",260)
  local h=size(o,"height",30)
  local n=root(parent,o,w,h)
  local center=h/2
  local box=rect(n,0,center-11,22,22,t.surface_alt,5,
    {stroke=t.border,stroke_width=1})
  local active=rect(n,0,center-11,22,22,t.accent,5)
  local mark=n:path{stroke=t.background,stroke_width=2.5,stroke_cap="round"}
  local label=text(n,o.label or "Option",34,0,w-34,h,t,16)
  local c=result(n,{box=box,active=active,mark=mark,label=label})
  local checked=o.checked==true
  local function paint(p)
    active:set{opacity=p}
    if p<=.5 then
      mark:set{data=("M 5 %g L %g %g")
        :format(center,5+10*p,center+10*p)}
    else
      mark:set{data=("M 5 %g L 10 %g L %g %g")
        :format(center,center+5,10+16*(p-.5),center+5-18*(p-.5))}
    end
  end
  function c:set_state(state)
    state=options(state)
    assert(type(state.checked)=="boolean","checkbox checked must be boolean")
    checked=state.checked
    paint(state.progress==nil and (checked and 1 or 0) or
      clamp01(finite(state.progress,"progress")))
    return self
  end
  function c:animate_to(stage,timing)
    timing=options(timing)
    assert(type(timing.checked)=="boolean","checkbox checked must be boolean")
    local from=checked and 1 or 0
    local to=timing.checked and 1 or 0
    local at=finite(timing.at,"animation at",0)
    local duration=size(timing,"duration",.25)
    checked=timing.checked
    parentNode(stage):on_frame(function(ctx)
      paint(from+(to-from)*transition(ctx,at,duration,timing.easing))
    end)
    return self
  end
  paint(checked and 1 or 0)
  return c
end)
named("radio_group", function(parent,o,t)
  local items=entries(o.items,"radio items")
  local w=size(o,"width",280)
  local row=size(o,"row_height",34)
  local gap=size(o,"gap",0)
  local marker=size(o,"marker_size",20)
  local labelGap=size(o,"label_gap",12)
  local stride=row+gap
  local n=root(parent,o,w,#items*row+math.max(0,#items-1)*gap)
  local parts={buttons={},dots={}}
  for i,item in ipairs(items) do
    local y=(i-1)*stride
    n:ellipse{x=0,y=y+(row-marker)/2,width=marker,height=marker,stroke=t.border,stroke_width=2}
    parts.dots[i]=n:ellipse{x=marker/2,y=y+row/2,width=0,height=0,fill=t.accent}
    parts.buttons[i]=text(n,item,marker+labelGap,y-2,w-marker-labelGap,row,t,16)
  end
  local selected=o.selected or 1
  local function paint(from,to,p)
    assert(to>=1 and to<=#items,"radio selected item is out of range")
    for i,dot in ipairs(parts.dots) do
      local extent=i==from and 1-p or i==to and p or 0
      if from==to then extent=i==to and 1 or 0 end
      dot:set{x=marker/2-5*extent,y=(i-1)*stride+row/2-5*extent,
        width=10*extent,height=10*extent}
    end
  end
  local c=result(n,parts)
  function c:set_state(state)
    state=options(state)
    local next=finite(state.selected,"selected",selected)
    paint(finite(state.from,"from",selected),next,
      state.progress==nil and 1 or clamp01(finite(state.progress,"progress")))
    selected=next
    return self
  end
  function c:animate_to(stage,timing)
    timing=options(timing)
    local to=finite(timing.selected,"selected")
    local from=finite(timing.from,"from",selected)
    local at=finite(timing.at,"animation at",0)
    local duration=size(timing,"duration",.25)
    selected=to
    parentNode(stage):on_frame(function(ctx)
      paint(from,to,transition(ctx,at,duration,timing.easing))
    end)
    return self
  end
  if #items>0 then paint(selected,selected,1) end
  return c
end)
named("switch", function(parent,o,t)
  local w=size(o,"width",48)
  local h=size(o,"height",28)
  local n=root(parent,o,w,h)
  local track=rect(n,0,0,w,h,t.surface_alt,h/2)
  local active=rect(n,0,0,w,h,t.accent,h/2)
  local thumb=n:ellipse{x=3,y=3,width=h-6,height=h-6,fill=t.foreground}
  local c=result(n,{track=track,active=active,thumb=thumb})
  local checked=o.checked==true
  local function paint(p)
    active:set{opacity=p};thumb:set{x=3+(w-h)*p}
  end
  function c:set_state(state)
    state=options(state)
    assert(type(state.checked)=="boolean","switch checked must be boolean")
    checked=state.checked
    paint(state.progress==nil and (checked and 1 or 0) or
      clamp01(finite(state.progress,"progress")))
    return self
  end
  local schedule=selectionMotion(function() return checked and 1 or 0 end,paint)
  function c:animate_to(stage,timing)
    timing=options(timing)
    assert(type(timing.checked)=="boolean","switch checked must be boolean")
    schedule(stage,timing,timing.checked and 1 or 0)
    checked=timing.checked
    return self
  end
  paint(checked and 1 or 0)
  return c
end)
named("slider", function(parent,o,t)
  local w,h=size(o,"width",260),size(o,"height",28)
  local d=size(o,"thumb_size",18)
  assert(w>=d and h>=d,"slider dimensions must fit its thumb")
  local n=root(parent,o,w,h)
  local low,high=finite(o.min,"slider min",0),finite(o.max,"slider max",1)
  assert(high>low,"slider max must exceed min")
  local usable=w-d
  local track=rect(n,d/2,h/2-3,usable,6,t.surface_alt,3)
  local fill=rect(n,d/2,h/2-3,0,6,t.accent,3)
  local thumb=n:ellipse{x=0,y=(h-d)/2,width=d,height=d,fill=t.foreground}
  local second=n:ellipse{x=0,y=(h-d)/2,width=d,height=d,fill=t.foreground}
  local c=result(n,{track=track,fill=fill,thumb=thumb,second_thumb=second})
  local range,values,value=o.values~=nil,o.values,o.value or low
  local function normalized(v) return clamp01((finite(v,"slider value")-low)/(high-low)) end
  function c:set_state(state)
    state=options(state)
    assert(state.value==nil or state.values==nil,"specify slider value or values")
    if state.values~=nil then range=true;values=entries(state.values,"slider values")
    elseif state.value~=nil then range=false;value=state.value end
    second:show(range)
    if range then
      assert(#values==2,"range slider requires two values")
      assert(finite(values[1],"range start")<=finite(values[2],"range end"),"range slider values must be ordered")
      local a,b=normalized(values[1]),normalized(values[2])
      fill:set{x=d/2+usable*a,width=usable*(b-a)}
      thumb:set{x=usable*a};second:set{x=usable*b}
    else
      local p=normalized(value)
      fill:set{x=d/2,width=usable*p};thumb:set{x=usable*p}
    end
    return self
  end
  c:set_state{}
  return c
end)

named("result_list", function(parent,o,t)
  local items=entries(o.items,"result items")
  local w=size(o,"width",480)
  local row=size(o,"row_height",52)
  local limit=size(o,"visible_rows",8)
  local count=math.min(#items,limit)
  local h=size(o,"height",count*row+12)
  local n=root(parent,o,w,h)
  local parts={rows={},backgrounds={}}
  parts.surface=rect(n,0,0,w,h,o.fill or t.surface,t.radius)
  local offset=math.max(0,math.floor(finite(o.scroll_offset,"scroll offset",0)))
  for i=1,count do
    local y=6+(i-1)*row
    parts.backgrounds[i]=rect(n,6,y,w-12,row,o.fill or t.surface,7)
  end
  parts.indicator=rect(n,6,6,w-12,row,t.surface_alt,7)
  for i=1,count do
    local item=items[i+offset] or {}
    if type(item)~="table" then item={title=item} end
    local y=6+(i-1)*row
    local hasSubtitle=item.subtitle~=nil and item.subtitle~=""
    local title=text(n,item.title or "",18,y+(hasSubtitle and 2 or 0),
      w-100,hasSubtitle and row*.55 or row,t,16)
    local subtitle=text(n,item.subtitle or "",18,y+row*.5,w-100,row*.4,t,12,t.muted)
    local accessory=text(n,item.accessory or item.shortcut or "",w-91,y,75,row,t,12,t.muted,
      {text_align="right"})
    parts.rows[i]={root=parts.backgrounds[i],title=title,subtitle=subtitle,accessory=accessory}
  end
  local c=result(n,parts)
  local selected=o.selected or 1
  local function move(from,to,p)
    local a,b=from-offset,to-offset
    parts.indicator:show(a>=1 and a<=count or b>=1 and b<=count)
    parts.indicator:set{y=6+((a-1)+(b-a)*p)*row}
  end
  function c:set_state(state)
    state=options(state)
    local next=finite(state.selected,"selected",selected)
    local scroll=math.max(0,math.floor(finite(state.scroll_offset,"scroll offset",offset)))
    offset=scroll
    move(finite(state.from,"from",selected),next,
      state.progress==nil and 1 or clamp01(finite(state.progress,"progress")))
    selected=next
    for i,rowPart in ipairs(parts.rows) do
      local item=items[i+scroll] or {}
      if type(item)~="table" then item={title=item} end
      local hasSubtitle=item.subtitle~=nil and item.subtitle~=""
      rowPart.title:set{text=tostring(item.title or ""),
        y=6+(i-1)*row+(hasSubtitle and 2 or 0),
        height=hasSubtitle and row*.55 or row}
      rowPart.subtitle:set{text=tostring(item.subtitle or "")}
      rowPart.accessory:set{text=tostring(item.accessory or item.shortcut or "")}
    end
    return self
  end
  local schedule=selectionMotion(function() return selected end,function(value) move(value,value,1) end)
  function c:animate_to(stage,timing)
    timing=options(timing)
    local to=finite(timing.selected,"selected")
    assert(to>=1 and to<=#items and to%1==0,"selected item is out of range")
    schedule(stage,timing,to)
    selected=to
    return self
  end
  move(selected,selected,1)
  return c
end)
named("spreadsheet", function(parent,o,t)
  local columns=entries(o.columns,"spreadsheet columns")
  local rows=entries(o.rows,"spreadsheet rows")
  assert(#columns>0,"spreadsheet needs at least one column")
  local w=size(o,"width",960)
  local rowH=size(o,"row_height",42)
  local visible=math.max(1,math.floor(size(o,"visible_rows",math.max(8,#rows+1))))
  local gutter=size(o,"gutter_width",54)
  local barH=size(o,"formula_height",56)
  local lettersH=size(o,"letters_height",38)
  local minimum=barH+lettersH+visible*rowH+3
  local h=size(o,"height",minimum)
  assert(h>=minimum,"spreadsheet height is too small for visible rows")
  local n=root(parent,o,w,h)
  local parts={headers={},header_backgrounds={},rows={},cells={},grid={}}
  parts.surface=rect(n,0,0,w,h,o.fill or t.surface,o.radius or t.radius,
    {stroke=t.border,stroke_width=1,gradient=o.surface_gradient})
  n:path{data=topRoundedPath(w,barH,o.radius or t.radius),
    fill=o.formula_fill or t.surface_alt,gradient=o.formula_gradient}
  parts.reference_background=rect(n,12,9,gutter+57,barH-18,
    o.input_fill or t.surface,8,{stroke=t.border,stroke_width=1})
  parts.reference=text(n,"A1",25,9,gutter+31,barH-18,t,18,t.foreground,
    {font_family=t.mono_family})
  text(n,"⌄",gutter+28,9,27,barH-18,t,24,t.muted,
    {text_align="center"})
  line(n,gutter+82,9,gutter+82,barH-9,t.border,1)
  text(n,"ƒx",gutter+95,8,42,barH-16,t,22,t.muted,
    {font_weight=700})
  parts.formula_background=rect(n,gutter+146,9,w-gutter-158,barH-18,
    o.input_fill or t.surface,8,{stroke=t.border,stroke_width=1})
  parts.formula=text(n,o.formula or "",gutter+162,9,
    w-gutter-190,barH-18,t,18,
    t.foreground,{font_family=t.mono_family})
  rect(n,0,barH,w,lettersH,o.letters_fill or t.background)
  rect(n,0,barH+lettersH,gutter,visible*rowH,
    o.gutter_fill or t.background)
  rect(n,gutter,barH+lettersH,w-gutter,rowH,
    o.heading_fill or t.surface_alt)
  local gridColor=o.grid_color or t.border
  local widths={}
  local supplied=o.column_widths
  local used=0
  for j=1,#columns do
    widths[j]=supplied and size(supplied,j,(w-gutter)/#columns) or
      (w-gutter)/#columns
    assert(widths[j]>0,"spreadsheet column width must be positive")
    used=used+widths[j]
  end
  assert(used<=w-gutter+.01,"spreadsheet columns exceed width")
  local xPositions={}
  local x=gutter
  local function letter(j)
    local result=""
    while j>0 do
      j=j-1
      result=string.char(65+j%26)..result
      j=math.floor(j/26)
    end
    return result
  end
  for j=1,#columns do
    xPositions[j]=x
    parts.header_backgrounds[j]=rect(n,x,barH,widths[j],lettersH,
      o.active_header_fill or t.surface_alt)
    parts.header_backgrounds[j]:show(false)
    parts.headers[j]=text(n,letter(j),x,barH,widths[j],lettersH,t,15,
      t.muted,{text_align="center",font_weight=700})
    parts.grid[#parts.grid+1]=line(n,x,barH,x,barH+lettersH+visible*rowH,
      gridColor,1)
    x=x+widths[j]
  end
  parts.grid[#parts.grid+1]=line(n,x,barH,x,barH+lettersH+visible*rowH,gridColor,1)
  parts.grid[#parts.grid+1]=line(n,0,barH,w,barH,gridColor,1)
  parts.grid[#parts.grid+1]=line(n,0,barH+lettersH,w,barH+lettersH,gridColor,1)
  for i=1,visible do
    local y=barH+lettersH+(i-1)*rowH
    if i<visible then
      parts.grid[#parts.grid+1]=line(n,0,y+rowH,w,y+rowH,gridColor,1)
    end
    parts.rows[i]=text(n,tostring(i),0,y,gutter,rowH,t,14,t.muted,
      {text_align="center",font_family=t.mono_family})
  end
  parts.range=rect(n,0,0,1,1,o.range_fill or "#3382e1c3")
  parts.range:show(false)
  for i=1,visible do
    local values=i==1 and columns or rows[i-1] or {}
    parts.cells[i]={}
    for j=1,#columns do
      local spec=type(values[j])=="table" and values[j] or {text=values[j]}
      local value=tostring(spec.text or spec.value or "")
      local cx=xPositions[j]
      local cy=barH+lettersH+(i-1)*rowH
      if spec.fill and not spec.badge then
        rect(n,cx+1,cy+1,widths[j]-2,rowH-2,spec.fill)
      end
      if spec.badge then
        local badgeW=math.min(widths[j]-20,math.max(52,#value*8+23))
        local badgeH=math.min(28,rowH-8)
        rect(n,cx+12,cy+(rowH-badgeH)/2,badgeW,badgeH,
          spec.fill or t.surface_alt,badgeH/2,
          {stroke=spec.border_color or "#00000000",stroke_width=1})
        parts.cells[i][j]=text(n,value,cx+12,cy+(rowH-badgeH)/2,
          badgeW,badgeH,t,spec.font_size or o.badge_font_size or 15,
          spec.color or t.foreground,{text_align="center",
            font_weight=spec.bold and 700 or 600})
      else
        parts.cells[i][j]=text(n,value,cx+11,cy,widths[j]-22,rowH,t,
          spec.font_size or (i==1 and (o.header_font_size or 16) or
            (o.font_size or 15)),
          spec.color or (i==1 and t.foreground or t.muted),
          {text_align=spec.align or "left",
            font_family=spec.mono and t.mono_family or t.font_family,
            font_weight=(i==1 or spec.bold) and 700 or 400})
      end
    end
  end
  parts.selected=rect(n,0,0,1,1,"#00000000",0,
    {stroke=o.selection_color or t.accent,stroke_width=2})
  parts.selected:show(false)
  parts.selection_handle=rect(n,0,0,7,7,o.selection_color or t.accent)
  parts.selection_handle:show(false)
  local c=result(n,parts)
  local function cell(row,col)
    assert(type(row)=="number" and row%1==0 and row>=1 and row<=visible,
      "spreadsheet row is out of range")
    assert(type(col)=="number" and col%1==0 and col>=1 and col<=#columns,
      "spreadsheet column is out of range")
    return xPositions[col],barH+lettersH+(row-1)*rowH,widths[col],rowH
  end
  function c:set_state(state)
    state=options(state)
    if state.formula~=nil then parts.formula:set{text=tostring(state.formula)} end
    local selected=state.selected or o.selected
    for j,background in ipairs(parts.header_backgrounds) do
      background:show(selected~=nil and
        (selected.col or selected.column)==j)
      parts.headers[j]:set{color=selected~=nil and
        (selected.col or selected.column)==j and t.accent or t.muted}
    end
    if selected then
      local col=selected.col or selected.column
      local sx,sy,sw,sh=cell(selected.row,col)
      parts.selected:set{x=sx,y=sy,width=sw,height=sh}
      parts.selected:show(true)
      parts.selection_handle:set{x=sx+sw-3.5,y=sy+sh-3.5}
      parts.selection_handle:show(true)
      parts.reference:set{text=letter(col)..selected.row}
    else
      parts.selected:show(false)
      parts.selection_handle:show(false)
    end
    local range=state.range or o.range
    if range then
      local colStart=range.col_start or range.column_start
      local colEnd=range.col_end or range.column_end
      local x1,y1=cell(range.row_start,colStart)
      local x2,y2,w2,h2=cell(range.row_end,colEnd)
      assert(x2>=x1 and y2>=y1,"spreadsheet range must be ordered")
      parts.range:set{x=x1,y=y1,width=x2+w2-x1,height=y2+h2-y1}
      parts.range:show(true)
    else parts.range:show(false) end
    return self
  end
  c:set_state{}
  return c
end)
named("file_tree", function(parent,o,t)
  local items=entries(o.items,"file tree items")
  local w=size(o,"width",320)
  local row=size(o,"row_height",28)
  local indent=size(o,"indent",18)
  local iconSize=size(o,"icon_size",16)
  local iconGap=size(o,"icon_gap",7)
  local disclosureGap=size(o,"disclosure_gap",8)
  local n=root(parent,o,w,#items*row+8)
  local parts={items={},rows={},guides={}}
  parts.surface=rect(n,0,0,w,#items*row+8,o.fill or t.surface,t.radius)
  if o.selected then
    parts.indicator=rect(n,4,4+(o.selected-1)*row,w-8,row,
      o.selected_fill or t.surface_alt,6)
  end
  for i,item in ipairs(items) do
    if type(item)~="table" then item={name=item} end
    local depth=math.max(0,math.floor(finite(item.depth,"file depth",0)))
    local x=12+depth*indent
    local y=4+(i-1)*row
    for level=1,depth do
      parts.guides[#parts.guides+1]=line(n,21+(level-1)*indent,y,21+(level-1)*indent,y+row,
        o.guide_color or t.border,1)
    end
    local disclosure
    if item.folder then
      disclosure=n:path{data=item.expanded==false and "M 2 1 L 7 6 L 2 11" or
        "M 1 3 L 6 8 L 11 3",x=x,y=y+(row-12)/2,stroke=t.muted,stroke_width=1.7,
        stroke_cap="round"}
    end
    local iconX=x+12+disclosureGap
    local icon=B.icon(n,{x=iconX,y=y+(row-iconSize)/2,width=iconSize,height=iconSize,
      symbol=item.folder and "folder" or "file-text",
      color=item.color or (item.folder and t.accent or t.muted)},t).root
    local label=text(n,item.name or "",iconX+iconSize+iconGap,y-2,w-iconX-iconSize-iconGap-8,row,t,15,
      i==o.selected and t.foreground or t.muted)
    local shape=M.text.shapes(tostring(item.name or ""),{font_family=t.font_family,font_size=15,font_weight=400})
    local ink=shape.ink_bounds
    local optical=shape.height/2-ink.y-ink.height/2
    label:set{y=y+optical,line_height=shape.height}
    parts.items[i]=label
    parts.rows[i]={icon=icon,label=label,disclosure=disclosure,ink_bounds=ink,
      line_height=shape.height}
  end
  return result(n,parts)
end)
named("settings_list", function(parent,o,t)
  local items=entries(o.items,"settings items")
  local w=size(o,"width",500)
  local row=size(o,"row_height",58)
  local n=root(parent,o,w,#items*row)
  local parts={rows={}}
  rect(n,0,0,w,#items*row,t.surface,t.radius)
  for i,item in ipairs(items) do
    local y=(i-1)*row
    if i>1 then line(n,12,y,w-12,y,t.border,1) end
    local hasSubtitle=item.subtitle~=nil and item.subtitle~=""
    local top=hasSubtitle and (row-46)/2 or 0
    local title=text(n,item.title or "",16,y+top-2,w*.65,
      hasSubtitle and 26 or row,t,16)
    local subtitle=hasSubtitle and text(n,item.subtitle,16,y+top+26-2,w*.65,20,t,12,t.muted)
    local accessory
    if item.kind=="switch" then accessory=B.switch(n,{x=w-64,y=y+(row-28)/2,checked=item.value},t)
    else accessory=text(n,item.value or "",w*.7,y-2,w*.27,row,t,14,t.muted,{text_align="right"}) end
    parts.rows[i]={title=title,subtitle=subtitle,accessory=accessory}
  end
  return result(n,parts)
end)
named("activity_feed", function(parent,o,t)
  local items=entries(o.items,"activity items")
  local w=size(o,"width",480)
  local row=size(o,"row_height",64)
  local capacity=size(o,"max_items",#items)
  assert(capacity>=#items and capacity%1==0,"max_items must fit activity items")
  local n=root(parent,o,w,capacity*row)
  local parts={items={},entries={}}
  local current={}
  local function appearance(item)
    item=item or {}
    local state=item.state or "default"
    local color=item.color or semanticColor(state,t)
    return color,size(item,"circle_size",size(o,"circle_size",24)),
      item.icon or (state=="success" and "check" or state=="error" and "close" or
        state=="warning" and "!" or state=="info" and "i"),
      item.dashed==true or (item.dashed==nil and o.dashed==true)
  end
  for i=1,capacity do
    local group=n:group{x=0,y=(i-1)*row,width=w,height=row}
    local connector=i<capacity and line(group,24,row/2+16,24,row+row/2-16,
      t.border,2) or nil
    local fill=group:ellipse{x=12,y=14,width=24,height=24}
    local circle=group:ellipse{x=12,y=14,width=24,height=24}
    local mark=group:path{stroke=t.background,stroke_width=2.5,stroke_cap="round"}
    local symbol=text(group,"",12,14,24,24,t,14,t.background,
      {text_align="center",font_weight=700})
    local symbolPath=group:path{fill=t.background}
    local content=text(group,"",48,0,w-145,row,t,15)
    local time=text(group,"",w-90,0,78,row,t,12,t.muted,{text_align="right"})
    parts.items[i]=content
    parts.entries[i]={root=group,circle=circle,fill=fill,mark=mark,title=content,
      time=time,symbol=symbol,symbol_path=symbolPath,connector=connector}
  end
  local function paint(i,item,progress)
    local part=parts.entries[i]
    if not part then return end
    part.root:show(item~=nil)
    if not item then return end
    local color,d,icon,dashed=appearance(item)
    local y=(row-d)/2
    part.circle:set{x=24-d/2,y=y,width=d,height=d,
      fill="#00000000",
      stroke=item.border_color or color,
      stroke_width=item.outlined and size(item,"border_width",
        size(o,"border_width",1.5)) or 0,
      stroke_dash_array=dashed and (item.dash_pattern or o.dash_pattern or "4 3") or ""}
    part.fill:set{x=24-d/2,y=y,width=d,height=d,
      fill=item.circle_fill or color,opacity=item.outlined and 0 or 1}
    part.title:set{text=tostring(item.text or item.title or "")}
    part.time:set{text=tostring(item.time or "")}
    part.symbol:set{x=24-d/2,y=y,width=d,height=d,font_size=d*.6,
      text=icon~="check" and icon~="close" and tostring(icon or "") or "",
      color=item.icon_color or t.background}
    part.symbol:show(false)
    if icon~="check" and icon~="close" and icon then
      local shape=M.text.shapes(tostring(icon),{font_family=t.font_family,
        font_size=math.floor(d*.6+.5),font_weight=700})
      local ink=shape.ink_bounds
      part.symbol_path:set{data=shape.path,x=24-ink.x-ink.width/2,
        y=row/2-ink.y-ink.height/2,fill=item.icon_color or t.background}
      part.symbol_path:show(true);part.symbol_ink_bounds=ink
    else part.symbol_path:show(false) end
    if icon=="check" then
      local p=clamp01(progress or 1)
      part.mark:set{data=("M %g %g L %g %g L %g %g")
        :format(24-d*.2,row/2+d*.03,24-d*.2+d*.17*p,row/2+d*.03+d*.16*p,
          24-d*.2+d*.4*p,row/2+d*.03-d*.22*p),opacity=p}
    elseif icon=="close" then
      part.mark:set{data=("M %g %g L %g %g M %g %g L %g %g")
        :format(24-d*.16,row/2-d*.16,24+d*.16,row/2+d*.16,
          24+d*.16,row/2-d*.16,24-d*.16,row/2+d*.16),opacity=progress or 1}
    else
      part.mark:set{data="",opacity=0}
    end
    if part.connector then
      part.connector:set{data=("M 24 %g L 24 %g"):format(row/2+d/2+4,
        row+row/2-16),opacity=item.connector==false and 0 or 1}
    end
  end
  local c=result(n,parts)
  local baseline,tracks,owner={},{},nil
  local function copy(values) local out={};for i,v in pairs(values) do out[i]=v end;return out end
  local function connections(alpha,draw)
    for i,part in ipairs(parts.entries) do if part.connector then
      local nextItem=current[i+1]
      local visible=current[i] and nextItem and current[i].connector~=false
      local p=draw and draw[i+1] or (visible and 1 or 0)
      part.connector:show(visible and p>0)
      part.connector:set{opacity=visible and 1 or 0,trim_end=visible and p or 0}
    end end
  end
  function c:set_state(state)
    state=options(state)
    if state.dash_offset~=nil and not state.items and not state.index then
      local offset=finite(state.dash_offset,"dash offset")
      for _,part in ipairs(parts.entries) do part.circle:set{stroke_dash_offset=offset} end
      return self
    end
    if state.items then
      assert(#state.items<=capacity,"activity items exceed max_items")
      current=copy(state.items)
    elseif state.index then
      local i=finite(state.index,"activity index")
      assert(i>=1 and i<=capacity and i%1==0,"activity index is out of range")
      if state.remove then current[i]=nil else current[i]=options(state.item) end
    end
    for i=1,capacity do
      paint(i,current[i]);parts.entries[i].root:set{opacity=current[i] and 1 or 0}
    end
    connections()
    baseline=copy(current)
    if state.dash_offset~=nil then
      local offset=finite(state.dash_offset,"dash offset")
      for _,part in ipairs(parts.entries) do part.circle:set{stroke_dash_offset=offset} end
    end
    return self
  end
  function c:animate_to(stage,timing)
    timing=options(timing)
    local i=finite(timing.index,"activity index")
    assert(i>=1 and i<=capacity and i%1==0,"activity index is out of range")
    local at=finite(timing.at,"animation at",0)
    assert(at>=0 and (#tracks==0 or at>=tracks[#tracks].at),"activity animations must be scheduled in time order")
    local duration=size(timing,"duration",.25)
    local connectorDuration=size(timing,"connector_duration",math.min(.18,duration*.4))
    assert(connectorDuration<=duration,"connector_duration must fit animation duration")
    local from=copy(current);local target=copy(current)
    if timing.remove then target[i]=nil else target[i]=options(timing.item) end
    tracks[#tracks+1]={index=i,from=from,to=target,at=at,duration=duration,
      connector_duration=connectorDuration,easing=timing.easing}
    current=target
    local stageNode=parentNode(stage)
    assert(owner==nil or owner==stageNode,"activity animations must share a stage")
    if not owner then owner=stageNode;owner:on_frame(function(ctx)
      local track
      for _,a in ipairs(tracks) do if ctx.time>=a.at then track=a else break end end
      local values=track and copy(track.from) or copy(baseline)
      local alpha,draw={},{}
      if track then
        local i=track.index;local old,new=track.from[i],track.to[i]
        local p=transition(ctx,track.at,track.duration,track.easing)
        values[i]=old and new and (p<.5 and old or new) or (old or new)
        if not old and new then
          local cd=i>1 and track.connector_duration or 0
          draw[i]=transition(ctx,track.at,cd,track.easing)
          alpha[i]=transition(ctx,track.at+cd,track.duration-cd,track.easing)
        else alpha[i]=old and new and 1 or 1-p end
        if not new and p>=1 then values[i]=nil end
      end
      current=values
      for i,part in ipairs(parts.entries) do
        local a=alpha[i] or (values[i] and 1 or 0)
        paint(i,values[i],a);part.root:set{opacity=a}
        -- The preceding row owns the incoming connector, so the target circle can stay hidden.
        part.root:show(values[i]~=nil)
      end
      if track then
        local i=track.index;local from,to=track.from[i],track.to[i]
        if from and to then
          local p=transition(ctx,track.at,track.duration,track.easing)
          local firstColor,firstSize=appearance(from);local lastColor,lastSize=appearance(to)
          local d=firstSize+(lastSize-firstSize)*p
          local part=parts.entries[i]
          part.circle:set{x=24-d/2,y=(row-d)/2,width=d,height=d,stroke=mixColor(firstColor,lastColor,p),
            stroke_width=(from.outlined and size(from,"border_width",1.5) or 0)*(1-p)+(to.outlined and size(to,"border_width",1.5) or 0)*p}
          part.fill:set{x=24-d/2,y=(row-d)/2,width=d,height=d,fill=mixColor(firstColor,lastColor,p),
            opacity=(from.outlined and 0 or 1)*(1-p)+(to.outlined and 0 or 1)*p}
        end
      end
      connections(alpha,draw)
    end) end
    return self
  end
  function c:animate_dashes(stage,settings)
    settings=options(settings)
    local speed=finite(settings.speed,"dash speed",24)
    parentNode(stage):on_frame(function(ctx)
      self:set_state{dash_offset=-ctx.time*speed}
    end)
    return self
  end
  c:set_state{items=items}
  if o.dash_animated and o.stage then c:animate_dashes(o.stage,{speed=o.dash_speed}) end
  return c
end)
named("kanban_board", function(parent,o,t)
  local columns=entries(o.columns,"kanban columns")
  local w=size(o,"width",760)
  local h=size(o,"height",400)
  local n=root(parent,o,w,h)
  local parts={columns={},column_parts={},cards={}}
  local gap=size(o,"column_gap",12)
  local cardGap=size(o,"card_gap",10)
  local cardHeight=size(o,"card_height",92)
  local colW=(w-math.max(0,#columns-1)*gap)/math.max(1,#columns)
  for i,col in ipairs(columns) do
    local x=(i-1)*(colW+gap)
    local section=n:group{x=x,width=colW,height=h}
    local surface=col.background==false and nil or rect(section,0,0,colW,h,
      col.fill or o.column_fill or t.surface,col.radius or t.radius,
      {stroke=col.border_color or o.column_border or t.border,
        stroke_width=col.border_width or o.column_border_width or 0})
    local heading=text(section,col.title or "Column",12,8,colW-50,32,t,17,
      col.title_color or t.foreground,{font_weight=650})
    local count=text(section,tostring(#(col.cards or col.items or {})),colW-36,8,24,32,t,13,t.muted,
      {text_align="right"})
    parts.columns[i]=section
    parts.column_parts[i]={root=section,surface=surface,title=heading,count=count}
  end
  local positions={}
  local function layout(spec)
    local result={}
    for i,col in ipairs(spec) do
      for j,entry in ipairs(col.cards or col.items or {}) do
        local card=type(entry)=="table" and entry or {title=entry}
        local id=tostring(card.id or (i..":"..j))
        assert(result[id]==nil,"kanban card IDs must be unique")
        result[id]={x=(i-1)*(colW+gap)+8,y=48+(j-1)*(cardHeight+cardGap),
          spec=card,column=col}
      end
    end
    return result
  end
  local function configure(handle,record)
    local card,col=record.spec,record.column
    handle.surface:set{fill=card.fill or col.card_fill or o.card_fill or t.surface_alt,
      stroke=card.border_color or col.card_border or o.card_border or t.border,
      stroke_width=card.border_width or o.card_border_width or 0}
    handle.title:set{text=tostring(card.title or ""),
      color=card.color or col.card_color or t.foreground}
    handle.description:set{text=tostring(card.description or "")}
    for _,tag in ipairs(handle.tags) do tag.root:show(false) end
    local tagX=12
    for i,entry in ipairs(card.tags or {}) do
      local tag=type(entry)=="table" and entry or {text=entry}
      local width=math.max(34,#tostring(tag.text or "")*7+18)
      if not handle.tags[i] then
        handle.tags[i]=B.badge(handle.root,{x=tagX,y=cardHeight-29,
          width=width,height=21,text=tag.text,fill=tag.fill or t.border,
          color=tag.color or t.foreground},t)
      end
      handle.tags[i].root:set{x=tagX,width=width}
      handle.tags[i].parts.surface:set{width=width,fill=tag.fill or t.border}
      handle.tags[i].parts.value:set{width=width-16,text=tostring(tag.text or ""),
        color=tag.color or t.foreground}
      handle.tags[i].root:show(true)
      tagX=tagX+width+6
    end
  end
  local function ensure(id,record)
    local handle=parts.cards[id]
    if not handle then
      local group=n:group{x=record.x,y=record.y,width=colW-16,height=cardHeight}
      handle={root=group,tags={}}
      handle.surface=rect(group,0,0,colW-16,cardHeight,t.surface_alt,
        size(o,"card_radius",8))
      handle.title=text(group,"",12,8,colW-40,28,t,15,t.foreground,
        {font_weight=650})
      handle.description=text(group,"",12,38,colW-40,
        math.max(0,cardHeight-72),t,12,t.muted,
        {wrap="word",vertical_align="top"})
      parts.cards[id]=handle
    end
    configure(handle,record)
    return handle
  end
  local c=result(n,parts)
  local function updateCounts(spec)
    for i,part in ipairs(parts.column_parts) do
      local col=spec[i]
      part.count:set{text=tostring(col and #(col.cards or col.items or {}) or 0)}
    end
  end
  function c:set_state(state)
    state=options(state)
    local spec=entries(state.columns or columns,"kanban columns")
    local next=layout(spec)
    for id,record in pairs(next) do
      local handle=ensure(id,record)
      handle.root:set{x=record.x,y=record.y,opacity=1}
      handle.root:show(true)
    end
    for id,handle in pairs(parts.cards) do if not next[id] then handle.root:show(false) end end
    positions=next
    updateCounts(spec)
    return self
  end
  function c:animate_to(stage,timing)
    timing=options(timing)
    local spec=entries(timing.columns,"kanban columns")
    local target=layout(spec)
    local from=positions
    local oldCounts={}
    for i,part in ipairs(parts.column_parts) do oldCounts[i]=part.count.props.text end
    for id,record in pairs(target) do ensure(id,record) end
    local at=finite(timing.at,"animation at",0)
    local duration=size(timing,"duration",.25)
    positions=target
    parentNode(stage):on_frame(function(ctx)
      local p=transition(ctx,at,duration,timing.easing)
      for i,part in ipairs(parts.column_parts) do
        local col=spec[i]
        part.count:set{text=p<.5 and oldCounts[i] or
          tostring(col and #(col.cards or col.items or {}) or 0)}
      end
      for id,handle in pairs(parts.cards) do
        local a,b=from[id],target[id]
        if a or b then
          local first=a or b
          local last=b or a
          handle.root:show(true)
          handle.root:set{x=first.x+(last.x-first.x)*p,
            y=first.y+(last.y-first.y)*p,
            opacity=a and b and 1 or (b and p or 1-p)}
          if p>=1 and not b then handle.root:show(false) end
        end
      end
    end)
    return self
  end
  c:set_state{columns=columns}
  return c
end)
named("chat_thread", function(parent,o,t)
  local function clamp(value,low,high)
    return math.max(low,math.min(high,value))
  end
  local items=entries(o.messages,"chat messages")
  local w=size(o,"width",460)
  local initialHeaders=false
  local initialOutside=o.metadata_outside==true
  for _,item in ipairs(items) do
    if type(item)=="table" then
      if item.user_name~=nil or item.timestamp~=nil then
        initialHeaders=true
      end
      if item.metadata_outside==true then initialOutside=true end
    end
  end
  local row=size(o,"row_height",initialOutside and 160 or
    (initialHeaders and 100 or 68))
  local capacity=size(o,"max_messages",#items)
  assert(capacity>=#items and capacity%1==0,"max_messages must fit chat messages")
  local n=root(parent,o,w,capacity*row+12)
  local parts={messages={}}
  local widthFraction=finite(o.bubble_width,"bubble_width",.76)
  assert(widthFraction>0 and widthFraction<=1,"bubble_width must be between 0 and 1")
  local bw=w*widthFraction
  local padding=size(o,"padding",12)
  local maxBubbleWidth=size(o,"max_bubble_width",bw)
  assert(maxBubbleWidth>2*padding,
    "max_bubble_width must leave room for message padding")
  local avatarSize=size(o,"avatar_size",34)
  local avatarGap=size(o,"avatar_gap",9)
  local tailGap=2
  assert(avatarSize>0,"avatar_size must be positive")
  local reactionCapacity=size(o,"max_reactions",3)
  local reactionPadding=size(o,"reaction_padding",7)
  local reactionGap=size(o,"reaction_gap",5)
  assert(reactionCapacity%1==0,"max_reactions must be an integer")
  for i=1,capacity do
    local group=n:group{x=8,y=6+(i-1)*row,width=bw,height=row-8}
    local bubble=rect(group,0,0,bw,row-8,t.surface_alt,
      size(o,"bubble_radius",12))
    local bubbleTail=group:path{data="M 0 0",fill=t.surface_alt,
      stroke="#00000000"}
    local message=text(group,"",padding,4,bw-2*padding,row-16,t,
      size(o,"font_size",15),t.foreground,{wrap="word"})
    local userName=text(group,"",padding,5,bw-2*padding,19,t,
      size(o,"name_font_size",12),t.foreground,{font_weight=700})
    local timestamp=text(group,"",bw-100,5,88,19,t,11,t.muted,
      {text_align="right"})
    local avatar=group:group{x=-avatarSize-avatarGap,y=4,
      width=avatarSize,height=avatarSize}
    local avatarSurface=avatar:ellipse{x=0,y=0,width=avatarSize,
      height=avatarSize,fill=t.surface_alt}
    local avatarMask=avatar:mask{x=0,y=0,width=avatarSize,
      height=avatarSize,shape="Ellipse"}
    local avatarPhoto=avatarMask:image{x=0,y=0,width=avatarSize,
      height=avatarSize,src=""}
    local avatarInitials=text(avatar,"",0,0,avatarSize,avatarSize,t,
      avatarSize*.36,t.foreground,{text_align="center",font_weight=700})
    local highlightBox=rect(group,0,0,1,1,t.accent,5)
    local highlightLine=rect(group,0,0,1,3,t.accent,1)
    local highlightGlow=rect(group,0,0,1,1,"#82e1c344",8,
      {stroke=t.accent,stroke_width=2})
    local delivery=text(group,"",bw-110,row-32,98,22,t,11,t.muted,
      {text_align="right"})
    local function check()
      return group:path{data="M 0 0",stroke=t.muted,stroke_width=2,
        stroke_cap="round",stroke_join="round",fill="#00000000"}
    end
    local deliveryCheck1,deliveryCheck2=check(),check()
    local reactions={}
    for j=1,reactionCapacity do
      local rx=padding+(j-1)*66
      local bg=rect(group,rx,row-32,40,22,t.surface,11,
        {stroke=t.border,stroke_width=1})
      local value=text(group,"",rx,row-32,40,22,t,12,t.foreground,
        {text_align="center"})
      reactions[j]={surface=bg,text=value}
    end
    parts.messages[i]={root=group,bubble=bubble,bubble_tail=bubbleTail,
      text=message,user_name=userName,timestamp=timestamp,
      avatar=avatar,avatar_surface=avatarSurface,
      avatar_photo=avatarPhoto,avatar_initials=avatarInitials,
      highlight_box=highlightBox,highlight_line=highlightLine,
      highlight_glow=highlightGlow,delivery=delivery,
      delivery_check_1=deliveryCheck1,delivery_check_2=deliveryCheck2,
      reactions=reactions}
    for _,node in ipairs{bubbleTail,userName,timestamp,avatar,avatarPhoto,highlightBox,
                        highlightLine,highlightGlow,
                        delivery,deliveryCheck1,
                        deliveryCheck2} do node:show(false) end
    for _,reaction in ipairs(reactions) do
      reaction.surface:show(false);reaction.text:show(false)
    end
  end
  local function bubbleOutline(w,y,h,r,side,edge,rise)
    local bottom=y+h
    r=math.max(0,math.min(r,w/2,h/2))
    local run=math.min(w-r,math.max(r+8,math.min(40,w*.12)))
    local path={}
    local function add(command,...)
      path[#path+1]=command:format(...)
    end
    if edge=="top" and side=="right" then
      add("M %g %g L %g %g",r,y,w-run,y)
      add("C %g %g %g %g %g %g",w-run*.35,y,w,y-rise*.55,w,y-rise)
      add("L %g %g Q %g %g %g %g",w,bottom-r,w,bottom,w-r,bottom)
      add("L %g %g Q %g %g %g %g",r,bottom,0,bottom,0,bottom-r)
      add("L %g %g Q %g %g %g %g",0,y+r,0,y,r,y)
    elseif edge=="top" then
      add("M %g %g L %g %g",run,y,w-r,y)
      add("Q %g %g %g %g L %g %g",w,y,w,y+r,w,bottom-r)
      add("Q %g %g %g %g L %g %g",w,bottom,w-r,bottom,r,bottom)
      add("Q %g %g %g %g L %g %g",0,bottom,0,bottom-r,0,y-rise)
      add("C %g %g %g %g %g %g",0,y-rise*.55,run*.35,y,run,y)
    elseif side=="right" then
      add("M %g %g L %g %g",r,y,w-r,y)
      add("Q %g %g %g %g L %g %g",w,y,w,y+r,w,bottom+rise)
      add("C %g %g %g %g %g %g",w,bottom+rise*.55,w-run*.35,bottom,w-run,bottom)
      add("L %g %g Q %g %g %g %g",r,bottom,0,bottom,0,bottom-r)
      add("L %g %g Q %g %g %g %g",0,y+r,0,y,r,y)
    else
      add("M %g %g L %g %g",r,y,w-r,y)
      add("Q %g %g %g %g L %g %g",w,y,w,y+r,w,bottom-r)
      add("Q %g %g %g %g L %g %g",w,bottom,w-r,bottom,run,bottom)
      add("C %g %g %g %g %g %g",run*.35,bottom,0,bottom+rise*.55,0,bottom+rise)
      add("L %g %g Q %g %g %g %g",0,y+r,0,y,r,y)
    end
    path[#path+1]="Z"
    return table.concat(path," ")
  end
  local function horizontalBubbleOutline(w,y,h,r,side,edge,rise)
    local bottom=y+h
    r=math.max(0,math.min(r,w/2,h/2))
    local run=math.min(h-r,math.max(r+8,math.min(40,h*.25)))
    local path={}
    local function add(command,...)
      path[#path+1]=command:format(...)
    end
    if edge=="top" and side=="right" then
      add("M %g %g L %g %g",r,y,w+rise,y)
      add("C %g %g %g %g %g %g",w+rise*.55,y,w,y+run*.35,w,y+run)
      add("L %g %g Q %g %g %g %g",w,bottom-r,w,bottom,w-r,bottom)
      add("L %g %g Q %g %g %g %g",r,bottom,0,bottom,0,bottom-r)
      add("L %g %g Q %g %g %g %g",0,y+r,0,y,r,y)
    elseif edge=="top" then
      add("M %g %g L %g %g",-rise,y,w-r,y)
      add("Q %g %g %g %g L %g %g",w,y,w,y+r,w,bottom-r)
      add("Q %g %g %g %g L %g %g",w,bottom,w-r,bottom,r,bottom)
      add("Q %g %g %g %g L %g %g",0,bottom,0,bottom-r,0,y+run)
      add("C %g %g %g %g %g %g",0,y+run*.35,-rise*.55,y,-rise,y)
    elseif side=="right" then
      add("M %g %g L %g %g",r,y,w-r,y)
      add("Q %g %g %g %g L %g %g",w,y,w,y+r,w,bottom-run)
      add("C %g %g %g %g %g %g",w,bottom-run*.35,w+rise*.55,bottom,w+rise,bottom)
      add("L %g %g Q %g %g %g %g",r,bottom,0,bottom,0,bottom-r)
      add("L %g %g Q %g %g %g %g",0,y+r,0,y,r,y)
    else
      add("M %g %g L %g %g",r,y,w-r,y)
      add("Q %g %g %g %g L %g %g",w,y,w,y+r,w,bottom-r)
      add("Q %g %g %g %g L %g %g",w,bottom,w-r,bottom,-rise,bottom)
      add("C %g %g %g %g %g %g",-rise*.55,bottom,0,bottom-run*.35,0,bottom-run)
      add("L %g %g Q %g %g %g %g",0,y+r,0,y,r,y)
    end
    path[#path+1]="Z"
    return table.concat(path," ")
  end
  local current={}
  local function paint(i,item)
    local part=parts.messages[i]
    part.root:show(item~=nil)
    if not item then return end
    if type(item)~="table" then item={text=item} end
    local mine=item.mine==true
    local bubbles=item.bubble
    if bubbles==nil then bubbles=o.bubbles~=false end
    local avatar=item.avatar
    if avatar==true then avatar={} end
    if type(avatar)=="string" then avatar={src=avatar} end
    assert(avatar==nil or type(avatar)=="table",
      "message avatar must be a source, true, or a table")
    local outside=item.metadata_outside
    if outside==nil then outside=o.metadata_outside or false end
    assert(type(outside)=="boolean","metadata_outside must be a boolean")
    local avatarPosition=item.avatar_position or o.avatar_position or "top"
    assert(avatarPosition=="top" or avatarPosition=="bottom",
      "avatar_position must be top or bottom")
    local tail=item.bubble_tail
    if tail==nil then tail=o.bubble_tail or false end
    assert(type(tail)=="boolean","bubble_tail must be a boolean")
    local sideTailRise=size(item,"bubble_tail_rise",
      size(o,"bubble_tail_rise",math.max(8,math.min(22,avatarSize*.55))))
    local avatarSpace=avatar and not outside and
      (tail and bubbles and avatarSize+sideTailRise+tailGap or
        avatarSize+avatarGap) or 0
    local fit=item.fit_bubble_width
    if fit==nil then fit=o.fit_bubble_width or false end
    assert(type(fit)=="boolean","fit_bubble_width must be a boolean")
    local textValue=tostring(item.text or "")
    local name=item.user_name
    assert(name==nil or type(name)=="string",
      "message user_name must be a string")
    local timestamp=item.timestamp
    assert(timestamp==nil or type(timestamp)=="string",
      "message timestamp must be a string")
    if timestamp=="" then timestamp=nil end
    local delivery=item.delivery or item.receipt
    if delivery then
      if type(delivery)=="string" then delivery={state=delivery} end
      assert(type(delivery)=="table","message delivery must be a state or table")
    end
    local labels={sending="Sending…",sent="Sent",
      delivered="Delivered",received="Received",read="Read"}
    local state=delivery and (delivery.state or "sent")
    if state then assert(labels[state],"message delivery has an unknown state") end
    local label=state and (labels[state]..
      (delivery.time and " · "..tostring(delivery.time) or ""))
    local labelSize=label and M.text.measure_text(label,{width=1000,
      font_size=11,font_family=t.font_family,wrap="none"})
    local labelWidth=labelSize and
      math.min(112,math.max(25,labelSize.width+3)) or 0
    local timestampWidth=timestamp and M.text.measure_text(timestamp,{
      width=1000,font_size=11,font_family=t.font_family,
      wrap="none"}).width+3 or 0
    local nameWidth=name and name~="" and M.text.measure_text(name,{
      width=100000,font_size=size(o,"name_font_size",12),
      font_family=t.font_family,font_weight=700,wrap="none"}).width or 0
    local reactions=item.reactions or {}
    assert(type(reactions)=="table" and #reactions<=reactionCapacity,
      "message reactions exceed max_reactions")
    local reactionValues,reactionWidths={},{}
    local reactionSpan=0
    for j,reaction in ipairs(reactions) do
      if type(reaction)=="string" then reaction={emoji=reaction} end
      assert(type(reaction)=="table" and type(reaction.emoji)=="string",
        "message reaction needs an emoji")
      local value=reaction.emoji..
        (reaction.count and " "..tostring(reaction.count) or "")
      local measured=M.text.measure_text(value,{width=1000,font_size=12,
        font_family=t.font_family,wrap="none"})
      local reactionWidth=math.min(82,
        math.max(28,measured.width+2*reactionPadding))
      reactionValues[j]=value;reactionWidths[j]=reactionWidth
      reactionSpan=reactionSpan+reactionWidth+(j>1 and reactionGap or 0)
    end
    local hasMetadata=delivery~=nil or #reactions>0
    local hasHeader=(name~=nil and name~="") or timestamp~=nil
    local bubbleWidth=bw
    if fit then
      local requestedMax=size(item,"max_bubble_width",maxBubbleWidth)
      local available=math.min(requestedMax,w-avatarSpace-16)
      assert(available>2*padding,
        "max_bubble_width must leave room for the avatar and padding")
      local contentLimit=available-2*padding
      local bodyWidth=M.text.measure_text(textValue,{width=100000,
        font_size=size(o,"font_size",15),font_family=t.font_family,
        wrap="none"}).width
      local headerWidth=2*padding+nameWidth+
        (timestamp and timestampWidth+8 or 0)+
        (outside and avatar and avatarSize+avatarGap or 0)
      local receiptWidth=state and
        labelWidth+(state=="sending" and 0 or
          (state=="sent" and 13 or 19))+12 or 0
      local metadataWidth=math.max(reactionSpan+2*padding,
        receiptWidth+padding+(reactionSpan>0 and reactionSpan+10 or 0))
      assert(metadataWidth<=available,
        "max_bubble_width is too narrow for chat reactions and delivery")
      assert(headerWidth<=available,
        "max_bubble_width is too narrow for chat name and timestamp")
      -- Leave a little room for the renderer's word-boundary width rounding.
      bubbleWidth=math.min(available,math.max(2*padding+20,
        math.min(bodyWidth+16,contentLimit)+2*padding,
        math.min(headerWidth,available),metadataWidth))
    end
    local fontSize=size(o,"font_size",15)
    local measuredBody=M.text.measure_text(textValue,{
      width=bubbleWidth-2*padding,font_size=fontSize,
      font_family=t.font_family,wrap="word"})
    local bodyHeight=math.max(fontSize+4,measuredBody.height+4)
    local tailEnabled=tail and bubbles
    local nominalHeight=outside and bodyHeight+20 or
      (hasHeader and 35 or 10)+bodyHeight+(hasMetadata and 33 or 12)
    local defaultTailRise=avatar and
      math.max(8,math.min(22,avatarSize*.55)) or
      math.max(18,math.min(64,nominalHeight*.38))
    local tailRise=size(item,"bubble_tail_rise",
      size(o,"bubble_tail_rise",defaultTailRise))
    local bubbleY=outside and
      (tailEnabled and avatar and 3+avatarSize+tailGap+tailRise or 48) or 0
    local textY=outside and bubbleY+10 or (hasHeader and 35 or 10)
    local bubbleHeight=outside and bodyHeight+20 or textY+bodyHeight+12
    local footerY=outside and bubbleY+bubbleHeight+8 or
      (hasMetadata and textY+bodyHeight+3 or nil)
    if not outside and hasMetadata then bubbleHeight=footerY+30 end
    local tailSide=mine and "right" or "left"
    local tailEdge=outside and "top" or
      (avatarPosition=="bottom" and "bottom" or "top")
    part.root:set{x=mine and w-bubbleWidth-8-avatarSpace or 8+avatarSpace,
      width=bubbleWidth}
    local avatarX,avatarY
    if avatar then
      local src=avatar.src
      assert(src==nil or (type(src)=="string" and src~=""),
        "message avatar src must be a non-empty string")
      local initials=avatar.initials or
        (tostring(name or ""):match("%a") or "?"):upper()
      if tailEnabled then
        if outside then
          avatarX=mine and bubbleWidth-avatarSize or 0
          avatarY=3
        else
          avatarX=tailSide=="right" and bubbleWidth+tailRise+tailGap or
            -tailRise-tailGap-avatarSize
          avatarY=tailEdge=="bottom" and
            bubbleY+bubbleHeight-avatarSize or bubbleY
        end
      else
        avatarX=outside and (mine and bubbleWidth-avatarSize or 0) or
          (mine and bubbleWidth+avatarGap or -avatarSpace)
        avatarY=outside and 3 or (avatarPosition=="bottom" and
          bubbleY+bubbleHeight-avatarSize or bubbleY+4)
      end
      part.avatar:set{x=avatarX,y=avatarY}
      part.avatar_surface:set{fill=avatar.fill or t.surface_alt}
      part.avatar_initials:set{text=initials,
        color=avatar.color or t.foreground}
      if src then part.avatar_photo:set{src=src} end
      part.avatar_photo:show(src~=nil)
      part.avatar_initials:show(src==nil)
      part.avatar:show(true)
    else part.avatar:show(false) end
    local bubbleFill=item.fill or (mine and (o.mine_fill or t.accent) or
      (o.other_fill or t.surface_alt))
    local bubbleBorder=item.border_color or o.border_color or "#00000000"
    local bubbleBorderWidth=item.border_width or o.border_width or 0
    local bubbleRadius=item.radius or o.bubble_radius or 12
    part.bubble:set{y=bubbleY,width=bubbleWidth,height=bubbleHeight,
      opacity=bubbles and not tailEnabled and 1 or 0,fill=bubbleFill,
      stroke=bubbleBorder,stroke_width=bubbleBorderWidth,
      radius=bubbleRadius}
    if tailEnabled then
      local outline=outside and bubbleOutline or horizontalBubbleOutline
      part.bubble_tail:set{data=outline(bubbleWidth,bubbleY,bubbleHeight,
        bubbleRadius,tailSide,tailEdge,tailRise),
        fill=bubbleFill,stroke=bubbleBorder,
        stroke_width=bubbleBorderWidth}
      part.bubble_tail:show(true)
    else part.bubble_tail:show(false) end
    part.text:set{text=textValue,width=bubbleWidth-2*padding,
      color=item.color or (bubbles and mine and t.background or t.foreground)}
    if name and name~="" then
      local nameX
      if outside and avatar then
        nameX=mine and math.max(0,avatarX-avatarGap-nameWidth) or
          avatarX+avatarSize+avatarGap
      else
        nameX=mine and bubbleWidth-padding-nameWidth or padding
      end
      part.user_name:set{text=name,x=nameX,y=outside and 8 or 5,
        width=math.max(1,nameWidth),
        text_align=mine and "right" or "left",
        color=item.name_color or (outside and t.foreground or
          (mine and t.background or t.accent))}
      part.user_name:show(true)
    else part.user_name:show(false) end
    if timestamp then
      part.timestamp:set{text=timestamp,y=outside and 8 or 5,
        x=mine and (outside and 0 or padding) or
          bubbleWidth-padding-timestampWidth,
        width=timestampWidth,
        text_align=mine and "left" or "right",
        color=item.timestamp_color or
          (outside and t.muted or (mine and t.background or t.muted))}
      part.timestamp:show(true)
    else part.timestamp:show(false) end
    if delivery then
      local baseColor=delivery.color or
        (outside and t.muted or (mine and t.background or t.muted))
      local checkColor=delivery.check_color or delivery.color or
        (state=="read" and (outside and t.info or
          (mine and "#256eaa" or t.info)) or baseColor)
      local labelColor=state=="read" and checkColor or baseColor
      local labelX=bubbleWidth-12-labelWidth
      part.delivery:set{text=label,color=labelColor,x=labelX,
        y=footerY,width=labelWidth}
      part.delivery:show(true)
      local checkY=footerY+7
      local function checkPath(x)
        return ("M %g %g L %g %g L %g %g"):
          format(x,checkY+5,x+3,checkY+8,x+10,checkY)
      end
      local doubled=state=="delivered" or state=="received" or state=="read"
      part.delivery_check_1:set{data=checkPath(labelX-19),stroke=checkColor}
      part.delivery_check_2:set{data=checkPath(labelX-13),stroke=checkColor}
      part.delivery_check_1:show(doubled)
      part.delivery_check_2:show(state~="sending")
    else
      part.delivery:show(false)
      part.delivery_check_1:show(false)
      part.delivery_check_2:show(false)
    end
    local reactionX=outside and 0 or padding
    for j,reactionPart in ipairs(part.reactions) do
      local reaction=reactions[j]
      if reaction then
        if type(reaction)=="string" then reaction={emoji=reaction} end
        local reactionWidth=reactionWidths[j]
        reactionPart.text:set{text=reactionValues[j],x=reactionX,
          y=footerY,
          width=reactionWidth,
          color=reaction.color or t.foreground}
        reactionPart.surface:set{x=reactionX,y=footerY,width=reactionWidth,
          fill=reaction.fill or t.surface,
          stroke=reaction.border_color or t.border}
        reactionPart.surface:show(true);reactionPart.text:show(true)
        reactionX=reactionX+reactionWidth+reactionGap
      else
        reactionPart.surface:show(false);reactionPart.text:show(false)
      end
    end
    part.text:set{y=textY,
      height=bodyHeight,vertical_align="top"}
  end
  local c=result(n,parts)
  function c:set_state(state)
    state=options(state)
    local messages=entries(state.messages or items,"chat messages")
    assert(#messages<=capacity,"chat messages exceed max_messages")
    for i=1,capacity do current[i]=messages[i];paint(i,current[i]);parts.messages[i].root:set{opacity=current[i] and 1 or 0} end
    return self
  end
  local tracks,baseline,owner={},{},nil
  local function copyMessages(values) local out={};for i,v in pairs(values) do out[i]=v end;return out end
  function c:animate_to(stage,timing)
    timing=options(timing)
    local target
    if timing.index then
      local i=finite(timing.index,"message index")
      assert(i%1==0 and i>=1 and i<=capacity,"message index is out of range")
      target=copyMessages(current)
      if timing.remove then target[i]=nil else target[i]=timing.message or {} end
    else target=copyMessages(entries(timing.messages,"chat messages")) end
    assert(#target<=capacity,"chat messages exceed max_messages")
    local at=finite(timing.at,"animation at",0)
    assert(at>=0 and (#tracks==0 or at>=tracks[#tracks].at),"chat animations must be scheduled in time order")
    if #tracks==0 then baseline=copyMessages(current) end
    tracks[#tracks+1]={from=copyMessages(current),to=target,at=at,
      duration=size(timing,"duration",.25),distance=size(timing,"distance",14),
      stagger=size(timing,"stagger",0),easing=timing.easing}
    current=target
    local stageNode=parentNode(stage)
    assert(owner==nil or owner==stageNode,"chat animations must share a stage")
    if not owner then owner=stageNode;owner:on_frame(function(ctx)
      local active
      for _,a in ipairs(tracks) do if ctx.time>=a.at then active=a else break end end
      local changed=0
      for i,part in ipairs(parts.messages) do
        local old,new
        if active then old,new=active.from[i],active.to[i] else old,new=baseline[i],baseline[i] end
        local differs=old~=new
        local p=active and transition(ctx,active.at+changed*active.stagger,active.duration,active.easing) or 1
        if differs then changed=changed+1 end
        local item=old and new and (p<.5 and old or new) or (old or new)
        if item then paint(i,item) end
        local alpha=old and new and 1 or (new and p or 1-p)
        local distance=active and active.distance or 0
        part.root:show(item~=nil and alpha>0)
        part.root:set{y=6+(i-1)*row+(differs and (new and (1-p)*distance or -p*distance) or 0),opacity=item and alpha or 0}
      end
    end) end
    return self
  end
  function c:highlight(stage,timing)
    timing=options(timing)
    local index=finite(timing.index,"highlight index",1)
    assert(index%1==0 and index>=1 and index<=capacity,
      "highlight index is out of range")
    local part=parts.messages[index]
    local item=current[index]
    assert(item,"highlight needs an existing message")
    if type(item)~="table" then item={text=item} end
    local kind=timing.kind or "box"
    assert(kind=="box" or kind=="underline" or kind=="glow",
      "highlight kind must be box, underline, or glow")
    local target=timing.target or "message"
    local fontSize=size(o,"font_size",15)
    local bounds=timing.bounds
    local x,y,hw,hh=padding,part.text.props.y,
      part.text.props.width,fontSize+10
    if bounds then
      assert(type(bounds)=="table","highlight bounds must be a table")
      x=finite(bounds.x,"highlight x",x)
      y=finite(bounds.y,"highlight y",y)
      hw=size(bounds,"width",hw);hh=size(bounds,"height",hh)
    elseif target=="word" or target=="link" then
      local needle=timing.text
      assert(type(needle)=="string" and needle~="",
        "word or link highlight needs text")
      local source=tostring(item.text or "")
      local first,last=source:find(needle,1,true)
      assert(first and not source:sub(1,last):find("\n",1,true),
        "highlight target must be on the first text line or use bounds")
      local measure={width=10000,font_size=fontSize,
        font_family=t.font_family,wrap="none"}
      local prefix=M.text.measure_text(source:sub(1,first-1),measure)
      local marked=M.text.measure_text(needle,measure)
      x=padding+prefix.width;hw=marked.width+4
    else
      assert(target=="message","highlight target must be message, word, or link")
      hh=math.min(row-16,math.max(fontSize+10,part.text.props.height))
    end
    local at=finite(timing.at,"highlight at",0)
    local duration=size(timing,"duration",.8)
    assert(duration>0,"highlight duration must be positive")
    local highlightColor=timing.color or (item.mine and "#12695b" or t.accent)
    parentNode(stage):on_frame(function(ctx)
      local p=clamp((ctx.time-at)/duration,0,1)
      local opacity=(ctx.time<at or ctx.time>at+duration) and 0 or
        math.min(1,p*5,(1-p)*4)
      part.highlight_box:show(kind=="box" and opacity>0)
      part.highlight_line:show(kind=="underline" and opacity>0)
      part.highlight_glow:show(kind=="glow" and opacity>0)
      part.highlight_box:set{x=x-3,y=y-2,width=hw+6,height=hh+4,
        fill=highlightColor,opacity=opacity*.24}
      part.highlight_line:set{x=x,y=y+hh-3,width=hw*clamp(p*3,0,1),
        height=3,fill=highlightColor,opacity=opacity}
      part.highlight_glow:set{x=x-7,y=y-6,width=hw+14,height=hh+12,
        fill=highlightColor,opacity=opacity*.32}
    end)
    return self
  end
  c:set_state{messages=items}
  return c
end)

named("command_palette", function(parent,o,t)
  local w=size(o,"width",620)
  local items=entries(o.items,"command items")
  local visible=math.min(#items,size(o,"visible_rows",6))
  local h=size(o,"height",62+visible*52+40)
  local n=root(parent,o,w,h)
  local parts={}
  parts.surface=rect(n,0,0,w,h,t.surface,t.radius,{stroke=t.border,stroke_width=1})
  parts.search=B.search_field(n,{x=12,y=12,width=w-24,height=42,
    value=o.query,placeholder=o.placeholder or "Search commands…",focused=o.focused},t)
  parts.results=B.result_list(n,{x=12,y=62,width=w-24,height=visible*52+4,
    items=items,selected=o.selected,visible_rows=visible,fill=t.surface},t)
  line(n,12,h-35,w-12,h-35,t.border,1)
  parts.footer=text(n,o.footer or "↑↓ Navigate     ↵ Open     Esc Close",16,h-31,w-32,26,t,12,t.muted)
  local c=result(n,parts)
  function c:set_state(state) parts.results:set_state(state);return self end
  function c:animate_to(stage,timing) parts.results:animate_to(stage,timing);return self end
  return c
end)
named("settings_panel", function(parent,o,t)
  local c=B.app_window(parent,o,t)
  c.parts.settings=B.settings_list(c.parts.content,{x=12,y=12,width=size(o,"width",720)-24,
    items=o.items or {}},t)
  return c
end)
named("notification_center", function(parent,o,t)
  local items=entries(o.items,"notifications")
  local w=size(o,"width",360)
  local row=88
  local n=root(parent,o,w,#items*row+48)
  local parts={notices={}}
  rect(n,0,0,w,#items*row+48,t.surface,t.radius)
  text(n,o.title or "Notifications",16,8,w-32,32,t,19)
  for i,item in ipairs(items) do
    parts.notices[i]=B.toast(n,{x=8,y=42+(i-1)*row,width=w-16,height=row-6,
      title=item.title,message=item.message,kind=item.kind},t)
  end
  return result(n,parts)
end)
named("media_player", function(parent,o,t)
  local w=size(o,"width",560)
  local h=size(o,"height",360)
  local n=root(parent,o,w,h)
  local parts={}
  local videoHeight=math.max(0,h-14)
  local radius=size(o,"radius",0)
  parts.frame=n:mask{x=0,y=0,width=w,height=videoHeight,shape="Rectangle",radius=radius}
  parts.artwork=rect(parts.frame,0,0,w,videoHeight,o.artwork_fill or t.background)
  if o.src then
    local method=o.kind=="video" and "video" or "image"
    parts.media=parts.frame[method](parts.frame,{x=0,y=0,width=w,
      height=videoHeight,src=o.src})
    parts[method]=parts.media
  end
  local progress=math.max(0,math.min(1,finite(o.progress,"progress",0)))
  parts.track=rect(n,0,videoHeight+4,w,5,t.border,2)
  parts.progress=rect(n,0,videoHeight+4,w*progress,5,t.accent,2)
  local overlay=parts.frame:group{x=w/2-28,y=videoHeight/2-28,width=56,height=56}
  parts.overlay=overlay
  parts.icon_background=overlay:ellipse{width=56,height=56,fill="#aa000000"}
  parts.icon=B.icon(overlay,{x=17,y=17,width=22,height=22,
    symbol="play",color="#ffffff"},t).root
  local c=result(n,parts)
  local playing=o.playing==true
  local function showIcon(alpha)
    alpha=clamp01(alpha)
    overlay:set{opacity=alpha,scale_x=.9+.1*alpha,scale_y=.9+.1*alpha}
  end
  function c:set_state(state)
    state=options(state)
    if state.playing~=nil then
      assert(type(state.playing)=="boolean","playing must be boolean")
      playing=state.playing
    end
    if state.progress~=nil then
      local p=clamp01(finite(state.progress,"progress"))
      parts.progress:set{width=w*p}
    end
    local visible=not playing or o.show_play_icon==true
    local duration=state.play_icon_duration or o.play_icon_duration
    if playing and duration then
      local elapsed=finite(state.elapsed,"elapsed",0)
      visible=visible and elapsed<size(state,"play_icon_duration",duration)
    end
    local alpha=visible and 1 or 0
    if playing and duration and visible then
      local elapsed=finite(state.elapsed,"elapsed",0)
      local fade=math.min(.14,duration/3)
      alpha=math.min(1,elapsed/fade,(duration-elapsed)/fade)
    end
    showIcon(alpha)
    return self
  end
  function c:animate_to(stage,timing)
    timing=options(timing)
    assert(type(timing.playing)=="boolean","playing must be boolean")
    local from=playing and 0 or 1
    local to=timing.playing and 0 or 1
    local at=finite(timing.at,"play state at",0)
    local duration=size(timing,"duration",.25)
    playing=timing.playing
    parentNode(stage):on_frame(function(ctx)
      local p=transition(ctx,at,duration,timing.easing)
      showIcon(from+(to-from)*p)
    end)
    return self
  end
  function c:indicate_play(stage,timing)
    timing=options(timing)
    local at=finite(timing.at,"play at",0)
    local duration=size(timing,"duration",.6)
    local fade=size(timing,"fade_duration",math.min(.14,duration/3))
    assert(fade>0,"play icon fade duration must be positive")
    parentNode(stage):on_frame(function(ctx)
      local elapsed=ctx.time-at
      if not playing then showIcon(1)
      elseif elapsed<0 or elapsed>=duration then showIcon(0)
      else showIcon(math.min(1,elapsed/fade,(duration-elapsed)/fade)) end
    end)
    return self
  end
  c:set_state{playing=playing}
  return c
end)

named("code_editor", function(parent,o,t)
  local w=size(o,"width",640)
  local h=size(o,"height",390)
  local c=B.app_window(parent,{x=o.x,y=o.y,width=w,height=h,title=o.title or "Code"},t)
  local content=c.parts.content
  content:path{data=bottomRoundedPath(w,h-44,o.radius or t.radius),fill=t.background}
  if o.active_line then rect(content,44,12+(o.active_line-1)*26,w-44,26,t.surface_alt) end
  if o.line_numbers~=false then
    for i=1,math.min(12,size(o,"visible_lines",10)) do
      text(content,i,7,12+(i-1)*26,27,26,t,13,t.muted,{text_align="right"})
    end
  end
  c.parts.editor=content:code{x=44,y=8,width=w-48,height=h-56,
    code=o.code or "",language=o.language or "lua",theme=o.theme or "dark",
    font_family=t.mono_family,font_size=o.font_size or 18,line_height=26,
    background_opacity=0,padding_x=8,padding_y=4}
  return c
end)
named("terminal", function(parent,o,t)
  local w=size(o,"width",620)
  local h=size(o,"height",340)
  local c=B.app_window(parent,{x=o.x,y=o.y,width=w,height=h,title=o.title or "Terminal"},t)
  local content=c.parts.content
  local lines=entries(o.lines,"terminal lines")
  content:path{data=bottomRoundedPath(w,h-44,o.radius or t.radius),fill=t.background}
  c.parts.lines={}
  for i,item in ipairs(lines) do
    local value=type(item)=="table" and item.text or item
    c.parts.lines[i]=text(content,value,16,12+(i-1)*26,w-32,26,t,16,
      type(item)=="table" and item.color or t.foreground,{font_family=t.mono_family})
  end
  c.parts.prompt=text(content,(o.prompt or "$ ")..(o.command or ""),16,h-88,w-32,28,t,16,
    t.accent,{font_family=t.mono_family})
  return c
end)
named("code_diff", function(parent,o,t)
  local lines=entries(o.lines,"diff lines")
  local w=size(o,"width",620)
  local row=size(o,"row_height",26)
  local n=root(parent,o,w,math.max(1,#lines)*row+12)
  local parts={lines={},markers={},backgrounds={},highlights={}}
  local before,after,oldIndex,newIndex={},{},{},{}
  for i,item in ipairs(lines) do
    if type(item)~="table" then item={text=item} end
    local value=item.text or ""
    if item.kind~="added" then oldIndex[i]=#before+1;before[#before+1]=value end
    if item.kind~="removed" then newIndex[i]=#after+1;after[#after+1]=value end
  end
  local highlightOptions={language=o.language or "lua",theme=o.theme or "dark"}
  local oldCode=M.text.highlight_code(table.concat(before,"\n"),highlightOptions)
  local newCode=M.text.highlight_code(table.concat(after,"\n"),highlightOptions)
  rect(n,0,0,w,math.max(1,#lines)*row+12,t.background,t.radius)
  for i,item in ipairs(lines) do
    if type(item)~="table" then item={text=item} end
    local kind=item.kind or "context"
    local y=6+(i-1)*row
    local color=kind=="added" and t.success or kind=="removed" and t.error or t.muted
    if kind~="context" then parts.backgrounds[i]=rect(n,4,y,w-8,row,kind=="added" and "#244437" or "#493336") end
    parts.markers[i]=text(n,kind=="added" and "+" or kind=="removed" and "−" or "",
      10,y-2,18,row,t,o.font_size or 14,color,{font_family=t.mono_family})
    local source=kind=="removed" and oldCode or newCode
    local highlighted=source.lines[kind=="removed" and oldIndex[i] or newIndex[i]]
    parts.highlights[i]=highlighted
    local clip=n:clip{x=32,y=y,width=w-44,height=row}
    parts.lines[i]=clip:rich_text{x=0,y=-2,width=w-40,height=row,text=highlighted.html,
      color=source.foreground,font_family=t.mono_family,font_size=o.font_size or 14,
      line_height=math.min(row,(o.font_size or 14)*1.25),vertical_align="center",wrap="none"}
  end
  return result(n,parts)
end)


named("log_view", function(parent,o,t)
  local items=entries(o.lines,"log lines")
  local w=size(o,"width",600)
  local row=size(o,"row_height",25)
  local visible=math.min(#items,size(o,"visible_rows",12))
  local n=root(parent,o,w,visible*row+14)
  local parts={lines={}}
  rect(n,0,0,w,visible*row+14,t.background,t.radius)
  local scroll=math.max(0,math.floor(finite(o.scroll_offset,"scroll offset",0)))
  for i=1,visible do
    local item=items[i+scroll] or {}
    if type(item)~="table" then item={text=item} end
    local color=item.level=="error" and t.error or item.level=="warn" and t.warning or t.foreground
    parts.lines[i]=text(n,(item.time and item.time.."  " or "")..(item.text or ""),
      12,5+(i-1)*row,w-24,row,t,13,color,{font_family=t.mono_family})
  end
  return result(n,parts)
end)
named("request_response", function(parent,o,t)
  local w=size(o,"width",650)
  local h=size(o,"height",400)
  local n=root(parent,o,w,h)
  local parts={}
  rect(n,0,0,w,h,t.surface,t.radius)
  parts.method=rect(n,12,12,66,34,t.accent,6)
  text(n,o.method or "GET",15,12,60,34,t,14,t.background,{text_align="center",font_weight=700})
  parts.url=text(n,o.url or "https://api.example.com/items",90,12,w-102,34,t,16)
  line(n,12,56,w-12,56,t.border,1)
  local y=62
  local function jsonBody(value,top,height,pretty,fontSize,language)
    local encoded=pretty and prettyJson(value) or
      (type(value)=="table" and M.data.to_json(value) or tostring(value))
    if pretty then
      return text(n,encoded,18,top,w-36,height,t,fontSize,t.foreground,
        {font_family=t.mono_family,wrap="none",vertical_align="top",
          line_height=fontSize*1.35})
    end
    return n:code{x=12,y=top,width=w-24,height=height,code=encoded,
      language=language or "json",font_family=t.mono_family,
      font_size=fontSize,background_opacity=0}
  end
  local function headers(label,values)
    if not values then return nil end
    assert(type(values)=="table","headers must be a table")
    local rows={}
    if #values>0 then
      for _,entry in ipairs(values) do
        rows[#rows+1]=type(entry)=="table" and
          (tostring(entry.name)..": "..tostring(entry.value)) or tostring(entry)
      end
    else
      local keys={}
      for key in pairs(values) do keys[#keys+1]=key end
      table.sort(keys)
      for _,key in ipairs(keys) do rows[#rows+1]=key..": "..tostring(values[key]) end
    end
    local heading=text(n,label,18,y,w-36,18,t,12,t.accent,{font_weight=700})
    y=y+18
    local node=text(n,table.concat(rows,"\n"),18,y,w-36,#rows*17,t,13,
      t.muted,{font_family=t.mono_family,wrap="none",vertical_align="top",line_height=17})
    y=y+#rows*17+6
    return node,heading
  end
  parts.request_headers,parts.request_headers_label=headers("REQUEST HEADERS",o.request_headers)
  if o.request_body~=nil then
    parts.request_body_label=text(n,"REQUEST BODY",18,y,w-36,18,t,12,t.accent,
      {font_weight=700})
    y=y+18
    local requestHeight=size(o,"request_body_height",math.min(80,h*.18))
    parts.request_body=jsonBody(o.request_body,y,requestHeight,
      o.prettify_request or o.prettify_json,size(o,"request_font_size",14),
      o.request_language or o.language)
    y=y+requestHeight+6
  end
  parts.status=text(n,(o.status or "200 OK"),18,y,w-36,24,t,15,t.success)
  parts.spinner=B.spinner(n,{x=18,y=y,width=22},t)
  parts.loading_label=text(n,o.loading_text or "Sending request…",48,y,
    w-66,24,t,14,t.muted)
  y=y+26
  parts.response_headers,parts.response_headers_label=
    headers("RESPONSE HEADERS",o.response_headers)
  local body=o.response_body or o.body or "{}"
  parts.body=jsonBody(body,y+4,math.max(0,h-y-12),
    o.prettify_response or o.prettify_json,size(o,"response_font_size",16),
    o.language)
  local requestNodes={parts.request_headers_label,parts.request_headers,
    parts.request_body_label,parts.request_body}
  local responseNodes={parts.status,parts.response_headers_label,
    parts.response_headers,parts.body}
  local c=result(n,parts)
  local function each(nodes,callback)
    for _,node in pairs(nodes) do if node then callback(node) end end
  end
  local responseY={}
  each(responseNodes,function(node) responseY[node]=node.props.y end)
  function c:set_state(state)
    state=options(state)
    local phase=state.phase or "response"
    assert(phase=="request" or phase=="loading" or phase=="response",
      "request phase must be request, loading, or response")
    each(requestNodes,function(node) node:set{opacity=1} end)
    each(responseNodes,function(node)
      node:set{opacity=phase=="response" and 1 or 0,y=responseY[node]}
    end)
    parts.spinner.root:set{opacity=phase=="loading" and 1 or 0}
    parts.loading_label:set{opacity=phase=="loading" and 1 or 0}
    return self
  end
  function c:animate(stage,timing)
    timing=options(timing)
    local at=finite(timing.at,"request at",0)
    local send=size(timing,"send_duration",.25)
    local loading=size(timing,"loading_duration",.5)
    local reveal=size(timing,"reveal_duration",.25)
    local responseAt=at+send+loading
    parentNode(stage):on_frame(function(ctx)
      local requestProgress=transition(ctx,at,send,timing.easing)
      local responseProgress=transition(ctx,responseAt,reveal,timing.easing)
      each(requestNodes,function(node) node:set{opacity=requestProgress} end)
      each(responseNodes,function(node)
        node:set{opacity=responseProgress,
          y=responseY[node]+8*(1-responseProgress)}
      end)
      local loadingAlpha=math.min(
        transition(ctx,at+send,.12,timing.easing),
        1-transition(ctx,responseAt,.12,timing.easing))
      parts.spinner.root:set{opacity=loadingAlpha}
      parts.spinner:set_state{phase=ctx.time*7}
      parts.loading_label:set{opacity=loadingAlpha}
    end)
    return self
  end
  c:set_state{phase=o.phase or "response"}
  return c
end)

named("toast", function(parent,o,t)
  local w=size(o,"width",340)
  local h=size(o,"height",76)
  local n=root(parent,o,w,h)
  local accent=semanticColor(o.kind or "success",t)
  local parts={}
  parts.surface=rect(n,0,0,w,h,t.surface,t.radius)
  parts.accent=accentRail(n,w,h,t.radius,accent)
  parts.border=rect(n,0,0,w,h,"#00000000",t.radius,
    {stroke=t.border,stroke_width=1})
  parts.title=text(n,o.title or "Done",18,9,w-36,29,t,17)
  parts.message=text(n,o.message or "",18,39,w-36,25,t,13,t.muted)
  return result(n,parts)
end)
named("banner", function(parent,o,t)
  local w=size(o,"width",620)
  local h=size(o,"height",62)
  local n=root(parent,o,w,h)
  local color=semanticColor(o.kind or "info",t)
  local bg=rect(n,0,0,w,h,t.surface_alt,t.radius,{stroke=color,stroke_width=2})
  local message=text(n,o.message or "Important update",18,0,w-36,h,t,16)
  return result(n,{surface=bg,message=message})
end)
named("tooltip", function(parent,o,t)
  local w=size(o,"width",240)
  local h=size(o,"height",48)
  local n=root(parent,o,w,h)
  local bg=rect(n,0,0,w,h,t.surface_alt,8)
  local message=text(n,o.text or "More information",12,0,w-24,h,t,14)
  return result(n,{surface=bg,message=message})
end)
named("badge", function(parent,o,t)
  local w=size(o,"width",100)
  local h=size(o,"height",28)
  local n=root(parent,o,w,h)
  local variant=o.variant or "soft"
  assert(variant=="soft" or variant=="solid" or variant=="outline" or
    variant=="subtle","unknown badge variant")
  local accent=semanticColor(o.kind,t)
  local background=variant=="solid" and accent or variant=="soft" and
    mixColor(t.surface_alt,accent,.22) or "#00000000"
  local foreground=variant=="solid" and t.background or
    o.kind and accent or t.foreground
  local bg=rect(n,0,0,w,h,o.fill or background,o.radius or h/2,
    {stroke=o.stroke or (variant=="outline" and accent or "#00000000"),
      stroke_width=variant=="outline" and (o.stroke_width or 1.5) or 0})
  local value=text(n,o.text or "New",8,0,w-16,h,t,13,o.color or foreground,
    {text_align="center",font_weight=650})
  return result(n,{surface=bg,value=value})
end)
named("spinner", function(parent,o,t)
  local d=size(o,"width",42)
  local n=root(parent,o,d,d)
  local phase=finite(o.phase,"phase",0)
  local thickness=size(o,"thickness",5)
  local radius=math.max(0,d/2-thickness/2-1)
  local start=-math.pi/2+phase*math.pi/5
  local track=n:path{data=arcPath(d/2,d/2,radius,0,2*math.pi,72),
    stroke=o.track_color or t.border,stroke_width=thickness,opacity=.55}
  local active=n:path{data=arcPath(d/2,d/2,radius,start,math.pi*.7,30),
    stroke=o.color or t.accent,stroke_width=thickness,stroke_cap="round"}
  local c=result(n,{track=track,active=active,dots={active}})
  function c:set_state(state)
    local value=finite(options(state).phase,"spinner phase",phase)
    active:set{data=arcPath(d/2,d/2,radius,-math.pi/2+value*math.pi/5,
      math.pi*.7,30)}
    return self
  end
  return c
end)
named("skeleton", function(parent,o,t)
  local w=size(o,"width",360)
  local h=size(o,"height",110)
  local n=root(parent,o,w,h)
  local parts={blocks={}}
  local blocks=o.blocks or {
    {x=0,y=0,width=56,height=56,radius=9},
    {x=72,y=4,width=math.max(0,w-72),height=16,radius=6},
    {x=72,y=30,width=math.max(0,w-72)*.75,height=13,radius=6},
    {x=0,y=78,width=w*.9,height=13,radius=6},
  }
  for i,block in ipairs(blocks) do
    parts.blocks[i]=rect(n,finite(block.x,"skeleton x",0),
      finite(block.y,"skeleton y",0),size(block,"width",w),
      size(block,"height",16),block.fill or o.fill or t.surface_alt,
      size(block,"radius",6))
  end
  parts.shimmers={}
  local bandWidth=size(o,"shimmer_width",math.max(48,w*.22))
  if o.shimmer then
    for i,block in ipairs(parts.blocks) do
      local p=block.props
      local clip=n:mask{x=p.x,y=p.y,width=p.width,height=p.height,
        shape="Rectangle",radius=p.radius}
      parts.shimmers[i]={x=p.x,
        bar=rect(clip,-bandWidth,0,bandWidth,p.height,"#00000000",0,
          {gradient=o.shimmer_gradient or
            "linear-gradient(90deg, #00ffffff 0%, #45ffffff 50%, #00ffffff 100%)"})}
    end
  end
  local c=result(n,parts)
  function c:set_state(state)
    state=options(state)
    local p=clamp01(finite(state.shimmer_progress,"shimmer_progress",0))
    local x=finite(state.shimmer_x,"shimmer_x",-bandWidth+(w+bandWidth)*p)
    for _,item in ipairs(parts.shimmers) do
      item.bar:set{x=x-item.x}
    end
    return self
  end
  function c:animate(stage,timing)
    timing=options(timing)
    assert(o.shimmer==true,"enable shimmer on the skeleton first")
    local at=finite(timing.at,"shimmer at",0)
    local duration=size(timing,"duration",1.1)
    assert(duration>0,"shimmer duration must be positive")
    local loops=finite(timing.loops,"shimmer loops",1e9)
    parentNode(stage):on_frame(function(ctx)
      local elapsed=ctx.time-at
      if elapsed<0 then self:set_state{shimmer_progress=0}
      elseif elapsed>=duration*loops then self:set_state{shimmer_progress=1}
      else self:set_state{shimmer_progress=(elapsed%duration)/duration} end
    end)
    return self
  end
  if o.shimmer and o.stage then c:animate(o.stage,{duration=o.shimmer_duration}) end
  return c
end)
named("skeleton_group", function(parent,o,t)
  local w=size(o,"width",480)
  local h=size(o,"height",250)
  local n=root(parent,o,w,h)
  local parts={skeletons={}}
  local bandWidth=size(o,"shimmer_width",math.max(48,w*.22))
  local c=result(n,parts)
  function c:add_skeleton(spec)
    spec=options(spec)
    local child={}
    for key,value in pairs(spec) do child[key]=value end
    child.shimmer=true
    child.shimmer_width=bandWidth
    local skeleton=B.skeleton(n,child,t)
    parts.skeletons[#parts.skeletons+1]=skeleton
    return skeleton
  end
  function c:set_state(state)
    state=options(state)
    local p=clamp01(finite(state.shimmer_progress,"shimmer_progress",0))
    local x=-bandWidth+(w+bandWidth)*p
    for _,skeleton in ipairs(parts.skeletons) do
      skeleton:set_state{shimmer_x=x-(skeleton.root.props.x or 0)}
    end
    return self
  end
  function c:animate(stage,timing)
    timing=options(timing)
    local at=finite(timing.at,"shimmer at",0)
    local duration=size(timing,"duration",1.1)
    assert(duration>0,"shimmer duration must be positive")
    parentNode(stage):on_frame(function(ctx)
      local elapsed=ctx.time-at
      self:set_state{shimmer_progress=elapsed<0 and 0 or (elapsed%duration)/duration}
    end)
    return self
  end
  for _,spec in ipairs(entries(o.items,"skeleton group items")) do c:add_skeleton(spec) end
  if o.stage then c:animate(o.stage,{duration=o.shimmer_duration}) end
  return c
end)
named("empty_state", function(parent,o,t)
  local w=size(o,"width",420)
  local h=size(o,"height",250)
  local n=root(parent,o,w,h)
  local symbol=o.kind=="error" and "x" or o.kind=="success" and "check" or
    o.kind=="warning" and "triangle-alert" or o.kind=="info" and "info" or "search"
  local icon=B.icon(n,{x=w/2-24,y=30,width=48,height=48,symbol=symbol,
    color=semanticColor(o.kind,t)},t)
  local title=text(n,o.title or "Nothing here yet",12,102,w-24,40,t,
    size(o,"title_size",24),t.foreground,
    {text_align="center"})
  local message=text(n,o.message or "",36,150,w-72,70,t,15,t.muted,
    {text_align="center",wrap="word"})
  return result(n,{icon=icon.root,title=title,message=message})
end)

named("cursor", function(parent,o,t)
  local w=size(o,"width",24)
  local h=size(o,"height",32)
  local n=root(parent,o,w,h)
  local kind=o.kind or "pointer"
  local body
  if kind=="caret" then body=rect(n,w/2-1,0,2,h,t.foreground,1)
  elseif kind=="hand" then
    body=n:path{data="M 5 19 Q 4 17 5.5 16 Q 7 15 8.5 17 L 10 19 "..
      "L 10 6 Q 10 3.5 12 3.5 Q 14 3.5 14 6 L 14 14 "..
      "Q 14 12 16 12 Q 18 12 18 14 L 18 15 "..
      "Q 18.5 13.5 20 14 Q 22 14.5 22 16.5 L 22 17.5 "..
      "Q 23 16.5 24 17.5 Q 25 18.5 24.5 21 L 23 27 "..
      "Q 22 30 19 30 L 13 30 Q 10 30 8 27 Z",scale_x=w/26,
      scale_y=h/32,fill=o.color or t.foreground,
      stroke=t.shadow,stroke_width=1.35,stroke_join="round"}
  else
    body=n:path{data="M 2 1 L 2 27 L 8 21 L 12 31 L 17 29 "..
      "L 13 19 L 21 19 Z",scale_x=w/24,scale_y=h/32,
      fill=o.color or t.foreground,stroke=t.shadow,stroke_width=1.2}
  end
  return result(n,{cursor=body})
end)
named("click_indicator", function(parent,o,t)
  local d=size(o,"width",68)
  local n=root(parent,o,d,d)
  local p=math.max(0,math.min(1,finite(o.progress,"progress",.5)))
  local outer=n:ellipse{x=4-p*4,y=4-p*4,width=d-8+p*8,height=d-8+p*8,
    stroke=o.color or t.accent,stroke_width=3,opacity=1-p}
  local center=n:ellipse{x=d/2-5,y=d/2-5,width=10,height=10,fill=o.color or t.accent}
  return result(n,{ring=outer,center=center})
end)
named("touch_indicator", function(parent,o,t)
  local d=size(o,"width",76)
  local n=root(parent,o,d,d)
  local kind=o.kind or "tap"
  assert(kind=="tap" or kind=="swipe" or kind=="drag" or kind=="pinch",
    "unknown touch indicator kind")
  local color=o.color or t.accent
  local parts={}
  local function dot(x,y,r,fill,stroke)
    return n:ellipse{x=x-r,y=y-r,width=2*r,height=2*r,fill=fill,
      stroke=stroke,stroke_width=stroke and 2 or 0}
  end
  if kind=="pinch" then
    parts.motion=n:path{data=("M %g %g L %g %g M %g %g L %g %g L %g %g "..
      "M %g %g L %g %g M %g %g L %g %g L %g %g")
      :format(d*.30,d*.30,d*.46,d*.46,
        d*.36,d*.46,d*.46,d*.46,d*.46,d*.36,
        d*.70,d*.70,d*.54,d*.54,
        d*.64,d*.54,d*.54,d*.54,d*.54,d*.64),
      stroke=color,stroke_width=2.6,stroke_cap="round",stroke_join="round"}
    parts.left=dot(d*.15,d*.15,d*.11,t.foreground,t.shadow)
    parts.right=dot(d*.85,d*.85,d*.11,t.foreground,t.shadow)
  elseif kind=="tap" then
    parts.motion=dot(d*.5,d*.5,d*.34,"#00000000",color)
    dot(d*.5,d*.5,d*.23,"#00000000",t.border)
    parts.finger=dot(d*.5,d*.5,d*.11,t.foreground,t.shadow)
  elseif kind=="swipe" then
    parts.motion=line(n,d*.17,d*.5,d*.72,d*.5,color,2.5)
    line(n,d*.62,d*.39,d*.75,d*.5,color,2.5)
    line(n,d*.62,d*.61,d*.75,d*.5,color,2.5)
    parts.finger=dot(d*.28,d*.5,d*.12,t.foreground,t.shadow)
  else
    parts.motion=line(n,d*.26,d*.69,d*.7,d*.3,color,2.5)
    parts.origin=dot(d*.24,d*.71,d*.075,"#00000000",color)
    parts.finger=dot(d*.73,d*.27,d*.12,t.foreground,t.shadow)
  end
  return result(n,parts)
end)
named("keycap", function(parent,o,t)
  local c=B.button(parent,{x=o.x,y=o.y,width=o.width or 52,height=o.height or 44,
    variant="raised",depth=o.depth or 5,text=o.text or "⌘",fill=o.fill or t.surface_alt,
    color=o.color or t.foreground,font_size=o.font_size or 17},t)
  return c
end)
named("shortcut", function(parent,o,t)
  local keys=entries(o.keys,"shortcut keys")
  local w=size(o,"width",#keys*62)
  local n=root(parent,o,w,54)
  local parts={keys={}}
  local x=0
  for i,key in ipairs(keys) do
    local kw=math.max(44,#tostring(key)*13+18)
    parts.keys[i]=B.keycap(n,{x=x,text=key,width=kw},t)
    x=x+kw+8
    if i<#keys then text(n,"+",x-4,0,18,44,t,16,t.muted);x=x+18 end
  end
  return result(n,parts)
end)
named("callout", function(parent,o,t)
  local w=size(o,"width",220)
  local h=size(o,"height",74)
  local n=root(parent,o,w,h)
  local targetX=finite(o.target_x,"target_x",w/2)
  local targetY=finite(o.target_y,"target_y",h+34)
  local cx,cy=w/2,h/2
  local dx,dy=targetX-cx,targetY-cy
  local pointerData=''
  if dx~=0 or dy~=0 then
    local boundary=math.min(dx~=0 and cx/math.abs(dx) or math.huge,dy~=0 and cy/math.abs(dy) or math.huge)
    local radius=math.min(t.radius,cx,cy)
    if math.abs(dx*boundary)>cx-radius and math.abs(dy*boundary)>cy-radius then
      local qx,qy=(dx<0 and -1 or 1)*(cx-radius),(dy<0 and -1 or 1)*(cy-radius)
      local dot,norm=dx*qx+dy*qy,dx*dx+dy*dy
      boundary=(dot+math.sqrt(math.max(0,dot*dot-norm*(qx*qx+qy*qy-radius*radius))))/norm
    end
    if boundary<1 then pointerData=('M %g %g L %g %g'):format(cx+dx*boundary,cy+dy*boundary,targetX,targetY) end
  end
  local pointer=n:path{data=pointerData,stroke=t.accent,stroke_width=2}
  local bg=rect(n,0,0,w,h,t.surface_alt,t.radius,{stroke=t.accent,stroke_width=1})
  local value=text(n,o.text or "Look here",14,8,w-28,h-16,t,16,t.foreground,{wrap="word"})
  return result(n,{surface=bg,text=value,pointer=pointer})
end)
named("highlight", function(parent,o,t)
  local w=size(o,"width",240)
  local h=size(o,"height",80)
  local n=root(parent,o,w,h)
  local border=rect(n,0,0,w,h,"#00000000",o.radius or 8,
    {stroke=o.color or t.accent,stroke_width=o.stroke_width or 3})
  return result(n,{border=border})
end)
named("spotlight", function(parent,o,t)
  local w=size(o,"width",960)
  local h=size(o,"height",540)
  local n=root(parent,o,w,h)
  local fx=finite(o.focus_x,"focus_x",w*.35)
  local fy=finite(o.focus_y,"focus_y",h*.35)
  local fw=size(o,"focus_width",w*.3)
  local fh=size(o,"focus_height",h*.25)
  assert(fx>=0 and fy>=0 and fx+fw<=w and fy+fh<=h,
    "spotlight focus must fit inside its bounds")
  local content=n:group{width=w,height=h}
  if type(o.content)=="function" then o.content(content)
  else
    rect(content,0,0,w,h,t.surface_alt,12)
    rect(content,18,18,w-36,42,t.surface,7)
    text(content,"Project overview",32,18,w-64,42,t,18)
    for i=1,3 do
      rect(content,22,74+(i-1)*64,w-44,48,t.surface,7)
      rect(content,38,92+(i-1)*64,w*.45,11,t.border,5)
    end
    rect(content,fx+16,fy+fh/2-19,fw-32,38,t.accent,8)
    text(content,o.focus_label or "Create scene",fx+16,fy+fh/2-19,
      fw-32,38,t,15,t.background,{text_align="center",font_weight=650})
  end
  local r=math.min(size(o,"radius",12),fw/2,fh/2)
  local hole=("M 0 0 L %g 0 L %g %g L 0 %g Z "..
    "M %g %g L %g %g Q %g %g %g %g L %g %g "..
    "Q %g %g %g %g L %g %g Q %g %g %g %g "..
    "L %g %g Q %g %g %g %g Z")
    :format(w,w,h,h,
      fx+r,fy,fx+fw-r,fy,fx+fw,fy,fx+fw,fy+r,
      fx+fw,fy+fh-r,fx+fw,fy+fh,fx+fw-r,fy+fh,
      fx+r,fy+fh,fx,fy+fh,fx,fy+fh-r,
      fx,fy+r,fx,fy,fx+r,fy)
  local shade=n:path{data=hole,fill=o.shade or "#b0000000"}
  local outline=rect(n,fx,fy,fw,fh,"#00000000",r,
    {stroke=o.outline_color or t.accent,stroke_width=o.outline_width or 2})
  return result(n,{content=content,shade=shade,outline=outline})
end)
named("magnifier", function(parent,o,t)
  local d=size(o,"width",160)
  local n=root(parent,o,d+48,d+48)
  local lens=n:ellipse{x=0,y=0,width=d,height=d,fill=t.surface_alt}
  local mask=n:mask{x=0,y=0,width=d,height=d,shape="Ellipse"}
  local zoom=finite(o.zoom,"zoom",2)
  assert(zoom>0,"zoom must be positive")
  local focusX=finite(o.focus_x,"focus_x",d/2)
  local focusY=finite(o.focus_y,"focus_y",d/2)
  local content=mask:group{x=d/2-focusX*zoom,y=d/2-focusY*zoom,
    scale_x=zoom,scale_y=zoom}
  if type(o.content)=="function" then o.content(content)
  else text(mask,o.text or "2×",16,d*.3,d-32,d*.35,t,28,t.foreground,
    {text_align="center"}) end
  local outline=n:ellipse{x=0,y=0,width=d,height=d,stroke=t.accent,stroke_width=4}
  local handle=line(n,d*.77,d*.77,d+43,d+43,t.accent,10)
  return result(n,{lens=lens,mask=mask,content=content,outline=outline,
    handle=handle})
end)
named("selection_box", function(parent,o,t)
  local w=size(o,"width",200)
  local h=size(o,"height",120)
  local n=root(parent,o,w,h)
  local clip
  if o.clip or o.content then
    clip=n:clip{x=0,y=0,width=w,height=h}
    if type(o.content)=="function" then o.content(clip) end
  end
  local box=rect(n,0,0,w,h,"#00000000",0,{stroke=t.accent,stroke_width=2})
  local handles={}
  local positions={{0,0},{.5,0},{1,0},{0,.5},{1,.5},{0,1},{.5,1},{1,1}}
  for _,point in ipairs(positions) do
    handles[#handles+1]=rect(n,point[1]*w-4,point[2]*h-4,8,8,t.foreground,1)
  end
  local cursor=o.cursor and B.cursor(n,{x=w-2,y=h-2,width=20,height=27,
    kind=type(o.cursor)=="string" and o.cursor or "pointer"},t) or nil
  local c=result(n,{box=box,handles=handles,clip=clip,cursor=cursor})
  function c:set_state(state)
    state=options(state)
    local width=size(state,"width",w)
    local height=size(state,"height",h)
    n:set{width=width,height=height}
    box:set{width=width,height=height}
    if clip then clip:set{width=width,height=height} end
    for i,point in ipairs(positions) do
      handles[i]:set{x=point[1]*width-4,y=point[2]*height-4}
    end
    if cursor then cursor.root:set{x=width-2,y=height-2} end
    w,h=width,height
    return self
  end
  function c:animate_to(stage,timing)
    timing=options(timing)
    local firstW,firstH=w,h
    local lastW=size(timing,"width",w)
    local lastH=size(timing,"height",h)
    local at=finite(timing.at,"selection at",0)
    local duration=size(timing,"duration",.25)
    parentNode(stage):on_frame(function(ctx)
      local p=transition(ctx,at,duration,timing.easing)
      self:set_state{width=firstW+(lastW-firstW)*p,
        height=firstH+(lastH-firstH)*p}
    end)
    return self
  end
  return c
end)
named("text_selection", function(parent,o,t)
  local w=size(o,"width",360)
  local h=size(o,"height",42)
  local n=root(parent,o,w,h)
  local input=o.input==true
  local padding=input and 12 or 0
  local value=tostring(o.value or o.text or "Select this text")
  local px=size(o,"font_size",17)
  local parts={}
  if input then parts.field=rect(n,0,0,w,h,o.fill or t.surface_alt,8,
    {stroke=o.stroke or t.border,stroke_width=1}) end
  parts.highlight=rect(n,padding,4,0,h-8,o.selection_fill or "#6682b9ff",3)
  parts.value=text(n,value,padding,0,w-2*padding,h,t,px,
    o.color or t.foreground)
  local start=finite(o.start,"selection start",0)
  local finish=finite(o.finish,"selection finish",start)
  local function prefixWidth(count)
    count=math.max(0,math.min(utf8.len(value),math.floor(count)))
    local stop=utf8.offset(value,count+1) or (#value+1)
    return M.text.measure_text(value:sub(1,stop-1),{
      width=w-2*padding,font_family=t.font_family,font_size=px,wrap="none"}).width
  end
  local function paint(first,last)
    local a,b=prefixWidth(first),prefixWidth(last)
    parts.highlight:set{x=padding+math.min(a,b),width=math.abs(b-a)}
  end
  local c=result(n,parts)
  function c:set_state(state)
    state=options(state)
    if state.value~=nil then
      value=tostring(state.value);parts.value:set{text=value}
    end
    start=finite(state.start,"selection start",start)
    finish=finite(state.finish,"selection finish",finish)
    paint(start,finish)
    return self
  end
  function c:animate_to(stage,timing)
    timing=options(timing)
    local first,from=start,finish
    local last=finite(timing.finish,"selection finish",finish)
    local at=finite(timing.at,"selection at",0)
    local duration=size(timing,"duration",.25)
    finish=last
    parentNode(stage):on_frame(function(ctx)
      local p=transition(ctx,at,duration,timing.easing)
      local left=prefixWidth(first)
      local right=prefixWidth(from)+(prefixWidth(last)-prefixWidth(from))*p
      parts.highlight:set{x=padding+math.min(left,right),width=math.abs(right-left)}
    end)
    return self
  end
  paint(start,finish)
  return c
end)

named("title_block", function(parent,o,t)
  local w=size(o,"width",680)
  local h=size(o,"height",196)
  local n=root(parent,o,w,h)
  local parts={}
  local eyebrowSize=size(o,"eyebrow_size",13)
  local titleSize=size(o,"title_size",48)
  local subtitleSize=size(o,"subtitle_size",19)
  local gap=size(o,"gap",12)
  local eyebrowHeight=o.eyebrow and eyebrowSize*1.5 or 0
  local titleY=eyebrowHeight+(o.eyebrow and gap or 0)
  local titleLineHeight=o.title_line_height or titleSize*1.14
  local titleMetrics=M.text.measure_text(o.title or "Your next idea",{
    width=w,font_size=titleSize,font_family=t.font_family,font_weight=700,
    wrap="word",line_height=titleLineHeight})
  local titleHeight=math.max(titleSize*1.15,
    size(o,"title_height",titleMetrics.height))
  parts.eyebrow=text(n,o.eyebrow or "",0,0,w,eyebrowHeight,t,eyebrowSize,t.accent,
    {letter_spacing=1.5,font_weight=700,vertical_align="top"})
  parts.title=text(n,o.title or "Your next idea",0,titleY,w,titleHeight,t,titleSize,
    t.foreground,{font_weight=700,wrap="word",vertical_align="top",
      line_height=titleLineHeight})
  parts.subtitle=text(n,o.subtitle or "",0,titleY+titleHeight+gap,w,
    math.max(0,h-titleY-titleHeight-gap),t,subtitleSize,t.muted,
    {wrap="word",vertical_align="top",line_height=o.subtitle_line_height or subtitleSize*1.35})
  return result(n,parts)
end)
named("lower_third", function(parent,o,t)
  local w=size(o,"width",480)
  local h=size(o,"height",112)
  local n=root(parent,o,w,h)
  local bg=rect(n,0,0,w,h,t.surface,t.radius)
  local accent=accentRail(n,w,h,t.radius,t.accent)
  local title=text(n,o.title or "Name",22,12,w-44,48,t,26)
  local subtitle=text(n,o.subtitle or "Role",22,59,w-44,34,t,16,t.muted)
  return result(n,{surface=bg,accent=accent,title=title,subtitle=subtitle})
end)
local function listBlock(parent,o,t,numbered)
  local items=entries(o.items,"list items")
  local w=size(o,"width",480)
  local row=size(o,"row_height",32)
  local gap=size(o,"gap",12)
  local inset=size(o,"marker_width",32)
  local n=root(parent,o,w,#items*row+math.max(0,#items-1)*gap)
  local parts={items={},markers={},entries={}}
  for i,item in ipairs(items) do
    local group=n:group{y=(i-1)*(row+gap),width=w,height=row}
    local bullet=numbered and (tostring(i)..".") or "•"
    local label=text(group,type(item)=="table" and (item.text or item.title) or item,
      inset,-2,w-inset,row,t,18,t.foreground,{wrap="word",line_height=o.line_height or 24})
    local marker=text(group,bullet,0,-2,inset,row,t,20,t.accent)
    marker:set{x=M.state.derived(function() return label:_property_value("x")-inset end),
      y=M.state.derived(function() return label:_property_value("y") end),
      opacity=M.state.derived(function()
      return label._layercake_hidden and 0 or label:_property_value("opacity") or 1
    end)}
    parts.items[i]=label;parts.markers[i]=marker
    parts.entries[i]={root=group,marker=marker,text=label}
  end
  local c=result(n,parts)
  function c:animate(stage,timing)
    timing=options(timing)
    local at=finite(timing.at,"animation at",0)
    local duration=size(timing,"duration",.3)
    local stagger=size(timing,"stagger",.12)
    local distance=size(timing,"distance",10)
    parentNode(stage):on_frame(function(ctx)
      for i,part in ipairs(parts.entries) do
        local p=transition(ctx,at+(i-1)*stagger,duration,timing.easing)
        local alpha=timing.remove and 1-p or p
        part.root:set{opacity=alpha,y=(i-1)*(row+gap)+(1-alpha)*distance}
        part.root:show(alpha>0)
      end
    end)
    return self
  end
  return c
end
named("bullet_list", function(parent,o,t) return listBlock(parent,o,t,false) end)
named("numbered_steps", function(parent,o,t) return listBlock(parent,o,t,true) end)
named("quote_card", function(parent,o,t)
  local w=size(o,"width",520)
  local h=size(o,"height",240)
  local n=root(parent,o,w,h)
  local bg=rect(n,0,0,w,h,t.surface,t.radius)
  text(n,"“",24,10,52,52,t,52,t.accent)
  local quote=text(n,o.quote or "A thought worth sharing.",28,65,w-56,h-120,t,22,
    t.foreground,{wrap="word",vertical_align="top",line_height=29})
  local author=text(n,o.author or "",28,h-43,w-56,27,t,15,t.muted)
  return result(n,{surface=bg,quote=quote,author=author})
end)
named("feature_card", function(parent,o,t)
  local w=size(o,"width",320)
  local h=size(o,"height",200)
  local n=root(parent,o,w,h)
  local bg=rect(n,0,0,w,h,t.surface,t.radius)
  local icon=B.icon(n,{x=20,y=20,width=42,height=42,symbol=o.icon or "star",color=t.accent},t)
  local title=text(n,o.title or "Feature",20,75,w-40,34,t,22,t.foreground,
    {font_weight=650})
  local body=text(n,o.description or "",20,116,w-40,math.max(0,h-132),t,15,
    t.muted,{wrap="word",vertical_align="top",line_height=21})
  return result(n,{surface=bg,icon=icon.root,title=title,description=body})
end)
named("comparison_card", function(parent,o,t)
  local w=size(o,"width",600)
  local h=size(o,"height",250)
  local n=root(parent,o,w,h)
  local left=rect(n,0,0,w,h,t.surface,t.radius)
  local right=n:path{data=rightRoundedPath(w/2,h,t.radius),x=w/2,
    fill=t.surface_alt}
  local before=text(n,o.before_title or "Before",20,16,w/2-40,40,t,23)
  local after=text(n,o.after_title or "After",w/2+20,16,w/2-40,40,t,23,t.accent)
  local beforeBody=text(n,o.before or "",20,64,w/2-40,h-80,t,17,t.muted,{wrap="word"})
  local afterBody=text(n,o.after or "",w/2+20,64,w/2-40,h-80,t,17,t.foreground,{wrap="word"})
  return result(n,{left=left,right=right,before=before,after=after,
    before_body=beforeBody,after_body=afterBody})
end)
named("chapter_card", function(parent,o,t)
  local w=size(o,"width",800)
  local h=size(o,"height",320)
  local n=root(parent,o,w,h)
  local bg=rect(n,0,0,w,h,t.background,t.radius)
  local number=text(n,o.number or "01",32,34,150,64,t,48,t.accent)
  local title=text(n,o.title or "The story continues",32,118,w-64,100,t,48,
    t.foreground,{font_weight=700,wrap="word"})
  return result(n,{surface=bg,number=number,title=title})
end)
named("end_card", function(parent,o,t)
  local w=size(o,"width",960)
  local h=size(o,"height",540)
  local n=root(parent,o,w,h)
  local bg=rect(n,0,0,w,h,t.background)
  local title=text(n,o.title or o.logo or "Your product",60,h*.23,w-120,86,t,60,
    t.foreground,{text_align="center",font_weight=700})
  local subtitle=text(n,o.subtitle or "",60,h*.47,w-120,62,t,25,t.muted,
    {text_align="center",wrap="word"})
  local link=text(n,o.link or "",60,h*.76,w-120,40,t,20,t.accent,{text_align="center"})
  local parts={surface=bg,title=title,subtitle=subtitle,link=link}
  if o.qr then parts.qr=B.qr_code(n,{x=w-138,y=h-138,width=106,value=o.qr},t) end
  return result(n,parts)
end)

local function milestoneNode(parent,item,x,cy,d,labelY,t)
  local n=parent:group{x=x-d/2,y=cy-d/2,width=d,height=d}
  local ellipse=n:ellipse{x=0,y=0,width=d,height=d}
  local square=rect(n,0,0,d,d,"#00000000",0)
  local rounded=rect(n,0,0,d,d,"#00000000",d*.22)
  local diamond=n:path{data=""}
  local content=text(n,"",0,0,d,d,t,d*.56,t.background,
    {text_align="center",font_weight=700})
  local custom
  if type(item.content)=="function" then
    custom=n:group{width=d,height=d}
    item.content(custom)
  end
  local label=text(parent,item.label or "",x-65,labelY,130,35,t,13,
    t.foreground,{text_align="center"})
  return {root=n,dot=ellipse,ellipse=ellipse,square=square,rounded=rounded,
    diamond=diamond,content=content,custom=custom,label=label,base_size=d}
end
local function paintMilestone(part,item,x,cy,d,color,t)
  local shape=item.shape or "circle"
  assert(shape=="circle" or shape=="square" or shape=="rounded" or
    shape=="diamond","unknown milestone shape")
  part.root:set{x=x-d/2,y=cy-d/2,width=d,height=d}
  local fill=item.outlined and "#00000000" or (item.fill or color)
  local stroke=item.border_color or color
  local thickness=item.outlined and size(item,"border_width",2) or 0
  for name,node in pairs({circle=part.ellipse,square=part.square,
    rounded=part.rounded,diamond=part.diamond}) do
    node:show(name==shape)
    node:set{fill=fill,stroke=stroke,stroke_width=thickness,
      width=d,height=d}
  end
  part.rounded:set{radius=d*.22}
  part.diamond:set{data=("M %g 0 L %g %g L %g %g L 0 %g Z")
    :format(d/2,d,d/2,d/2,d,d/2)}
  part.content:set{width=d,height=d,font_size=d*.56,
    text=type(item.content)=="string" and item.content or
      (item.icon=="check" and "✓" or item.icon=="close" and "×" or ""),
    color=item.content_color or (item.outlined and color or t.background)}
  if part.custom then
    part.custom:show(type(item.content)=="function")
    part.custom:set{scale_x=d/part.base_size,scale_y=d/part.base_size}
  end
  part.label:set{text=tostring(item.label or "")}
end
local function milestonePath(parent,items,o,t,kind)
  local w=size(o,"width",kind=="timeline" and 620 or 700)
  local h=size(o,"height",kind=="timeline" and 110 or 100)
  local n=root(parent,o,w,h)
  local cy=kind=="timeline" and h*.55 or 30
  local parts={edges={},incoming={}}
  local names=kind=="timeline" and "events" or "steps"
  parts[names]={}
  local positions,sizes,current={},{},{}
  for i,entry in ipairs(items) do
    local item=type(entry)=="table" and entry or {label=entry}
    local p=kind=="timeline" and finite(item.at,"event at",
      (i-1)/math.max(1,#items-1)) or (i-1)/math.max(1,#items-1)
    assert(p>=0 and p<=1,"milestone position must be between zero and one")
    positions[i]=(kind=="timeline" and 16 or 30)+
      (kind=="timeline" and w-32 or w-60)*p
    sizes[i]=size(item,"size",kind=="timeline" and 14 or 22)
    current[i]=item
  end
  for i=2,#items do
    local first=positions[i-1]+sizes[i-1]/2+3
    local last=positions[i]-sizes[i]/2-3
    if last>first then
      local edge=line(n,first,cy,last,cy,o.line_color or t.border,size(o,"line_width",3))
      parts.edges[#parts.edges+1]=edge;parts.incoming[i]=edge
    end
  end
  if kind=="timeline" and #items>0 then
    local before=positions[1]-sizes[1]/2-3
    local after=positions[#items]+sizes[#items]/2+3
    if before>16 then parts.edges[#parts.edges+1]=line(n,16,cy,before,cy,t.border,3) end
    if after<w-16 then parts.edges[#parts.edges+1]=line(n,after,cy,w-16,cy,t.border,3) end
  end
  for i,item in ipairs(current) do
    local part=milestoneNode(n,item,positions[i],cy,sizes[i],
      kind=="timeline" and 8 or 51,t)
    parts[names][i]=part
    paintMilestone(part,item,positions[i],cy,sizes[i],
      item.color or semanticColor(item.state,t),t)
  end
  local c=result(n,parts)
  function c:set_state(state)
    state=options(state)
    local all=state.items or state[names]
    if all then
      assert(#all==#items,"milestone count cannot change")
      for i,entry in ipairs(all) do current[i]=type(entry)=="table" and entry or
        {label=entry} end
    elseif state.index then
      local index=finite(state.index,"milestone index")
      assert(index>=1 and index<=#items and index%1==0,
        "milestone index is out of range")
      current[index]=options(state.item)
    end
    for i,item in ipairs(current) do
      local d=size(item,"size",sizes[i])
      paintMilestone(parts[names][i],item,positions[i],cy,d,
        item.color or semanticColor(item.state,t),t)
    end
    return self
  end
  local tracks,baseline,owner={},{},nil
  local function milestoneState(index,item)
    return {item=item,size=size(item,"size",sizes[index]),
      color=item.color or semanticColor(item.state,t)}
  end
  local function sampleMilestone(index,time)
    local value=baseline[index]
    for _,track in ipairs(tracks[index] or {}) do
      if time<track.at then break end
      local p=transition({time=time},track.at,track.duration,track.easing)
      value={item=p<.5 and track.from.item or track.to.item,
        size=track.from.size+(track.to.size-track.from.size)*p,
        color=mixColor(track.from.color,track.to.color,p)}
    end
    return value
  end
  function c:animate_to(stage,timing)
    timing=options(timing)
    stage=parentNode(stage)
    assert(owner==nil or owner==stage,"milestone animations must share a stage")
    local at=finite(timing.at,"milestone at",0)
    local duration=size(timing,"duration",.25)
    local updates={}
    local all=timing.items or timing[names]
    if all then
      all=entries(all,"milestone items")
      assert(#all==#items,"milestone count cannot change")
      for i,entry in ipairs(all) do updates[i]=type(entry)=="table" and entry or
        {label=entry} end
    else
      local index=finite(timing.index,"milestone index")
      assert(index>=1 and index<=#items and index%1==0,
        "milestone index is out of range")
      updates[index]=options(timing.item)
    end
    for index,item in pairs(updates) do
      local list=tracks[index] or {}
      assert(#list==0 or at>=list[#list].at,
        "milestone animations must be scheduled in time order")
      if not baseline[index] then baseline[index]=milestoneState(index,current[index]) end
      local from=sampleMilestone(index,at)
      local to=milestoneState(index,item)
      list[#list+1]={at=at,duration=duration,easing=timing.easing,from=from,to=to}
      tracks[index]=list;current[index]=item
    end
    if not owner then
      owner=stage
      owner:on_frame(function(ctx)
        for index in pairs(tracks) do
          local value=sampleMilestone(index,ctx.time)
          paintMilestone(parts[names][index],value.item,positions[index],cy,
            value.size,value.color,t)
        end
      end)
    end
    return self
  end
  function c:animate(stage,timing)
    timing=options(timing)
    local at=finite(timing.at,"animation at",0)
    local duration=size(timing,"duration",.4)
    local stagger=size(timing,"stagger",.7)
    local connectorDuration=size(timing,"connector_duration",.2)
    local function paint(ctx)
      for i,part in ipairs(parts[names]) do
        local begin=at+(i-1)*stagger
        local edge=parts.incoming[i]
        local draw=edge and transition(ctx,begin,connectorDuration,timing.easing) or 1
        if edge then edge:set{trim_end=draw,opacity=draw>0 and 1 or 0} end
        local alpha=transition(ctx,begin+(edge and connectorDuration or 0),duration,timing.easing)
        part.root:set{opacity=alpha};part.label:set{opacity=alpha}
      end
    end
    paint({time=-math.huge});parentNode(stage):on_frame(paint)
    return self
  end
  return c
end
named("timeline", function(parent,o,t)
  local events=entries(o.events,"timeline events")
  return milestonePath(parent,events,o,t,"timeline")
end)
named("calendar", function(parent,o,t)
  local days=entries(o.days,"calendar days")
  local events=entries(o.events,"calendar events")
  assert(#days>0,"calendar needs at least one day")
  local startHour=finite(o.start_hour,"start hour",9)
  local endHour=finite(o.end_hour,"end hour",17)
  assert(endHour>startHour,"calendar end hour must follow start hour")
  local w,h=size(o,"width",1100),size(o,"height",560)
  local gutter=size(o,"gutter_width",68)
  local titleH=o.title and size(o,"title_height",66) or 0
  local dayHeaderH=size(o,"day_header_height",88)
  local header=titleH+dayHeaderH
  local plotH=h-header-12
  assert(plotH>0,"calendar height is too small")
  local dayW=(w-gutter)/#days
  local n=root(parent,o,w,h)
  local parts={days={},events={},grid={}}
  parts.surface=rect(n,0,0,w,h,o.fill or t.surface,o.radius or t.radius,
    {stroke=t.border,stroke_width=1,gradient=o.surface_gradient})
  parts.day_highlight=rect(n,gutter,titleH,dayW,dayHeaderH+plotH,
    o.highlight_fill or "#263b49")
  if o.title then
    parts.title=text(n,o.title,24,12,w*.6,titleH-24,t,29,t.foreground,
      {font_weight=700})
    if o.date_range then
      parts.date_range=text(n,o.date_range,w*.62,12,w*.35,titleH-24,
        t,16,t.muted,{text_align="right"})
    end
    parts.grid[#parts.grid+1]=line(n,0,titleH,w,titleH,t.border,1)
  end
  local function timeLabel(hour)
    local minutes=math.floor(hour*60+.5)
    local h24=math.floor(minutes/60)
    local h12=h24%12
    if h12==0 then h12=12 end
    local minute=minutes%60
    return ("%d:%02d %s"):format(h12,minute,h24<12 and "AM" or "PM")
  end
  for i,day in ipairs(days) do
    local item=type(day)=="table" and day or {label=day}
    local x=gutter+(i-1)*dayW
    parts.days[i]={
      label=text(n,item.label or "",x+8,titleH+8,dayW-16,32,t,18,
        i==o.selected_day and t.accent or t.foreground,
        {text_align="center",font_weight=700}),
      date=text(n,item.date or "",x+8,titleH+42,dayW-16,24,t,14,
        i==o.selected_day and t.accent or t.muted,
        {text_align="center"}),
    }
    parts.grid[#parts.grid+1]=line(n,x,titleH,x,h-12,t.border,1)
  end
  parts.grid[#parts.grid+1]=line(n,w,titleH,w,h-12,t.border,1)
  parts.grid[#parts.grid+1]=line(n,0,header,w,header,t.border,1)
  for hour=math.ceil(startHour),math.floor(endHour) do
    local y=header+(hour-startHour)/(endHour-startHour)*plotH
    parts.grid[#parts.grid+1]=line(n,gutter,y,w,y,t.border,1)
    local hourText=o.compact_time_labels and
      (hour%12==0 and 12 or hour%12)..(hour<12 and " AM" or " PM") or
      timeLabel(hour)
    text(n,hourText,5,y-13,gutter-12,26,t,13,t.muted,
      {text_align="right"})
    if hour<endHour then
      local halfY=y+plotH/(endHour-startHour)/2
      parts.grid[#parts.grid+1]=n:path{
        data=("M %g %g L %g %g"):format(gutter,halfY,w,halfY),
        stroke=t.border,stroke_width=1,stroke_dash_array="4 4"}
    end
  end
  for i,event in ipairs(events) do
    assert(type(event)=="table","calendar event must be a table")
    local day=finite(event.day,"event day")
    assert(day%1==0 and day>=1 and day<=#days,
      "calendar event day is out of range")
    local begin=finite(event.start,"event start")
    local finish=finite(event.finish,"event finish")
    assert(begin>=startHour and finish<=endHour and finish>begin,
      "calendar event is outside visible hours")
    local x=gutter+(day-1)*dayW+6
    local y=header+(begin-startHour)/(endHour-startHour)*plotH+
      finite(event.top_offset,"event top offset",0)
    local ew=dayW-12
    local eh=event.height and size(event,"height",0) or
      math.max((finish-begin)/(endHour-startHour)*plotH-6,
        size(event,"min_height",size(o,"min_event_height",0)))
    assert(eh>=12,"calendar event is too short to display")
    local group=n:group{x=x,y=y,width=ew,height=eh}
    local surface=rect(group,0,0,ew,eh,event.fill or
      (event.selected and "#21454a" or t.surface_alt),9,
      {stroke=event.border_color or (event.selected and t.accent or t.border),
        stroke_width=event.selected and 2 or 1,
        gradient=event.gradient})
    if event.accent_rail then rect(group,0,0,4,eh,event.color or t.accent,2) end
    local selected=event.selected
    local titleY=selected and 14 or 10
    local timeY=selected and 42 or 35
    local detailY=selected and 82 or 59
    local subdetailY=selected and 110 or 83
    local title=text(group,event.title or "Event",13,titleY,ew-25,
      math.min(25,eh-titleY),t,event.title_size or o.event_title_size or 17,
      t.foreground,{font_weight=700})
    local times
    if eh>=timeY+17 then times=text(group,event.time_label or
      (timeLabel(begin).." – "..timeLabel(finish)),13,timeY,ew-25,19,t,
      event.time_size or o.event_time_size or 14,
      event.color or (event.selected and t.accent or t.muted)) end
    local detail
    if eh>=detailY+18 and event.detail then
      local dx=event.detail_icon and 36 or 13
      if event.detail_icon then
        B.icon(group,{x=13,y=detailY+1,width=17,height=17,
          symbol=event.detail_icon,color=t.muted},t)
      end
      detail=text(group,event.detail,dx,detailY,ew-dx-9,19,t,
        event.detail_size or o.event_detail_size or 13,t.muted)
    end
    local subdetail
    if eh>=subdetailY+18 and event.subdetail then
      local dx=event.subdetail_icon and 36 or 13
      if event.subdetail_icon then
        B.icon(group,{x=13,y=subdetailY+1,width=17,height=17,
          symbol=event.subdetail_icon,color=t.muted},t)
      end
      subdetail=text(group,event.subdetail,dx,subdetailY,ew-dx-9,19,t,
        event.detail_size or o.event_detail_size or 13,t.muted)
    end
    parts.events[i]={root=group,surface=surface,title=title,times=times,
      detail=detail,subdetail=subdetail}
  end
  local c=result(n,parts)
  function c:set_state(state)
    state=options(state)
    local selected=state.selected_day or o.selected_day
    if selected then
      assert(type(selected)=="number" and selected%1==0 and
        selected>=1 and selected<=#days,"selected calendar day is out of range")
      parts.day_highlight:set{x=gutter+(selected-1)*dayW}
      parts.day_highlight:show(true)
    else parts.day_highlight:show(false) end
    for i,part in ipairs(parts.days) do
      part.label:set{color=i==selected and t.accent or t.foreground}
      part.date:set{color=i==selected and t.accent or t.muted}
    end
    return self
  end
  c:set_state{}
  return c
end)
-- Media and social proof.
named("media_frame", function(parent,o,t)
  local w,h=size(o,"width",480),size(o,"height",270)
  local n=root(parent,o,w,h)
  local bg=rect(n,0,0,w,h,o.fill or t.shadow,o.radius or t.radius)
  local media
  if o.src then
    if o.kind=="video" then media=n:video{src=o.src,x=0,y=0,width=w,height=h}
    else media=n:image{src=o.src,x=0,y=0,width=w,height=h} end
  end
  local caption
  if o.caption then caption=text(n,o.caption,12,h-40,w-24,30,t,15) end
  return result(n,{surface=bg,media=media,caption=caption})
end)

named("avatar", function(parent,o,t)
  local d=size(o,"width",64)
  local n=root(parent,o,d,d)
  local bg=n:ellipse{x=0,y=0,width=d,height=d,fill=o.fill or t.accent}
  local photo
  if o.src then
    local mask=n:mask{x=0,y=0,width=d,height=d,shape="Ellipse"}
    photo=mask:image{x=0,y=0,width=d,height=d,src=o.src}
  end
  local initials=text(n,o.initials or "?",0,0,d,d,t,d*.4,o.color or t.background,
    {text_align="center",font_weight=700})
  initials:show(not o.src)
  return result(n,{surface=bg,photo=photo,initials=initials})
end)
named("avatar_stack", function(parent,o,t)
  local people=entries(o.people,"people")
  local d=size(o,"avatar_width",56)
  local spacing=finite(o.spacing,"avatar spacing",-d*.32)
  assert(spacing>=-d,"avatar spacing must not exceed avatar width in overlap")
  local stride=d+spacing
  local n=root(parent,o,size(o,"width",#people==0 and 0 or d+math.max(0,#people-1)*stride),d)
  local parts={avatars={}}
  for i,person in ipairs(people) do
    local initials=type(person)=="table" and (person.initials or person.name or "?") or person
    parts.avatars[i]=B.avatar(n,{x=(i-1)*stride,width=d,initials=initials,
      fill=type(person)=="table" and person.fill or nil,
      src=type(person)=="table" and person.src or nil},t)
  end
  return result(n,parts)
end)

named("image_grid", function(parent,o,t)
  local images=entries(o.images,"images")
  local columns=math.max(1,math.floor(finite(o.columns,"columns",3)))
  local cellW,cellH=size(o,"cell_width",180),size(o,"cell_height",120)
  local n=root(parent,o,columns*cellW,math.ceil(#images/columns)*cellH)
  local parts={images={}}
  for i,item in ipairs(images) do
    local x,y=((i-1)%columns)*cellW,math.floor((i-1)/columns)*cellH
    local source=type(item)=="table" and item.src or item
    if type(item)=="table" then source=item.src end
    parts.images[i]=B.media_frame(n,{x=x+4,y=y+4,width=cellW-8,height=cellH-8,
      src=source,kind=type(item)=="table" and item.kind or nil,
      caption=type(item)=="table" and item.caption or nil},t)
  end
  return result(n,parts)
end)
named("before_after", function(parent,o,t)
  local w,h=size(o,"width",600),size(o,"height",320)
  local n=root(parent,o,w,h)
  local split=math.max(0,math.min(1,finite(o.split,"split",.5)))
  local before=n:clip{x=0,y=0,width=w*split,height=h}
  local after=n:clip{x=w*split,y=0,width=w*(1-split),height=h}
  local beforeImage=o.before and before:image{x=0,y=0,width=w,height=h,src=o.before}
    or rect(before,0,0,w,h,t.surface_alt)
  local afterImage=o.after and after:image{x=-w*split,y=0,width=w,height=h,src=o.after}
    or rect(after,-w*split,0,w,h,t.surface)
  local divider=line(n,w*split,0,w*split,h,t.foreground,3)
  local beforeLabel=text(n,o.before_label or "Before",14,h-38,120,28,t,15)
  local afterLabel=text(n,o.after_label or "After",w-134,h-38,120,28,t,15,
    t.foreground,{text_align="right"})
  local c=result(n,{before=before,before_image=beforeImage,after=after,
    after_image=afterImage,divider=divider,before_label=beforeLabel,
    after_label=afterLabel})
  function c:set_state(state)
    local value=math.max(0,math.min(1,finite(options(state).split,"split",split)))
    before:set{width=w*value}
    after:set{x=w*value,width=w*(1-value)}
    afterImage:set{x=-w*value}
    divider:set{data=("M %g 0 L %g %g"):format(w*value,w*value,h)}
    return self
  end
  return c
end)
named("rating", function(parent,o,t)
  local count=math.max(1,math.floor(finite(o.count,"count",5)))
  local d=size(o,"icon_width",24)
  local n=root(parent,o,count*(d+4),d)
  local value=math.max(0,math.min(count,finite(o.value,"value",count)))
  local parts={stars={}}
  for i=1,count do
    parts.stars[i]=B.icon(n,{x=(i-1)*(d+4),width=d,height=d,
      symbol="star",color=i<=value and (o.color or t.warning) or t.border},t).root
  end
  return result(n,parts)
end)
named("testimonial_card", function(parent,o,t)
  local w,h=size(o,"width",420),size(o,"height",210)
  local n=root(parent,o,w,h)
  local bg=rect(n,0,0,w,h,t.surface,t.radius)
  local quote=text(n,o.quote or "",24,22,w-48,h-98,t,20,t.foreground,{wrap="word"})
  local author=text(n,o.author or "",24,h-65,w-48,28,t,16,t.accent)
  local role=text(n,o.role or "",24,h-38,w-48,24,t,13,t.muted)
  return result(n,{surface=bg,quote=quote,author=author,role=role})
end)



-- Diagram builders. Edges are paths, so callers can animate them as ordinary nodes.
named("diagram_node", function(parent,o,t)
  local w,h=size(o,"width",190),size(o,"height",90)
  local n=root(parent,o,w,h)
  local bg=rect(n,0,0,w,h,o.fill or t.surface,t.radius,{stroke=t.border,stroke_width=1})
  local title=text(n,o.title or o.label or "Node",12,12,w-24,34,t,19,t.foreground,
    {text_align="center",font_weight=700})
  local subtitle=text(n,o.subtitle or "",12,48,w-24,25,t,13,t.muted,
    {text_align="center"})
  return result(n,{surface=bg,title=title,subtitle=subtitle})
end)
named("connector", function(parent,o,t)
  local labelStyle=labelBackground(o,size(o,'label_padding',6))
  local x1,y1=finite(o.x1,"x1",0),finite(o.y1,"y1",0)
  local x2,y2=finite(o.x2,"x2",200),finite(o.y2,"y2",0)
  local n=root(parent,o,math.abs(x2-x1)+20,math.abs(y2-y1)+20)
  local color=o.color or t.accent
  local strokeWidth=size(o,"stroke_width",2)
  local route=o.route or "straight"
  assert(route=="straight" or route=="elbow" or route=="orthogonal" or route=="curve","unknown connector route")
  local shaft,angle
  if (route=="elbow" or route=="orthogonal") and y1~=y2 then
    local elbow=finite(o.elbow_x,"elbow x",(x1+x2)/2)
    local horizontal=x2>=x1 and 1 or -1
    assert((elbow-x1)*horizontal>0 and (x2-elbow)*horizontal>0,
      "elbow x must lie between connector endpoints")
    local vertical=y2>=y1 and 1 or -1
    local radius=math.min(size(o,"corner_radius",6),math.abs(y2-y1)/2,
      math.abs(elbow-x1)/2,math.abs(x2-elbow)/2)
    shaft=n:path{data=("M %g %g L %g %g Q %g %g %g %g "..
      "L %g %g Q %g %g %g %g L %g %g")
      :format(x1,y1,elbow-horizontal*radius,y1,
        elbow,y1,elbow,y1+vertical*radius,
        elbow,y2-vertical*radius,elbow,y2,
        elbow+horizontal*radius,y2,x2,y2),
      stroke=color,stroke_width=strokeWidth,stroke_cap="round",
      stroke_join="round"}
    angle=horizontal>0 and 0 or math.pi
  elseif route=="curve" then
    local data,head=M.geometry.connector({x=x1,y=y1},{x=x2,y=y2},{kind="curve",arrowheads="none"})
    shaft=n:path{data=data,stroke=color,stroke_width=strokeWidth,stroke_cap="round"}
    angle=math.atan(y2-y1,x2-x1)
  else
    shaft=line(n,x1,y1,x2,y2,color,strokeWidth)
    angle=math.atan(y2-y1,x2-x1)
  end
  local length=size(o,"arrow_length",8)
  local spread=.48
  local head=n:path{data=("M %g %g L %g %g L %g %g")
    :format(x2-length*math.cos(angle-spread),y2-length*math.sin(angle-spread),
      x2,y2,x2-length*math.cos(angle+spread),y2-length*math.sin(angle+spread)),
    stroke=color,stroke_width=strokeWidth,stroke_cap="round",stroke_join="round"}
  head:show(o.arrow_style~="none")
  local label
  if o.label and tostring(o.label)~="" then
    local px=size(o,"font_size",13)
    local bounds=M.text.measure_text(tostring(o.label),{width=100000,font_size=px,font_family=t.font_family,wrap="none"})
    local lw,lh=bounds.width,math.max(px*1.25,bounds.height)
    local gap,cx,cy=M.geometry._path_label_gap(shaft.props.data,lw,lh,size(o,"label_padding",6))
    shaft:set{data=gap}
    label=text(n,o.label,cx-lw/2,cy-lh/2-2,lw,lh,t,px,
      o.label_color or t.foreground,{text_align="center"})
    label:set(labelStyle)
  end
  return result(n,{shaft=shaft,arrow=head,label=label})
end)
named("flow_diagram", function(parent,o,t)
  local items=entries(o.nodes,"flow nodes")
  local gap=finite(o.gap,"gap",56)
  local nw,nh=size(o,"node_width",170),size(o,"node_height",82)
  local w=#items*nw+math.max(0,#items-1)*gap
  local n=root(parent,o,w,nh)
  local parts={nodes={},edges={},connectors={}}
  for i=2,#items do
    local x=(i-1)*(nw+gap)
    local connector=B.connector(n,{x1=x-gap,y1=nh/2,x2=x-2,y2=nh/2,
      arrow_length=7},t)
    parts.edges[i-1]=connector.root
    parts.connectors[i-1]=connector
  end
  for i,item in ipairs(items) do
    local x=(i-1)*(nw+gap)
    parts.nodes[i]=B.diagram_node(n,{x=x,width=nw,height=nh,
      title=item.title or item.label or item,subtitle=item.subtitle},t)
  end
  return result(n,parts)
end)
named("tree_diagram", function(parent,o,t)
  local items=entries(o.nodes,"tree nodes")
  local nw,nh=size(o,"node_width",160),size(o,"node_height",70)
  local row=finite(o.row_gap,"row_gap",30)
  local n=root(parent,o,size(o,"width",700),#items*(nh+row))
  assert(o.animate==nil or type(o.animate)=="boolean","tree animate must be boolean")
  local parts={nodes={},edges={},connectors={},incoming={}}
  local levels={}
  for i,item in ipairs(items) do
    local depth=finite(item.depth,"depth",0)
    local x=depth*(nw+50)
    local y=(i-1)*(nh+row)
    local parentIndex=item.parent
    if parentIndex then
      assert(type(parentIndex)=="number" and parentIndex>=1 and parentIndex<i and parentIndex%1==0,
        "tree parent must refer to an earlier node")
      levels[i]=levels[parentIndex]+1
      local previous=items[parentIndex]
      local parentX=finite(previous.depth,"depth",0)*(nw+50)
      local parentY=(parentIndex-1)*(nh+row)
      local spec
      if x-parentX-nw>=24 then
        spec={x1=parentX+nw,y1=parentY+nh/2,
          x2=x-2,y2=y+nh/2,route="elbow",
          elbow_x=(parentX+nw+x)/2,arrow_length=7}
      else
        spec={x1=parentX+nw/2,y1=parentY+nh,
          x2=x+nw/2,y2=y-2,arrow_length=7}
      end
      local connector=B.connector(n,spec,t)
      parts.edges[#parts.edges+1]=connector.root
      parts.connectors[#parts.connectors+1]=connector
      parts.incoming[i]=connector
    else
      levels[i]=0
    end
  end
  for i,item in ipairs(items) do
    local x=finite(item.depth,"depth",0)*(nw+50)
    local y=(i-1)*(nh+row)
    parts.nodes[i]=B.diagram_node(n,{x=x,y=y,width=nw,height=nh,
      title=item.title or item.label or item,subtitle=item.subtitle},t)
  end
  local c=result(n,parts)
  local animation,owner
  local function paint(ctx)
    for i,node in ipairs(parts.nodes) do
      local edge=parts.incoming[i]
      local draw,alpha=1,1
      if animation then
        local level=levels[i]
        local begin=animation.at
        if level>0 then
          begin=begin+animation.duration+animation.gap+
            (level-1)*(animation.connector+animation.duration+animation.gap)
        end
        draw=edge and transition(ctx,begin,animation.connector,animation.easing) or 1
        alpha=transition(ctx,begin+(edge and animation.connector or 0),
          animation.duration,animation.easing)
      end
      if edge then
        edge.root:set{opacity=draw>0 and 1 or 0}
        edge.parts.shaft:set{trim_end=draw}
        edge.parts.arrow:set{opacity=draw>=1 and 1 or 0}
      end
      node.root:set{opacity=alpha}
    end
  end
  function c:animate(stage,timing)
    timing=options(timing)
    assert(timing.animate==nil or type(timing.animate)=="boolean",
      "tree animate must be boolean")
    if o.animate==false or timing.animate==false then
      animation=nil;paint({time=0});return self
    end
    stage=parentNode(stage)
    assert(owner==nil or owner==stage,"tree animations must share a stage")
    animation={at=finite(timing.at,"animation at",0),
      duration=size(timing,"duration",.4),
      gap=size(timing,"level_gap",0),
      connector=size(timing,"connector_duration",.2),easing=timing.easing}
    paint({time=-math.huge})
    if not owner then owner=stage;owner:on_frame(paint) end
    return self
  end
  return c
end)
local function executionValue(value)
  if value==nil then return "" end
  return type(value)=="table" and M.data.to_json(value) or tostring(value)
end
local function executionValueTag(parent,value,cx,y,w,t)
  local n=parent:group{x=cx-w/2,y=y,width=w,height=28}
  local surface=rect(n,0,0,w,28,t.surface_alt,13,
    {stroke=t.border,stroke_width=1})
  local label=text(n,executionValue(value),7,0,w-14,28,t,13,t.foreground,
    {font_family=t.mono_family,text_align="center"})
  local hasValue=value~=nil and executionValue(value)~=""
  n:show(hasValue)
  return {root=n,surface=surface,label=label,has_value=hasValue}
end
local function executionSelection(parts,o,t)
  local active=finite(o.active,"active step",1)
  local edgeIndex=finite(o.edge,"active edge",0)
  assert(active>=0 and active<=#parts.nodes and active%1==0,
    "active step is out of range")
  assert(edgeIndex>=0 and edgeIndex<=#parts.edges and edgeIndex%1==0,
    "active edge is out of range")
  for i,node in ipairs(parts.nodes) do
    local selected=i==active
    node.surface:set{stroke=selected and t.accent or t.border,
      stroke_width=selected and 2 or 1,
      fill=selected and mixColor(t.surface,t.accent,.08) or t.surface}
  end
  for i,edge in ipairs(parts.edges) do
    local color=i==edgeIndex and t.accent or t.border
    edge.shaft:set{stroke=color}
    edge.arrow:set{stroke=color}
  end
end
local function executionArrayChips(parent,items,x1,x2,y,t)
  local count=#items
  if count==0 or count>6 then return nil end
  local width=math.min(32,math.floor((x2-x1-12-(count-1)*4)/count))
  if width<18 then return nil end
  local gap=4
  local total=count*width+(count-1)*gap
  local start=(x1+x2-total)/2
  local chips={}
  for i,item in ipairs(items) do
    local n=parent:group{x=start+(i-1)*(width+gap),y=y-14,
      width=width,height=28}
    local surface=rect(n,0,0,width,28,t.surface_alt,7,
      {stroke=t.border,stroke_width=1})
    local label=text(n,executionValue(item),2,0,width-4,28,t,12,t.foreground,
      {font_family=t.mono_family,text_align="center"})
    chips[i]={root=n,surface=surface,label=label}
  end
  return chips
end


named("step_path", function(parent,o,t)
  local steps=entries(o.steps,"steps")
  return milestonePath(parent,steps,o,t,"step_path")
end)


require("layercake.data_components")(M,{named=named,builders=B,finite=finite,size=size,
  rect=rect,text=text,line=line,arc=arcPath,sector=ringSectorPath,label_background=labelBackground})
require("layercake.symbol_components")(M,{named=named,finite=finite,size=size,rect=rect,root=root})
require("layercake.hierarchy_components")(M,{named=named,builders=B,finite=finite,size=size,
  rect=rect,text=text,root=root,ease=ease})
local diagramHelpers=require("layercake.diagram_helpers")(M,{finite=finite,size=size,root=root,rect=rect,ease=ease,mixColor=mixColor,label_background=labelBackground})
local diagramHooks={named=named,finite=finite,size=size,rect=rect,ease=ease}
for _,module in ipairs{'mind_map','tournament_bracket','database_schema','dependency_graph','decision_tree','fishbone'} do
  require('layercake.'..module..'_components')(M,diagramHelpers,diagramHooks)
end
require('layercake.radar_text_components')(M,{named=named})
require('layercake.orbit_rings_components')(M,{named=named})
require('layercake.glint_text_components')(M,{named=named})
require('layercake.mirror_title_components')(M,{named=named})
require('layercake.outline_tunnel_components')(M,{named=named})
require('layercake.lyric_components')(M,{named=named,finite=finite})
require('layercake.editorial_type_components')(M,{named=named,finite=finite})
require('layercake.rhythm_type_components')(M,{named=named,finite=finite})
require('layercake.night_type_components')(M,{named=named,finite=finite})
require('layercake.night_optics_components')(M,{named=named,finite=finite})
require('layercake.trace_title_components')(M,{named=named,finite=finite})
require('layercake.type_shuttle_components')(M,{named=named,finite=finite})
M.components=C
end
