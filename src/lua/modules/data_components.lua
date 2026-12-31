
return function(M,H)
local R=require('layercake.state')
local named,B=H.named,H.builders
local finite,size,rect,text,line=H.finite,H.size,H.rect,H.text,H.line
local sector=H.sector
local function root(parent,o,w,h)
  if parent.root then parent=parent.root end
  return parent:group{x=o.x or 0,y=o.y or 0,width=w,height=h,opacity=o.opacity,name=o.name}
end
local function clamp(v) return math.max(0,math.min(1,v)) end
local function integer(v,label,default,limit)
  v=finite(v,label,default)
  assert(v%1==0 and v>=1 and v<=(limit or 512),label..' is out of range')
  return v
end
local function array(v,label)
  assert(type(v)=='table',label..' must be an array')
  return v
end
local function format(v,o)
  if type(v)=='string' then return v end
  v=finite(v,'display value',0)
  if o.format then
    assert(type(o.format)=='function','format must be a function')
    return tostring(o.format(v))
  end
  local f={}
  for _,k in ipairs{'decimals','grouping','group_separator','decimal_separator','prefix','suffix','percent'} do
    f[k]=o[k]
  end
  for k,value in pairs(o.number_format or {}) do f[k]=value end
  return M.text.format_number(v,f)
end
local function label(parent,value,x,y,w,h,t,px,color,o)
  return text(parent,value,x,y,w,h,t,px,color,{text_align=o and o.text_align or 'left',
    font_family=o and o.font_family or t.font_family,font_weight=o and o.font_weight or 500})
end
-- A single pure view is shared by every property binding. The memo is only the
-- latest sample, invalidated by setters; it is never a playback checkpoint.
local function component(node,parts,o,compute)
  local source=R.copy(o)
  local revision,lastRevision,lastTime,lastGlobal,lastDuration,lastFps,lastSetup,lastView=0
  local function sample(ctx)
    local setup=ctx.state_owner and ctx.state_owner.videoSetup or false
    if ctx.time~=lastTime or ctx.global_time~=lastGlobal or ctx.duration~=lastDuration or
      ctx.fps~=lastFps or setup~=lastSetup or revision~=lastRevision then
      local function atTime(time)
        local shifted={};for k,v in pairs(ctx) do shifted[k]=v end
        shifted.time=time;shifted.frame=time*(ctx.fps or 60)
        shifted.global_time=(ctx.global_time or ctx.time or 0)+(time-(ctx.time or 0))
        return R.with_context(shifted,function() return R.resolve(source) end)
      end
      lastView=compute(R.resolve(source),ctx,atTime)
      lastTime,lastGlobal,lastDuration,lastFps,lastSetup,lastRevision=
        ctx.time,ctx.global_time,ctx.duration,ctx.fps,setup,revision
    end
    return lastView
  end
  local c={root=node,parts=parts}
  function c:set_state(patch)
    assert(type(patch)=='table' and not R.is(patch),'component state must be a property table')
    local old=source
    source=R.copy(source)
    for k,v in pairs(patch) do source[k]=R.copy(v) end
    revision=revision+1
    local ok,err=pcall(function() M.state.derived(sample):get() end)
    if not ok then source=old;revision=revision+1;error(err,0) end
    return self
  end
  local function bind(n,fn)
    local lastView,properties
    local function view(ctx)
      local current=sample(ctx)
      if current~=lastView then properties=fn(current);lastView=current end
      return properties
    end
    local keys=M.state.derived(view):get()
    local attributes={}
    for k in pairs(keys) do
      attributes[k]=M.state.derived(function(ctx) return view(ctx)[k] end)
    end
    n:set(attributes)
  end
  return c,bind,sample
end
local function range(o,defaultMax)
  local lo,hi=finite(o.min,'min',0),finite(o.max,'max',defaultMax or 100)
  assert(hi>lo,'max must exceed min')
  local value=finite(o.value,'value',o.progress~=nil and lo+finite(o.progress,'progress')*(hi-lo) or lo)
  return value,lo,hi,clamp((value-lo)/(hi-lo))
end
local function itemRecords(values,label)
  local out,seen={},{}
  for i,v in ipairs(array(values,label)) do
    local a=type(v)=='table' and v or {value=v}
    local id=a.id or tostring(i)
    assert((type(id)=='string' or type(id)=='number') and not seen[id],label..' IDs must be unique')
    seen[id]=true
    local value=finite(a.value,label..' value',0)
    out[i]={id=id,value=value,label=tostring(a.label or id),color=a.color or a.fill,
      radius=a.radius,opacity=a.opacity,avatar=a.avatar}
  end
  return out
end
local function ids(items)
  local keys={};for i,v in ipairs(items) do keys[i]=v.id end;return keys
end
local function indexById(items,keys,label)
  local known={};for _,id in ipairs(keys) do known[id]=true end
  local out={};for i,a in ipairs(items) do
    assert(known[a.id],label..' has an undeclared ID: '..tostring(a.id))
    out[a.id]={item=a,index=i}
  end
  return out
end
local function palette(o,t)
  return o.colors or (o.style=='vibrant' and {t.accent,t.info,t.warning,t.success,t.error}) or {t.accent,t.info,t.warning,t.success,t.error}
end
local function colorMix(a,b,p)
  assert(type(a)=='string' and a:match('^#%x%x%x%x%x%x$') and type(b)=='string' and b:match('^#%x%x%x%x%x%x$'),
    'continuous heatmap colors must be #RRGGBB')
  local out={}
  for i=2,6,2 do local av,bv=tonumber(a:sub(i,i+1),16),tonumber(b:sub(i,i+1),16)
    out[#out+1]=math.floor(av+(bv-av)*p+.5) end
  return ('#%02x%02x%02x'):format(table.unpack(out))
end

named('number_display',function(parent,o,t)
  local w,h=size(o,'width',280),size(o,'height',64)
  local n=root(parent,o,w,h)
  local px=size(o,'font_size',42)
  local value=label(n,'',0,0,w,h,t,px,o.color or t.foreground,o)
  local rolling=o.style=='rolling'
  assert(o.style==nil or o.style=='count' or rolling,'number style must be count or rolling')
  local parts={value=value,digits={}}
  local slots=integer(o.max_characters,'max_characters',32,128)
  local digitW=size(o,'digit_width',px*.63)
  if rolling then
    value:set{opacity=0}
    local clip=n:clip{width=w,height=h};parts.clip=clip
    for i=1,slots do
      local slot=clip:clip{width=digitW,height=h}
      parts.digits[i]={root=slot,current=label(slot,'',0,0,digitW,h,t,px,o.color or t.foreground,
        {font_family=o.font_family or t.mono_family,text_align='center',font_weight=o.font_weight}),
        next=label(slot,'',0,h,digitW,h,t,px,o.color or t.foreground,
        {font_family=o.font_family or t.mono_family,text_align='center',font_weight=o.font_weight})}
    end
  end
  local c,bind=component(n,parts,o,function(s)
    local v=finite(s.value,'number value',0)
    if rolling then assert(not s.format,'rolling digits use number_format instead of a custom format callback') end
    local nf=R.copy(s);for k,vv in pairs(s.number_format or {}) do nf[k]=vv end
    local formatted=format(v,s)
    local minimum=finite(s.min_digits,'min_digits',1)
    assert(minimum%1==0 and minimum>=1 and minimum<=32,'min_digits must be 1 to 32')
    local numeric=M.text.format_number(math.abs(v),{decimals=nf.decimals or 0,grouping=false,percent=nf.percent,suffix=''})
    local integerPart=numeric:match('^%d+') or ''
    local prefix=nf.prefix or ''
    local suffix=nf.suffix or (nf.percent and '%' or '')
    if #integerPart<minimum then
      local body=formatted:sub(#prefix+1,#formatted-#suffix)
      body=body:gsub('%d',string.rep('0',minimum-#integerPart)..'%0',1)
      formatted=prefix..body..suffix
    end
    local chars={};for _,cp in utf8.codes(formatted) do chars[#chars+1]=utf8.char(cp) end
    if rolling then assert(#chars<=slots,'number display exceeds max_characters') end
    local first,last=(utf8.len(prefix) or 0)+1,#chars-(utf8.len(suffix) or 0)
    local digitsBefore=0
    for i,ch in ipairs(chars) do if i>=first and i<=last and ch:match('%d') then digitsBefore=digitsBefore+1 end end
    local decimals=finite(nf.decimals,'decimals',0)
    local scaled=math.abs(v)*(nf.percent and 100 or 1)*10^decimals
    if rolling then assert(scaled<1e15,'rolling number exceeds reliable digit precision') end
    local offset=(s.text_align=='right' and w-#chars*digitW or s.text_align=='center' and (w-#chars*digitW)/2 or 0)
    local cells={}
    local remaining=digitsBefore
    for i,ch in ipairs(chars) do
      local fraction,nextChar=0,ch
      if i>=first and i<=last and ch:match('%d') then
        remaining=remaining-1
        local power=10^remaining
        local digit=math.floor(scaled/power)%10
        fraction=remaining==0 and scaled%1 or math.max(0,scaled%power-(power-1))
        ch=tostring(digit);nextChar=tostring((digit+1)%10)
      end
      cells[i]={x=offset+(i-1)*digitW,current=ch,next=nextChar,y=-fraction*h}
    end
    return {text=formatted,cells=cells}
  end)
  bind(value,function(v) return {text=v.text} end)
  if rolling then for i,part in ipairs(parts.digits) do
    bind(part.root,function(v) return {x=v.cells[i] and v.cells[i].x or 0,opacity=v.cells[i] and 1 or 0} end)
    bind(part.current,function(v) return {text=v.cells[i] and v.cells[i].current or '',y=(v.cells[i] and v.cells[i].y or 0)+2} end)
    bind(part.next,function(v) return {text=v.cells[i] and v.cells[i].next or '',y=(v.cells[i] and v.cells[i].y or 0)+h+2} end)
  end end
  return c
end)

local function meter(parent,o,t,kind)
  local circular=kind=='ring' or kind=='gauge'
  local vertical=o.orientation=='vertical'
  assert(o.orientation==nil or o.orientation=='horizontal' or vertical,'unknown meter orientation')
  local showLabel=o.show_label==true or o.label~=nil or kind=='gauge' and o.show_label~=false
  local w=size(o,'width',circular and (kind=='gauge' and 180 or 68) or (vertical and 64 or 300))
  local h=size(o,'height',circular and (kind=='gauge' and w*.7 or w) or (vertical and 240 or showLabel and 44 or 12))
  local n=root(parent,o,w,h)
  local thickness=size(o,'thickness',circular and (kind=='gauge' and math.max(8,w*.065) or 6) or (vertical and 14 or h))
  local labelH=showLabel and size(o,'label_height',28) or 0
  local barW,barH=vertical and math.min(thickness,w) or w,vertical and h-labelH or math.max(0,h-labelH)
  local radius=circular and math.max(0,w/2-thickness/2-1) or size(o,'radius',math.min(barW,barH)/2)
  local cx,cy=w/2,kind=='gauge' and h*.78 or h/2
  if kind=='gauge' then radius=w*.39 end
  local start,sweep=kind=='gauge' and math.pi or -math.pi/2,kind=='gauge' and math.pi or math.pi*2
  local parts={bands={}}
  if circular then
    parts.track=n:path{data=sector(cx,cy,radius+thickness/2,math.max(0,radius-thickness/2),start,sweep,128),fill=o.track_color or t.border}
  else
    parts.track=rect(n,0,0,barW,barH,o.track_color or t.surface_alt,radius)
  end
  local initialBands=R.resolve(o.bands or {})
  local bandParent=n
  if not circular and #initialBands>0 then
    parts.band_clip=n:mask{width=barW,height=barH,shape='Rectangle',radius=radius}
    bandParent=parts.band_clip
  end
  for i in ipairs(initialBands) do
    parts.bands[i]=circular and n:path{} or rect(bandParent,0,0,0,0,t.muted,0)
  end
  -- Create the active geometry once, above every background band.
  if circular then parts.active=n:path{};parts.segments={parts.active}
  else parts.fill=rect(n,0,0,0,0,o.fill or t.accent,radius) end
  if circular then
    parts.caps={}
    for i=1,2 do parts.caps[i]=n:ellipse{width=thickness,height=thickness} end
  end
  parts.target=n:path{stroke=o.target_color or t.foreground,stroke_width=2}
  if showLabel then
    parts.value=label(n,'',circular and w*.15 or 0,circular and (kind=='gauge' and h*.48 or h*.3) or h-labelH,
      circular and w*.7 or w,circular and h*.4 or labelH,t,o.font_size or (kind=='gauge' and 28 or 16),o.text_color or t.foreground,
      {text_align=circular and 'center' or o.text_align})
  end
  local defaultMax=(o.value~=nil or o.min~=nil or o.max~=nil or kind=='target') and 100 or 1
  local c,bind=component(n,parts,o,function(s)
    local value,lo,hi,p=range(s,defaultMax)
    local target=s.target and clamp((finite(s.target,'target')-lo)/(hi-lo))
    local color=s.fill or s.color or t.accent
    for _,threshold in ipairs(s.thresholds or {}) do
      if value>=finite(threshold.at,'threshold at') then color=threshold.color or color end
    end
    local bands={};assert(#(s.bands or {})==#parts.bands,'meter band topology cannot change')
    for i,b in ipairs(s.bands or {}) do bands[i]={a=clamp((finite(b.from,'band from',lo)-lo)/(hi-lo)),
      b=clamp((finite(b.to,'band to',hi)-lo)/(hi-lo)),color=b.color or t.muted} end
    return {p=p,target=target,color=color,bands=bands,label=s.label~=nil and tostring(s.label) or format(value,s)}
  end)
  if circular then
    bind(parts.active,function(v) return {data=v.p==0 and '' or sector(cx,cy,radius+thickness/2,math.max(0,radius-thickness/2),start,sweep*v.p,math.max(3,math.ceil(128*v.p))),fill=v.color} end)
    for i,cap in ipairs(parts.caps) do bind(cap,function(v)
      local angle=start+(i==2 and sweep*v.p or 0)
      return {x=cx+math.cos(angle)*radius-thickness/2,y=cy+math.sin(angle)*radius-thickness/2,fill=v.color,opacity=v.p>0 and (v.p<1 or kind=='gauge') and 1 or 0}
    end) end
    bind(parts.target,function(v)
      local a=start+sweep*(v.target or 0);local r1,r2=radius-thickness,radius+thickness
      return {opacity=v.target and 1 or 0,data=('M %g %g L %g %g'):format(cx+math.cos(a)*r1,cy+math.sin(a)*r1,cx+math.cos(a)*r2,cy+math.sin(a)*r2)} end)
  else
    bind(parts.fill,function(v) return {x=0,y=vertical and barH*(1-v.p) or 0,width=vertical and barW or barW*v.p,height=vertical and barH*v.p or barH,fill=v.color} end)
    bind(parts.target,function(v)
      local p=v.target or 0
      return {opacity=v.target and 1 or 0,data=vertical and ('M 0 %g L %g %g'):format(barH*(1-p),barW,barH*(1-p)) or
        ('M %g 0 L %g %g'):format(barW*p,barW*p,barH)} end)
  end
  for i,part in ipairs(parts.bands) do bind(part,function(v)
    local b=v.bands[i];assert(b.b>=b.a,'band to must be at least band from')
    if circular then return {data=sector(cx,cy,radius+thickness/2,math.max(0,radius-thickness/2),start+sweep*b.a,sweep*(b.b-b.a),64),fill=b.color} end
    return {x=vertical and 0 or barW*b.a,y=vertical and barH*(1-b.b) or 0,
      width=vertical and barW or barW*(b.b-b.a),height=vertical and barH*(b.b-b.a) or barH,fill=b.color}
  end) end
  if parts.value then bind(parts.value,function(v) return {text=v.label} end) end
  return c
end
named('target_meter',function(parent,o,t)
  assert(o.shape==nil or o.shape=='bar' or o.shape=='ring' or o.shape=='gauge','unknown target meter shape')
  return meter(parent,o,t,o.shape=='ring' and 'ring' or o.shape=='gauge' and 'gauge' or 'target') end)
named('progress_bar',function(parent,o,t) return meter(parent,o,t,'bar') end)
named('progress_ring',function(parent,o,t)
  local p=R.copy(o);if p.value==nil and p.progress==nil then p.progress=.65 end
  return meter(parent,p,t,'ring') end)
named('gauge',function(parent,o,t)
  local p={};for k,v in pairs(o) do p[k]=v end
  if p.progress==nil and p.value==nil then p.progress=.5 end
  if p.show_label~=false and not p.number_format and p.value==nil then p.number_format={percent=true} end
  return meter(parent,p,t,'gauge')
end)

named('proportion_bar',function(parent,o,t)
  local initial=itemRecords(R.resolve(o.values or {}),'proportions')
  local keys=ids(initial)
  local vertical=o.orientation=='vertical'
  assert(o.orientation==nil or o.orientation=='horizontal' or vertical,'unknown proportion orientation')
  local w,h=size(o,'width',vertical and 80 or 500),size(o,'height',vertical and 300 or 44)
  local n=root(parent,o,w,h);local parts={segments={},labels={}}
  local gap=size(o,'gap',2);local extent=(vertical and h or w)-gap*math.max(0,#keys-1)
  assert(extent>=0,'proportion gaps exceed its size')
  for i in ipairs(keys) do
    parts.segments[i]=rect(n,0,0,0,0,t.accent,o.radius or 4)
    parts.labels[i]=label(n,'',0,0,0,0,t,o.font_size or 15,o.text_color or t.background,{text_align='center'})
  end
  local c,bind=component(n,parts,o,function(s)
    local items=itemRecords(s.values or {},'proportions');local by=indexById(items,keys,'proportions')
    local total=0;for _,a in ipairs(items) do assert(a.value>=0,'proportion values must be non-negative');total=total+a.value end
    local out={};local position=0;local colors=palette(s,t)
    for _,a in ipairs(items) do
      local fraction=total>0 and a.value/total or 0
      local length=extent*fraction
      out[a.id]={position=position,length=length,color=a.color or colors[(by[a.id].index-1)%#colors+1],
        label=s.labels==false and '' or s.label_mode=='value' and format(a.value,s) or s.label_mode=='name' and a.label or format(fraction,{percent=true,decimals=s.decimals or 0}),opacity=total>0 and 1 or 0}
      position=position+length+gap
    end
    return out
  end)
  for i,id in ipairs(keys) do
    bind(parts.segments[i],function(v) local a=v[id];return {x=vertical and 0 or (a and a.position or 0),y=vertical and (a and a.position or 0) or 0,
      width=vertical and w or (a and a.length or 0),height=vertical and (a and a.length or 0) or h,fill=a and a.color or t.accent,opacity=a and a.opacity or 0} end)
    bind(parts.labels[i],function(v) local a=v[id];local length=a and a.length or 0;return {
      x=vertical and 0 or (a and a.position or 0),y=vertical and (a and a.position or 0) or 2,
      width=vertical and w or length,height=vertical and length or h,text=a and a.label or '',opacity=a and a.opacity>0 and length>24 and 1 or 0} end)
  end
  return c
end)

named('leaderboard',function(parent,o,t)
  local initial=itemRecords(R.resolve(o.items or {}),'leaderboard');local keys=ids(initial)
  assert(#keys<=64,'leaderboard supports at most 64 declared items')
  local w,row=size(o,'width',500),size(o,'row_height',64)
  local h=size(o,'height',math.max(row,#keys*row))
  local n=root(parent,o,w,h);local clip=n:clip{width=w,height=h}
  local parts={rows={},by_id={},clip=clip}
  for i,id in ipairs(keys) do
    local a=initial[i];local group=clip:group{width=w,height=row-6}
    local p={root=group,surface=rect(group,0,0,w,row-6,o.fill or t.surface,o.radius or 8),
      rank=label(group,'',12,0,32,row-6,t,18,t.muted),
      label=label(group,'',o.avatars and 88 or 52,0,w-210,row-6,t,18,t.foreground),
      value=label(group,'',w-150,0,136,row-6,t,20,t.foreground,{text_align='right'})}
    p.bar_clip=group:mask{width=w,height=row-6,shape='Rectangle',radius=o.radius or 8}
    p.bar=rect(p.bar_clip,0,row-10,0,4,t.accent,2)
    if o.avatars then
      p.avatar=group:ellipse{x=50,y=10,width=30,height=30,fill=t.accent}
      p.initials=label(group,a.label:sub(1,(utf8.offset(a.label,2) or (#a.label+1))-1),50,10,30,30,t,14,t.background,{text_align='center'})
      p.photo=group:image{x=50,y=10,width=30,height=30,src=type(a.avatar)=='string' and a.avatar or ''}
    end
    parts.rows[i]=p;parts.by_id[id]=p
  end
  local c,bind=component(n,parts,o,function(s,ctx,atTime)
    local items=itemRecords(s.items or {},'leaderboard');indexById(items,keys,'leaderboard')
    local sorted={table.unpack(items)}
    local ascending=s.ascending==true
    local function ahead(a,b)
      if a.value==b.value then return tostring(a.id)<tostring(b.id) end
      return ascending and a.value<b.value or not ascending and a.value>b.value
    end
    table.sort(sorted,ahead)
    local max=finite(s.max,'leaderboard max',0);local lo=0
    for _,a in ipairs(items) do max=math.max(max,a.value);lo=math.min(lo,a.value) end
    local duration=finite(s.reorder_duration,'reorder_duration',.4)
    assert(duration>=0,'reorder_duration must be non-negative')
    local snapshots={}
    local function at(time)
      if not snapshots[time] then
        local snapshot=itemRecords(atTime(time).items or {},'leaderboard')
        local by={};for _,a in ipairs(snapshot) do by[a.id]=a end
        snapshots[time]=by
      end
      return snapshots[time]
    end
    local now=ctx.time or 0
    local out={};for rank,a in ipairs(sorted) do
      local position=0
      for _,b in ipairs(sorted) do if b.id~=a.id then
        local current=ahead(b,a) and 1 or 0
        local contribution=current
        if s.animate~=false and duration>0 then
          local last=now
          -- Search backwards for the latest crossing, including a reversal.
          for step=1,8 do
            local earlier=now-duration*step/8
            local before=at(earlier)
            if before[a.id] and before[b.id] and (ahead(before[b.id],before[a.id]) and 1 or 0)~=current then
              local left,right=earlier,last
              for iteration=1,14 do
                local mid=(left+right)/2;local sample=at(mid)
                if (ahead(sample[b.id],sample[a.id]) and 1 or 0)==current then right=mid else left=mid end
              end
              local progress=clamp((now-(left+right)/2)/duration)
              progress=progress*progress*(3-2*progress)
              contribution=(1-current)+(2*current-1)*progress
              break
            end
            last=earlier
          end
        end
        position=position+contribution
      end end
      out[a.id]={y=position*row,rank=tostring(rank),label=a.label,value=format(a.value,s),
        color=a.color or t.accent,bar=clamp((a.value-lo)/math.max(1,max-lo))*w,
        avatar=type(a.avatar)=='string' and a.avatar or '',initials=a.label:sub(1,(utf8.offset(a.label,2) or (#a.label+1))-1)}
    end
    return out
  end)
  for i,id in ipairs(keys) do local p=parts.rows[i]
    bind(p.root,function(v) return {y=v[id] and v[id].y or 0,opacity=v[id] and 1 or 0} end)
    for _,k in ipairs{'rank','label','value'} do bind(p[k],function(v) return {text=v[id] and v[id][k] or ''} end) end
    bind(p.bar,function(v) return {width=v[id] and v[id].bar or 0,fill=v[id] and v[id].color or t.accent,opacity=o.bars==false and 0 or 1} end)
    if p.avatar then
      bind(p.avatar,function(v) return {fill=v[id] and v[id].color or t.accent,opacity=v[id] and v[id].avatar=='' and 1 or 0} end)
      bind(p.initials,function(v) return {text=v[id] and v[id].initials or '',opacity=v[id] and v[id].avatar=='' and 1 or 0} end)
      bind(p.photo,function(v) return {src=v[id] and v[id].avatar or '',opacity=v[id] and v[id].avatar~='' and 1 or 0} end)
    end
  end
  return c
end)

named('time_display',function(parent,o,t)
  local w,h=size(o,'width',300),size(o,'height',64)
  assert(o.mode==nil or o.mode=='elapsed' or o.mode=='countdown' or o.mode=='clock','unknown timer mode')
  local n=root(parent,o,w,h);local value=label(n,'',0,0,w,h,t,o.font_size or 42,o.color or t.foreground,
    {text_align=o.text_align,font_family=o.font_family or t.mono_family})
  local p=R.copy(o)
  if p.value==nil then
    local clock=M.state.time()
    local start=finite(p.start,'timer start',0)
    local mode=p.mode or 'elapsed'
    assert(mode=='elapsed' or mode=='countdown' or mode=='clock','unknown timer mode')
    local from=finite(p.from,'timer from',0)
    p.value=clock:map(function(now) return mode=='countdown' and from-math.max(0,now-start) or from+math.max(0,now-start) end)
  end
  local c,bind=component(n,{value=value},p,function(s)
    local seconds=finite(s.value,'timer value',0)
    local complete=s.mode=='countdown' and seconds<=0
    if s.mode=='countdown' then seconds=math.max(0,seconds) end
    if s.mode=='clock' then seconds=seconds%86400 end
    local decimals=finite(s.decimals,'timer decimals',0)
    assert(decimals%1==0 and decimals>=0 and decimals<=3,'timer decimals must be 0 to 3')
    local factor=10^decimals
    local ticks=math.floor(math.abs(seconds)*factor+1e-7)
    local whole=math.floor(ticks/factor)
    local units=s.units or (s.mode=='clock' and {'hours','minutes','seconds'} or {'minutes','seconds'})
    assert(#units>0,'timer needs units')
    local divisors={days=86400,hours=3600,minutes=60,seconds=1}
    local tokens={};local previous=math.huge
    for i,u in ipairs(units) do
      local d=assert(divisors[u],'unknown timer unit')
      assert(d<previous,'timer units must be descending');previous=d
      local v=math.floor(whole/d);whole=whole%d
      tokens[i]=(s.leading_zeros~=false or i>1) and ('%02d'):format(v) or tostring(v)
    end
    local formatted=(seconds<0 and '-' or '')..table.concat(tokens,s.separator or ':')
    if decimals>0 then formatted=formatted..(s.decimal_separator or '.')..('%0'..decimals..'d'):format(ticks%factor) end
    return {text=(s.prefix or '')..(complete and s.complete_text or formatted)..(s.suffix or ''),color=complete and (s.complete_color or t.success) or (s.color or t.foreground)}
  end)
  bind(value,function(v) return {text=v.text,color=v.color} end)
  return c
end)

named('unit_grid',function(parent,o,t)
  local columns=integer(o.columns,'columns',10,64)
  local count=integer(o.count,'count',o.rows and o.rows*columns or 20,512)
  local rows=math.ceil(count/columns)
  local unit,gap=size(o,'unit_size',28),size(o,'gap',8)
  local w,h=size(o,'width',columns*(unit+gap)-gap),size(o,'height',rows*(unit+gap)-gap)
  local n=root(parent,o,w,h);local parts={units={}}
  local function appearance(parent,color)
    if o.src then return parent:image{src=o.src,width=unit,height=unit} end
    if o.content then o.content(parent,{size=unit,color=color});return parent end
    if o.icon==nil or o.icon=='user' then
      local group=parent:group{width=unit,height=unit}
      group:ellipse{x=unit*.35,y=unit*.05,width=unit*.3,height=unit*.3,fill=color}
      group:path{data=('M %g %g Q %g %g %g %g L %g %g L %g %g L %g %g Z'):format(
        unit*.2,unit*.52,unit*.5,unit*.32,unit*.8,unit*.52,unit*.7,unit*.68,unit*.66,unit*.95,unit*.34,unit*.95),fill=color}
      return group
    end
    return B.icon(parent,{width=unit,height=unit,symbol=o.icon,color=color},t).root
  end
  for i=1,count do
    local x,y=(i-1)%columns*(unit+gap),math.floor((i-1)/columns)*(unit+gap)
    local group=n:group{x=x,y=y,width=unit,height=unit}
    local inactive=appearance(group,o.inactive_color or t.border)
    if o.src then inactive:set{opacity=o.inactive_opacity or .2} end
    local clip=group:clip{width=unit,height=unit}
    local active=appearance(clip,o.color or t.accent)
    parts.units[i]={root=group,inactive=inactive,active=active,clip=clip}
  end
  local c,bind=component(n,parts,o,function(s)
    local value,lo,hi,p=range(s,count)
    return {units=p*count}
  end)
  for i,part in ipairs(parts.units) do bind(part.clip,function(v)
    local p=clamp(v.units-i+1)
    return {width=o.fill_direction=='vertical' and unit or unit*p,height=o.fill_direction=='vertical' and unit*p or unit}
  end) end
  return c
end)

named('heatmap',function(parent,o,t)
  local initial=array(R.resolve(o.values or {}),'heatmap values')
  local rows=integer(o.rows,'rows',math.max(1,#initial),128)
  local columns=integer(o.columns,'columns',initial[1] and #array(initial[1],'heatmap row') or 7,128)
  assert(rows*columns<=1024,'heatmap has too many cells')
  local cell,gap=size(o,'cell_size',28),size(o,'gap',5)
  local left=(o.row_labels and 76 or 0);local top=(o.column_labels and 26 or 0)
  local w,h=size(o,'width',left+columns*(cell+gap)-gap),size(o,'height',top+rows*(cell+gap)-gap)
  local n=root(parent,o,w,h);local parts={cells={},labels={},row_labels={},column_labels={}}
  local cw,ch=math.max(0,(w-left-(columns-1)*gap)/columns),math.max(0,(h-top-(rows-1)*gap)/rows)
  for r=1,rows do
    parts.cells[r]={};parts.labels[r]={}
    if o.row_labels then parts.row_labels[r]=label(n,'',0,top+(r-1)*(ch+gap),left-8,ch,t,12,t.muted) end
    for col=1,columns do
      local x,y=left+(col-1)*(cw+gap),top+(r-1)*(ch+gap)
      parts.cells[r][col]=rect(n,x,y,cw,ch,t.surface_alt,o.radius or 4)
      if o.show_values then parts.labels[r][col]=label(n,'',x,y,cw,ch,t,o.font_size or 12,o.text_color or t.foreground,{text_align='center'}) end
    end
  end
  if o.column_labels then for col=1,columns do parts.column_labels[col]=label(n,'',left+(col-1)*(cw+gap),0,cw,22,t,12,t.muted,{text_align='center'}) end end
  local c,bind=component(n,parts,o,function(s)
    local values=array(s.values or {},'heatmap values');assert(#values<=rows,'heatmap exceeds declared rows')
    local lo,hi=finite(s.min,'heatmap min',0),finite(s.max,'heatmap max',1);assert(hi>lo,'heatmap max must exceed min')
    local colors=s.colors or {t.surface_alt,t.accent};assert(#colors>=2,'heatmap needs at least two colors')
    local out={cells={},rows=s.row_labels or {},columns=s.column_labels or {}}
    for r=1,rows do
      local row=values[r] or {};array(row,'heatmap row');assert(#row<=columns,'heatmap exceeds declared columns')
      out.cells[r]={}
      for col=1,columns do
        local value=row[col];local color=s.empty_color or t.surface_alt
        if value~=nil then
          value=finite(value,'heatmap value');local p=clamp((value-lo)/(hi-lo))
          if s.thresholds then
            color=colors[1];for _,b in ipairs(s.thresholds) do if value>=finite(b.at,'heatmap threshold') then color=b.color or color end end
          else
            local scaled=p*(#colors-1);local i=math.min(#colors-1,math.floor(scaled)+1)
            color=colorMix(colors[i],colors[i+1],scaled-(i-1))
          end
        end
        out.cells[r][col]={color=color,text=value~=nil and format(value,s) or ''}
      end
    end
    return out
  end)
  for r=1,rows do
    if parts.row_labels[r] then bind(parts.row_labels[r],function(v) return {text=tostring(v.rows[r] or '')} end) end
    for col=1,columns do
      bind(parts.cells[r][col],function(v) return {fill=v.cells[r][col].color} end)
      if parts.labels[r][col] then bind(parts.labels[r][col],function(v) return {text=v.cells[r][col].text} end) end
    end
  end
  for col,part in ipairs(parts.column_labels) do bind(part,function(v) return {text=tostring(v.columns[col] or '')} end) end
  return c
end)

local function seriesRecords(s)
  local input=s.series or {{id='main',label=s.label or '',values=s.values or {},color=s.color}}
  local out,seen={},{}
  for i,a in ipairs(array(input,'chart series')) do
    local id=a.id or tostring(i);assert(not seen[id],'chart series IDs must be unique');seen[id]=true
    out[i]={id=id,label=tostring(a.label or id),color=a.color,values=itemRecords(a.values or {},'chart values')}
  end
  return out
end
local function chartGeometry(o,initial,w,h)
  local preset=o.style or 'clean'
  assert(preset=='clean' or preset=='minimal' or preset=='grid' or preset=='vibrant','unknown chart style')
  local side=o.value_axis or o.axis
  assert(side==nil or side=='left' or side=='right' or side=='both','value_axis must be left, right, or both')
  local pad=size(o,'padding',12)
  local left=(side=='left' or side=='both') and 44 or 0
  local right=(side=='right' or side=='both') and 44 or 0
  return {left=left+pad,right=w-right-pad,top=pad,bottom=h-(o.labels==false and pad or 34)-(o.legend and 30 or 0),side=side,preset=preset}
end
local function chart(parent,o,t,kind)
  local initial=seriesRecords(R.resolve(o));local seriesKeys=ids(initial)
  local itemKeys={};local known={}
  for _,s in ipairs(initial) do for _,a in ipairs(s.values) do if not known[a.id] then known[a.id]=true;itemKeys[#itemKeys+1]=a.id end end end
  local w,h=size(o,'width',500),size(o,'height',260)
  local n=root(parent,o,w,h);local g=chartGeometry(o,initial,w,h)
  assert(g.right>=g.left and g.bottom>=g.top,'chart is too small for its labels')
  local parts={bars={},labels={},series={},points={},axes={},legend={}}
  for i=0,4 do
    if g.preset=='grid' then line(n,g.left,g.top+(g.bottom-g.top)*i/4,g.right,g.top+(g.bottom-g.top)*i/4,t.border,.7) end
    for _,side in ipairs{'left','right'} do if g.side==side or g.side=='both' then
      parts.axes[#parts.axes+1]={index=i,node=label(n,'',side=='left' and 0 or w-40,g.top-10+(g.bottom-g.top)*i/4,40,20,t,o.axis_font_size or 11,t.muted,{text_align=side=='left' and 'right' or 'left'})}
    end end
  end
  parts.baseline=line(n,g.left,g.bottom,g.right,g.bottom,t.border,1)
  if g.preset=='minimal' then parts.baseline:set{opacity=0} end
  for i,id in ipairs(itemKeys) do parts.labels[i]=label(n,'',0,h-30-(o.legend and 30 or 0),40,24,t,12,t.muted,{text_align='center'}) end
  for si,sid in ipairs(seriesKeys) do
    local p={bars={},points={},values={},path=n:path{stroke_width=o.line_width or (g.preset=='vibrant' and 4 or 3),stroke_cap='round',stroke_join='round'}}
    if kind=='bar' then p.path:set{opacity=0} end
    for i,id in ipairs(itemKeys) do
      if kind=='bar' then p.bars[i]=rect(n,0,0,0,0,t.accent,o.radius or (g.preset=='vibrant' and 7 or 4))
      else p.points[i]=n:ellipse{width=8,height=8,fill=t.accent} end
      if o.show_values then p.values[i]=label(n,'',0,0,60,20,t,o.value_font_size or 12,t.foreground,{text_align='center'}) end
    end
    if o.legend then p.legend=label(n,'',g.left+(si-1)*(w-2*g.left)/math.max(1,#seriesKeys),h-28,(w-2*g.left)/math.max(1,#seriesKeys),22,t,12,t.accent);parts.legend[si]=p.legend end
    parts.series[si]=p
  end
  if parts.series[1] then parts.bars=parts.series[1].bars;parts.points=parts.series[1].points end
  local c,bind=component(n,parts,o,function(s)
    local series=seriesRecords(s);local bySeries=indexById(series,seriesKeys,'chart series')
    local order,seen={},{};local lo,hi=0,0
    for _,ser in ipairs(series) do
      indexById(ser.values,itemKeys,'chart values')
      for _,a in ipairs(ser.values) do lo=math.min(lo,a.value);hi=math.max(hi,a.value)
        if not seen[a.id] then seen[a.id]=true;order[#order+1]=a.id end end
    end
    lo=finite(s.min,'chart min',lo);hi=finite(s.max,'chart max',hi)
    if hi==lo and s.min==nil and s.max==nil then hi=lo+1 end
    assert(hi>lo,'chart max must exceed min')
    local plotW,plotH=g.right-g.left,g.bottom-g.top
    local function y(value) return g.bottom-clamp((value-lo)/(hi-lo))*plotH end
    local positions={};for i,id in ipairs(order) do positions[id]=i end
    local colors=palette(s,t);local labels={};local output={}
    local groupW=plotW/math.max(1,#order)
    local gap=finite(s.gap,'chart gap',8)
    local bw=math.max(0,(groupW-gap)/math.max(1,#series))
    for si,ser in ipairs(series) do
      local entries=indexById(ser.values,itemKeys,'chart values');local cells={};local path={}
      local color=ser.color or colors[(si-1)%#colors+1]
      for _,a in ipairs(ser.values) do
        local pos=positions[a.id]
        local x=kind=='bar' and g.left+(pos-1)*groupW+gap/2+(si-1)*bw or g.left+(pos-1)*plotW/math.max(1,#order-1)
        local yy=y(a.value);local zero=y(0)
        local custom=(s.bar_styles or {})[pos] or {}
        cells[a.id]={x=x,y=kind=='bar' and math.min(zero,yy) or yy,width=bw,height=math.abs(yy-zero),
          color=a.color or custom.fill or custom.color or color,radius=a.radius or custom.radius or s.radius or (g.preset=='vibrant' and 7 or 4),opacity=a.opacity or custom.opacity or 1,value=format(a.value,s)}
        if kind=='line' then path[#path+1]=(#path==0 and 'M %g %g' or 'L %g %g'):format(x,yy) end
        labels[a.id]={text=(s.labels or {})[pos] or a.label,x=kind=='bar' and g.left+(pos-1)*groupW or x-groupW/2,width=groupW}
      end
      output[ser.id]={cells=cells,path=table.concat(path,' '),color=color,label=ser.label}
    end
    return {series=output,labels=labels,lo=lo,hi=hi,zero=y(0)}
  end)
  for _,axis in ipairs(parts.axes) do bind(axis.node,function(v) return {text=format(v.hi-(v.hi-v.lo)*axis.index/4,{number_format=o.axis_format})} end) end
  bind(parts.baseline,function(v) return {data=('M %g %g L %g %g'):format(g.left,v.zero,g.right,v.zero)} end)
  for i,id in ipairs(itemKeys) do bind(parts.labels[i],function(v) local a=v.labels[id];return {text=a and a.text or '',x=a and a.x or 0,width=a and a.width or 0,opacity=a and o.labels~=false and 1 or 0} end) end
  for si,sid in ipairs(seriesKeys) do local p=parts.series[si]
    bind(p.path,function(v) local a=v.series[sid];return {data=a and a.path or '',stroke=a and a.color or t.accent} end)
    if p.legend then bind(p.legend,function(v) local a=v.series[sid];return {text=a and a.label or '',color=a and a.color or t.accent} end) end
    for i,id in ipairs(itemKeys) do
      local part=kind=='bar' and p.bars[i] or p.points[i]
      bind(part,function(v)
        local a=v.series[sid] and v.series[sid].cells[id]
        if kind=='bar' then return {x=a and a.x or 0,y=a and a.y or 0,width=a and a.width or 0,height=a and a.height or 0,fill=a and a.color or t.accent,radius=a and a.radius or 0,opacity=a and a.opacity or 0} end
        return {x=a and a.x-4 or 0,y=a and a.y-4 or 0,fill=a and a.color or t.accent,opacity=a and o.show_points~=false and a.opacity or 0}
      end)
      if p.values[i] then bind(p.values[i],function(v)
        local a=v.series[sid] and v.series[sid].cells[id]
        return {text=a and a.value or '',x=a and a.x+(kind=='bar' and a.width/2 or 0)-30 or 0,
          y=a and math.max(0,a.y-22) or 0,opacity=a and 1 or 0}
      end) end
    end
  end
  return c
end
named('bar_chart',function(parent,o,t) return chart(parent,o,t,'bar') end)
named('line_chart',function(parent,o,t) return chart(parent,o,t,'line') end)
named('sparkline',function(parent,o,t)
  local p=R.copy(o);p.width=p.width or 180;p.height=p.height or 56;p.style=p.style or 'minimal';p.padding=p.padding or 4;p.labels=false;p.show_points=p.show_points==true
  return chart(parent,p,t,'line')
end)

named('donut_chart',function(parent,o,t)
  local initial=itemRecords(R.resolve(o.values or {}),'donut values');local keys=ids(initial)
  local d=size(o,'width',220);local n=root(parent,o,d,d+(o.legend and 28*#keys or 0))
  local parts={segments={},legend={}}
  local thickness=size(o,'thickness',math.max(12,d*.16));local padding=size(o,'padding',2)
  local outer=math.max(0,d/2-padding);local inner=math.max(0,outer-thickness)
  parts.track=n:path{data=sector(d/2,d/2,outer,inner,-math.pi/2,2*math.pi,128),fill=o.track_color or t.surface_alt}
  for i in ipairs(keys) do
    parts.segments[i]=n:path{}
    if o.legend then parts.legend[i]=label(n,'',8,d+(i-1)*28,d-16,24,t,13,t.foreground) end
  end
  parts.center=label(n,'',d*.2,d*.35,d*.6,d*.3,t,o.font_size or 25,t.foreground,{text_align='center'})
  local c,bind=component(n,parts,o,function(s)
    local items=itemRecords(s.values or {},'donut values');indexById(items,keys,'donut values')
    local total=0;for _,a in ipairs(items) do assert(a.value>=0,'donut values must be non-negative');total=total+a.value end
    local start=-math.pi/2;local output={};local colors=palette(s,t)
    for i,a in ipairs(items) do
      local fraction=total>0 and a.value/total or 0;local sweep=fraction*2*math.pi
      output[a.id]={data=sweep>0 and sector(d/2,d/2,outer,inner,start-.002,sweep+.004,math.max(3,math.ceil(128*fraction))) or '',
        color=a.color or colors[(i-1)%#colors+1],label=a.label..'  '..(s.legend_mode=='value' and format(a.value,s) or format(fraction,{percent=true,decimals=s.decimals or 0}))}
      start=start+sweep
    end
    return {segments=output,center=s.center~=nil and tostring(s.center) or format(total,s)}
  end)
  for i,id in ipairs(keys) do
    bind(parts.segments[i],function(v) local a=v.segments[id];return {data=a and a.data or '',fill=a and a.color or t.accent} end)
    if parts.legend[i] then bind(parts.legend[i],function(v) local a=v.segments[id];return {text=a and a.label or '',color=a and a.color or t.muted} end) end
  end
  bind(parts.center,function(v) return {text=v.center} end)
  return c
end)

named('comparison_bars',function(parent,o,t)
  local initial=itemRecords(R.resolve(o.items or {}),'comparison items');local keys=ids(initial)
  local w,row=size(o,'width',500),size(o,'row_height',58)
  local n=root(parent,o,w,#keys*row);local parts={bars={},labels={}}
  for i in ipairs(keys) do
    local y=(i-1)*row
    parts.labels[i]=label(n,'',0,y,w,22,t,14,t.foreground)
    rect(n,0,y+30,w,14,o.track_color or t.surface_alt,7)
    parts.bars[i]=rect(n,0,y+30,0,14,t.accent,7)
  end
  local c,bind=component(n,parts,o,function(s)
    local items=itemRecords(s.items or {},'comparison items');indexById(items,keys,'comparison items')
    local lo,hi=finite(s.min,'comparison min',0),finite(s.max,'comparison max',1)
    assert(hi>lo,'comparison max must exceed min')
    local out={};for _,a in ipairs(items) do out[a.id]={label=a.label,width=w*clamp((a.value-lo)/(hi-lo)),color=a.color or s.color or t.accent} end
    return out
  end)
  for i,id in ipairs(keys) do
    bind(parts.labels[i],function(v) return {text=v[id] and v[id].label or ''} end)
    bind(parts.bars[i],function(v) return {width=v[id] and v[id].width or 0,fill=v[id] and v[id].color or t.accent} end)
  end
  return c
end)

local helpers={named=named,builders=B,R=R,finite=finite,size=size,rect=rect,label=label,line=line,
  root=root,component=component,array=array,integer=integer,format=format,clamp=clamp,palette=palette,indexById=indexById,arc=H.arc,label_background=H.label_background}
require('layercake.extended_components')(M,helpers)
require('layercake.advanced_components')(M,helpers)
require('layercake.timed_components')(M,helpers)
require('layercake.analytical_components')(M,helpers)
require('layercake.explainer_components')(M,helpers)
require('layercake.teaching_components')(M,helpers)
require('layercake.comparison_components')(M,helpers)
require('layercake.instrument_components')(M,helpers)
require('layercake.presentation_components')(M,helpers)
require('layercake.computing_components')(M,helpers)
require('layercake.typography_components')(M,helpers)
require('layercake.scrolling_components')(M,helpers)
require('layercake.mechanical_components')(M,helpers)
require('layercake.broadcast_components')(M,helpers)
require('layercake.stage_components')(M,helpers)
require('layercake.infographic_components')(M,helpers)
require('layercake.design_controls_components')(M,helpers)
require('layercake.kinetic_text_components')(M,helpers)
require('layercake.statistical_components')(M,helpers)
require('layercake.physical_components')(M,helpers)
require('layercake.paper_props_components')(M,helpers)
require('layercake.commerce_components')(M,helpers)
require('layercake.communication_components')(M,helpers)
require('layercake.toolkit_chart_components')(M,helpers)
require('layercake.animation_tool_components')(M,helpers)
require('layercake.graphic_element_components')(M,helpers)
require('layercake.social_components')(M,helpers)
require('layercake.story_interaction_components')(M,helpers)
require('layercake.social_format_components')(M,helpers)
require('layercake.social_discovery_components')(M,helpers)
require('layercake.creator_live_components')(M,helpers)
require('layercake.social_insight_components')(M,helpers)
require('layercake.youtube_controls_components')(M,helpers)
require('layercake.interaction_props_components')(M,helpers)
require('layercake.reveal_props_components')(M,helpers)
require('layercake.tabletop_props_components')(M,helpers)
require('layercake.simulation_props_components')(M,helpers)
require('layercake.play_object_components')(M,helpers)
require('layercake.signal_object_components')(M,helpers)
require('layercake.workshop_mechanical_components')(M,helpers)
require('layercake.workshop_flow_components')(M,helpers)
require('layercake.workshop_fuse_components')(M,helpers)
require('layercake.animated_play_components')(M,helpers)
require('layercake.instrument_props_components')(M,helpers)
local drawing=require('layercake.object_helpers')(M,helpers)
require('layercake.kitchen_objects')(M,helpers,drawing)
require('layercake.studio_objects')(M,helpers,drawing)
require('layercake.science_objects')(M,helpers,drawing)
require('layercake.kinetic_objects')(M,helpers,drawing)
require('layercake.device_objects')(M,helpers,drawing)
local ui=require('layercake.ui_helpers')(M,helpers,drawing)
require('layercake.desktop_ui')(M,helpers,ui)
require('layercake.list_ui')(M,helpers,ui)
require('layercake.workspace_ui')(M,helpers,ui)
require('layercake.productivity_ui')(M,helpers,ui)
require('layercake.editor_ui')(M,helpers,ui)
require('layercake.driving_components')(M,helpers)
require('layercake.dashboard_components')(M,helpers)
end
