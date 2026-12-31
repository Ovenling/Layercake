
return function(M,H)
local R=H.R
local named,finite,size,rect,label,line,root,component=H.named,H.finite,H.size,H.rect,H.label,H.line,H.root,H.component
local array,integer,format,clamp,palette=H.array,H.integer,H.format,H.clamp,H.palette
local function point(p,name,default)
  p=p or default;assert(type(p)=='table',name..' must be a point')
  return finite(p.x or p[1],name..' x',0),finite(p.y or p[2],name..' y',0)
end
local function path(points,closed)
  local out={};for i,p in ipairs(points) do out[i]=(i==1 and 'M %g %g' or 'L %g %g'):format(p[1],p[2]) end
  return table.concat(out,' ')..(closed and ' Z' or '')
end
local function records(items,name)
  local out,seen={},{}
  for i,a in ipairs(array(items or {},name)) do
    if type(a)~='table' then a={value=a} end
    local id=a.id or tostring(i)
    assert((type(id)=='string' or type(id)=='number') and not seen[id],name..' IDs must be unique strings or numbers')
    seen[id]=true;local copy={};for k,v in pairs(a) do copy[k]=v end;copy.id=id;copy.label=tostring(a.label or id);out[i]=copy
  end
  assert(#out<=128,name..' supports at most 128 items');return out
end
local function pool(items)
  local keys={};for i,a in ipairs(items) do keys[i]=a.id end;return keys
end
local function indexed(items,keys,name)
  return H.indexById(items,keys,name)
end
local function plot(n,o,t,w,h)
  local l,r,top,b=o.padding_left or 48,o.padding_right or 16,o.padding_top or 28,o.padding_bottom or 40
  for _,v in ipairs{l,r,top,b} do assert(type(v)=='number' and v>=0,'plot padding must be non-negative') end
  local pw,ph=w-l-r,h-top-b;assert(pw>0 and ph>0,'plot area must have positive dimensions')
  local p={x=l,y=top,w=pw,h=ph,axes={},ticks={},grid={}}
  p.axes.x=line(n,l,top+ph,l+pw,top+ph,o.axis_color or t.border,1)
  p.axes.y=line(n,l,top,l,top+ph,o.axis_color or t.border,1)
  for i=0,4 do
    p.ticks[i+1]=label(n,'',0,top+ph*(1-i/4)-12,l-8,24,t,11,t.muted,{text_align='right'})
    p.grid[i+1]=line(n,l,top+ph*(1-i/4),l+pw,top+ph*(1-i/4),o.grid_color or t.border,1)
    p.grid[i+1]:set{opacity=o.grid==false and 0 or .35}
  end
  return p
end
local function bindTicks(bind,p)
  for i,a in ipairs(p.ticks) do bind(a,function(v) return {text=format(v.lo+(v.hi-v.lo)*(i-1)/4,{decimals=v.axis_decimals or 0,grouping=false})} end) end
end

named('waterfall_chart',function(parent,o,t)
  local w,h=size(o,'width',520),size(o,'height',280)
  local initial=records(R.resolve(o.items or {}),'waterfall items');local keys=pool(initial)
  local n=root(parent,o,w,h);local p=plot(n,o,t,w,h)
  local parts={bars={},connectors={},labels={},values={},axes=p.axes}
  for i in ipairs(keys) do
    parts.connectors[i]=n:path{stroke=o.connector_color or t.muted,stroke_width=1,stroke_dash={4,3}}
    parts.bars[i]=rect(n,0,0,0,0,t.accent,2)
    parts.labels[i]=label(n,'',0,h-32,100,26,t,12,t.muted,{text_align='center'})
    parts.values[i]=label(n,'',0,0,100,24,t,12,t.foreground,{text_align='center'})
  end
  local c,bind=component(n,parts,o,function(s)
    local items=records(s.items,'waterfall items');indexed(items,keys,'waterfall items')
    local total=finite(s.start_value,'start_value',0);local rows={};local lo,hi=math.min(0,total),math.max(0,total)
    for i,a in ipairs(items) do
      local kind=a.kind or 'delta';assert(kind=='delta' or kind=='subtotal' or kind=='total','unknown waterfall kind')
      local before=total
      if kind=='delta' then total=total+finite(a.value,'waterfall value',0)
      elseif a.value~=nil then total=finite(a.value,'waterfall total') end
      local start=kind=='delta' and before or 0
      rows[i]={id=a.id,start=start,finish=total,previous=before,label=a.label,kind=kind,color=a.color}
      lo,hi=math.min(lo,start,total),math.max(hi,start,total)
    end
    lo,hi=finite(s.min,'waterfall min',lo),finite(s.max,'waterfall max',hi==lo and lo+1 or hi)
    assert(hi>lo,'waterfall max must exceed min')
    local function y(v) return p.y+p.h*(1-clamp((v-lo)/(hi-lo))) end
    local cell=p.w/math.max(1,#items);local gap=finite(s.gap,'waterfall gap',12);assert(gap>=0 and gap<cell,'waterfall gap exceeds slot width')
    local out={lo=lo,hi=hi,axis_decimals=s.axis_decimals,items={}}
    for i,a in ipairs(rows) do
      local x=p.x+(i-1)*cell+gap/2;local y1,y2=y(a.start),y(a.finish)
      local color=a.color or (a.kind~='delta' and (s.total_color or t.info) or a.finish>=a.start and (s.positive_color or t.success) or (s.negative_color or t.error))
      out.items[a.id]={x=x,y=math.min(y1,y2),width=cell-gap,height=math.abs(y2-y1),color=color,label=a.label,
        value=format(a.kind=='delta' and a.finish-a.start or a.finish,s),valueY=math.max(0,math.min(y1,y2)-26),
        connector=i>1 and path{{x-gap,y(a.previous)},{x,y(a.previous)}} or ''}
    end
    return out
  end)
  bindTicks(bind,p)
  for i,id in ipairs(keys) do
    bind(parts.bars[i],function(v) local a=v.items[id];return {x=a and a.x or 0,y=a and a.y or 0,width=a and a.width or 0,height=a and a.height or 0,fill=a and a.color or t.accent,opacity=a and 1 or 0} end)
    bind(parts.connectors[i],function(v) return {data=v.items[id] and v.items[id].connector or ''} end)
    bind(parts.labels[i],function(v) local a=v.items[id];return {x=a and a.x or 0,width=a and a.width or 0,text=a and a.label or ''} end)
    bind(parts.values[i],function(v) local a=v.items[id];return {x=a and a.x-8 or 0,y=a and a.valueY or 0,width=a and a.width+16 or 0,text=a and a.value or '',opacity=o.show_values==false and 0 or 1} end)
  end
  return c
end)

named('funnel_chart',function(parent,o,t)
  local w,h=size(o,'width',480),size(o,'height',300)
  local keys=pool(records(R.resolve(o.items or o.values or {}),'funnel stages'))
  local n=root(parent,o,w,h);local parts={stages={},labels={},values={},dropoffs={}}
  for i in ipairs(keys) do
    parts.stages[i]=n:path{};parts.labels[i]=label(n,'',0,0,w,26,t,14,o.label_color or t.background,{text_align='center'})
    parts.values[i]=label(n,'',0,0,w,26,t,13,o.label_color or t.background,{text_align='center'})
    parts.dropoffs[i]=label(n,'',0,0,w,20,t,11,t.muted,{text_align='right'})
  end
  local c,bind=component(n,parts,o,function(s)
    local items=records(s.items or s.values,'funnel stages');indexed(items,keys,'funnel stages')
    local max=0;for _,a in ipairs(items) do a.value=finite(a.value,'funnel count',0);assert(a.value>=0,'funnel counts must be non-negative');max=math.max(max,a.value) end
    max=finite(s.max,'funnel max',max);assert(max>=0,'funnel max must be non-negative')
    local gap=finite(s.gap,'funnel gap',10);local row=h/math.max(1,#items);assert(gap>=0 and gap<row,'funnel gap exceeds stage height')
    local colors=palette(s,t);assert(#colors>0,'funnel palette cannot be empty')
    local out={};for i,a in ipairs(items) do
      local top=w*(max>0 and clamp(a.value/max) or 0)
      local nextValue=items[i+1] and items[i+1].value or a.value
      local bottom=w*(max>0 and clamp(nextValue/max) or 0)
      local y=(i-1)*row;local first=items[1].value
      out[a.id]={data=top>0 and path({{(w-top)/2,y},{(w+top)/2,y},{(w+bottom)/2,y+row-gap},{(w-bottom)/2,y+row-gap}},true) or '',
        color=a.color or colors[(i-1)%#colors+1],label=a.label,value=format(a.value,s)..(s.show_percent==false and '' or ('  ·  %.1f%%'):format(first>0 and a.value/first*100 or 0)),
        labelY=y+(row-gap)/2-25,valueY=y+(row-gap)/2,
        dropY=y+row-gap-4,drop=i<#items and s.show_dropoff~=false and ('−%.1f%%'):format(a.value>0 and (1-nextValue/a.value)*100 or 0) or ''}
    end;return out
  end)
  for i,id in ipairs(keys) do
    bind(parts.stages[i],function(v) return {data=v[id] and v[id].data or '',fill=v[id] and v[id].color or t.accent} end)
    bind(parts.labels[i],function(v) return {text=v[id] and v[id].label or '',y=v[id] and v[id].labelY or 0} end)
    bind(parts.values[i],function(v) return {text=v[id] and v[id].value or '',y=v[id] and v[id].valueY or 0} end)
    bind(parts.dropoffs[i],function(v) return {text=v[id] and v[id].drop or '',y=v[id] and v[id].dropY or 0} end)
  end
  return c
end)

named('scatter_plot',function(parent,o,t)
  local w,h=size(o,'width',520),size(o,'height',280)
  local keys=pool(records(R.resolve(o.points or {}),'scatter points'));local samples=integer(o.trail_samples,'trail_samples',12,64)
  local n=root(parent,o,w,h);local p=plot(n,o,t,w,h);local clip=n:clip{x=p.x,y=p.y,width=p.w,height=p.h}
  local parts={points={},labels={},trails={},axes=p.axes,x_ticks={}}
  for i=0,4 do parts.x_ticks[i+1]=label(n,'',p.x+p.w*i/4-25,p.y+p.h+8,50,24,t,11,t.muted,{text_align='center'}) end
  for i in ipairs(keys) do
    parts.trails[i]=clip:path{stroke_width=o.trail_width or 2,stroke_cap='round',stroke_join='round',opacity=.45}
    parts.points[i]=clip:ellipse{width=1,height=1,fill=t.accent}
    parts.labels[i]=label(clip,'',0,0,110,24,t,12,t.foreground)
  end
  local c,bind=component(n,parts,o,function(s,ctx,atTime)
    local points=records(s.points,'scatter points');local by=indexed(points,keys,'scatter points')
    local xl,xh=finite(s.x_min,'x_min',0),finite(s.x_max,'x_max',100)
    local yl,yh=finite(s.y_min,'y_min',0),finite(s.y_max,'y_max',100)
    assert(xh>xl and yh>yl,'scatter scales must have positive ranges')
    local sr=s.size_range or {8,40};local minSize,maxSize=finite(sr[1],'min bubble size'),finite(sr[2],'max bubble size')
    assert(minSize>=0 and maxSize>=minSize,'invalid bubble size range')
    local vm=finite(s.value_max,'value_max',100);assert(vm>0,'value_max must be positive')
    local function xy(a) return p.w*(finite(a.x,'point x',0)-xl)/(xh-xl),p.h*(1-(finite(a.y,'point y',0)-yl)/(yh-yl)) end
    local out={lo=yl,hi=yh,xl=xl,xh=xh,axis_decimals=s.axis_decimals,items={}}
    local duration=finite(s.trail_duration,'trail_duration',0);assert(duration>=0,'trail_duration must be non-negative')
    local history={};if duration>0 then for j=0,samples do
      local time=(ctx.time or 0)-duration+duration*j/samples
      history[j+1]=time>=0 and indexed(records(atTime(time).points,'scatter points'),keys,'scatter points') or {}
    end end
    local colors=palette(s,t);assert(#colors>0,'scatter palette cannot be empty')
    for _,id in ipairs(keys) do local entry=by[id];if entry then local a=entry.item;local x,y=xy(a)
      local value=finite(a.value,'bubble value',0);assert(value>=0,'bubble values must be non-negative')
      local diameter=finite(a.size,'point size',s.bubble and minSize+(maxSize-minSize)*math.sqrt(clamp(value/vm)) or minSize)
      assert(diameter>=0,'point size must be non-negative')
      local trail={};local active=false
      for _,snapshot in ipairs(history) do local old=snapshot[id];if old then local tx,ty=xy(old.item);trail[#trail+1]=(active and 'L %g %g' or 'M %g %g'):format(tx,ty);active=true else active=false end end
      out.items[id]={x=x,y=y,size=diameter,color=a.color or colors[(entry.index-1)%#colors+1],label=s.show_labels==false and '' or a.label,trail=table.concat(trail,' ')}
    end end
    return out
  end)
  bindTicks(bind,p)
  for i,node in ipairs(parts.x_ticks) do bind(node,function(v) return {text=format(v.xl+(v.xh-v.xl)*(i-1)/4,{decimals=v.axis_decimals or 0,grouping=false})} end) end
  for i,id in ipairs(keys) do
    bind(parts.points[i],function(v) local a=v.items[id];return {x=a and a.x-a.size/2 or 0,y=a and a.y-a.size/2 or 0,width=a and a.size or 0,height=a and a.size or 0,fill=a and a.color or t.accent,opacity=a and 1 or 0} end)
    bind(parts.labels[i],function(v) local a=v.items[id];return {text=a and a.label or '',x=a and math.max(0,math.min(p.w-110,a.x+a.size/2+6)) or 0,y=a and math.max(0,math.min(p.h-24,a.y-12)) or 0} end)
    bind(parts.trails[i],function(v) local a=v.items[id];return {data=a and a.trail or '',stroke=a and a.color or t.accent} end)
  end
  return c
end)

named('histogram',function(parent,o,t)
  local w,h=size(o,'width',520),size(o,'height',280);local initial=R.resolve(o)
  local edges={}
  if type(initial.bins)=='table' then for i,v in ipairs(initial.bins) do edges[i]=finite(v,'bin boundary') end;assert(#edges>=2 and #edges<=65,'histogram needs 2 to 65 boundaries')
  else
    local count=integer(initial.bins,'bins',8,64);local lo,hi=initial.min,initial.max
    for _,a in ipairs(initial.samples or {}) do local v=type(a)=='table' and a.value or a;v=finite(v,'histogram sample');lo=lo and math.min(lo,v) or v;hi=hi and math.max(hi,v) or v end
    lo=finite(initial.min,'histogram min',lo or 0);hi=finite(initial.max,'histogram max',hi or 1);if hi==lo then hi=lo+1 end
    assert(hi>lo,'histogram max must exceed min');for i=0,count do edges[i+1]=lo+(hi-lo)*i/count end
  end
  for i=2,#edges do assert(edges[i]>edges[i-1],'histogram boundaries must increase') end
  local n=root(parent,o,w,h);local p=plot(n,o,t,w,h);local parts={bars={},labels={},values={},axes=p.axes,boundaries=edges}
  for i=1,#edges-1 do parts.bars[i]=rect(n,0,0,0,0,t.accent,2);parts.labels[i]=label(n,'',0,h-32,100,26,t,10,t.muted,{text_align='center'});parts.values[i]=label(n,'',0,0,100,24,t,11,t.foreground,{text_align='center'}) end
  local c,bind=component(n,parts,o,function(s,ctx)
    local samples=array(s.samples or {},'histogram samples');assert(#samples<=16384,'histogram supports at most 16384 samples')
    if type(s.bins)=='table' then assert(#s.bins==#edges,'histogram boundaries are fixed');for i,v in ipairs(s.bins) do assert(v==edges[i],'histogram boundaries are fixed') end
    else assert(s.bins==nil or s.bins==#edges-1,'histogram bin count is fixed') end
    local bins={};for i=1,#edges-1 do bins[i]=0 end;local total=0
    for _,a in ipairs(samples) do
      local value=finite(type(a)=='table' and a.value or a,'histogram sample');local weight=finite(type(a)=='table' and a.weight or nil,'sample weight',1);assert(weight>=0,'sample weights must be non-negative')
      if value>=edges[1] and value<=edges[#edges] then
        local left,right=1,#edges-1
        while left<right do local middle=(left+right)//2;if value<edges[middle+1] then right=middle else left=middle+1 end end
        bins[left]=bins[left]+weight;total=total+weight
      end
    end
    local max=0;for i,v in ipairs(bins) do if s.density then bins[i]=total>0 and v/(total*(edges[i+1]-edges[i])) or 0 end;max=math.max(max,bins[i]) end
    max=finite(s.max_count,'max_count',max>0 and max or 1);assert(max>0,'max_count must be positive')
    local out={lo=0,hi=max,axis_decimals=s.axis_decimals or (s.density and 2 or 0),bins={}}
    local span=edges[#edges]-edges[1];local gap=finite(s.gap,'histogram gap',3);assert(gap>=0,'histogram gap must be non-negative')
    local start=finite(s.reveal_start,'histogram reveal_start',0)
    local duration=finite(s.reveal_duration,'histogram reveal_duration',.6)
    local stagger=finite(s.reveal_stagger,'histogram reveal_stagger',.06)
    assert(start>=0 and duration>=0 and stagger>=0,'histogram reveal timing must be non-negative')
    local now=ctx.time or 0
    for i,v in ipairs(bins) do
      local bw=p.w*(edges[i+1]-edges[i])/span;assert(gap<bw,'histogram gap exceeds bin width')
      local at=start+(i-1)*stagger
      local progress=s.animate==false and 1 or duration==0 and (now>=at and 1 or 0) or clamp((now-at)/duration)
      progress=progress*progress*(3-2*progress)
      local height=p.h*clamp(v/max)*progress;local highlight=s.highlight
      if highlight then assert(type(highlight)=='table' and finite(highlight.to,'highlight to')>=finite(highlight.from,'highlight from'),'invalid highlighted range') end
      local selected=highlight and edges[i+1]>highlight.from and edges[i]<highlight.to
      out.bins[i]={x=p.x+p.w*(edges[i]-edges[1])/span+gap/2,y=p.y+p.h-height,width=bw-gap,height=height,
        color=selected and (s.highlight_color or t.warning) or (s.color or t.accent),value=format(v,{decimals=s.decimals or (s.density and 3 or 0),grouping=false}),
        value_opacity=s.show_values==false and 0 or progress,
        label=format(edges[i],{decimals=s.bin_decimals or 0,grouping=false})..'–'..format(edges[i+1],{decimals=s.bin_decimals or 0,grouping=false})}
    end
    return out
  end)
  bindTicks(bind,p)
  for i,node in ipairs(parts.bars) do
    bind(node,function(v) local a=v.bins[i];return {x=a.x,y=a.y,width=a.width,height=a.height,fill=a.color} end)
    bind(parts.labels[i],function(v) local a=v.bins[i];return {text=a.label,x=a.x-2,width=a.width+4} end)
    bind(parts.values[i],function(v) local a=v.bins[i];return {text=a.value,x=a.x-2,y=math.max(0,a.y-26),width=a.width+4,opacity=a.value_opacity} end)
  end
  return c
end)

named('media_carousel',function(parent,o,t)
  local w,h=size(o,'width',640),size(o,'height',320)
  local initial=R.resolve(o.items or {});local items={}
  for i,a in ipairs(array(initial,'carousel items')) do
    if type(a)=='string' then a={src=a} end;assert(type(a)=='table','carousel items must be paths or records')
    items[i]=a
  end
  local declared=records(items,'carousel items');local keys=pool(declared);local originals={}
  for _,a in ipairs(declared) do originals[a.id]=a end
  local cw,ch=size(o,'card_width',math.min(320,w*.6)),size(o,'card_height',math.max(0,h-40))
  assert(cw>0 and ch>0,'carousel cards must have positive dimensions')
  local n=root(parent,o,w,h);local clip=n:clip{width=w,height=h}
  local parts={items={},by_id={},captions={}}
  for i,a in ipairs(declared) do
    local card=clip:group{width=cw,height=ch+32};local mask=card:mask{width=cw,height=ch,shape='Rectangle',radius=o.radius or t.radius}
    rect(mask,0,0,cw,ch,o.fill or t.surface_alt,0)
    local content=mask:group{width=cw,height=ch}
    local media
    if a.src then
      assert(type(a.src)=='string','carousel src must be a path');assert(a.kind==nil or a.kind=='image' or a.kind=='video','carousel kind must be image or video')
      if a.kind=='video' then media=content:video{src=a.src,width=cw,height=ch,fit=a.fit or 'cover'}
      else media=content:image{src=a.src,width=cw,height=ch,fit=a.fit or 'cover'} end
    end
    if a.content then assert(type(a.content)=='function','carousel content must be a function');a.content(content,{index=i,id=a.id,width=cw,height=ch}) end
    local caption=label(card,a.caption or '',0,ch+6,cw,26,t,14,t.foreground,{text_align='center'})
    local part={root=card,mask=mask,content=content,media=media,caption=caption}
    parts.items[i]=part;parts.by_id[a.id]=part;parts.captions[i]=caption
  end
  local c,bind=component(n,parts,o,function(s)
    local normalized={};for i,a in ipairs(array(s.items or {},'carousel items')) do normalized[i]=type(a)=='string' and {src=a} or a end
    local current=records(normalized,'carousel items');local by=indexed(current,keys,'carousel items')
    for _,a in ipairs(current) do local original=originals[a.id]
      assert(a.src==original.src and a.kind==original.kind and a.content==original.content,'carousel content is fixed; animate index and captions')
    end
    local index=finite(s.index,'carousel index',1);local vertical=s.orientation=='vertical'
    assert(s.orientation==nil or s.orientation=='horizontal' or vertical,'unknown carousel orientation')
    local style=s.style or 'carousel';assert(style=='carousel' or style=='deck','carousel style must be carousel or deck')
    local visible=integer(s.visible_items,'visible_items',3,128)
    local spacing=finite(s.spacing,'carousel spacing',style=='deck' and 30 or (vertical and ch+24 or cw+24));assert(spacing>=0,'carousel spacing must be non-negative')
    local depth=finite(s.depth,'carousel depth',.12);assert(depth>=0 and depth<1,'carousel depth must be 0 to less than 1')
    local rotation=finite(s.rotation_step,'rotation_step',style=='deck' and 5 or 0)
    local out={}
    for _,id in ipairs(keys) do local entry=by[id];if entry then
      local d=entry.index-index
      if s.wrap and #current>0 then d=(d+#current/2)%#current-#current/2 end
      local distance=math.abs(d);local scale=math.max(.1,1-depth*distance)
      local opacity=clamp((visible+1)/2-distance)
      out[id]={x=(w-cw)/2+(vertical and 0 or d*spacing),y=(h-ch-32)/2+(vertical and d*spacing or style=='deck' and distance*8 or 0),
        scale=scale,rotation=d*rotation,opacity=opacity,z=10000-math.floor(distance*1000),caption=tostring(entry.item.caption or '')}
    end end
    return out
  end)
  for i,id in ipairs(keys) do
    bind(parts.items[i].root,function(v) local a=v[id];return {x=a and a.x or 0,y=a and a.y or 0,scale=a and a.scale or 1,rotation=a and a.rotation or 0,opacity=a and a.opacity or 0,z_index=a and a.z or 0,anchor_x=.5,anchor_y=.5} end)
    bind(parts.items[i].caption,function(v) return {text=v[id] and v[id].caption or '',opacity=o.show_captions==false and 0 or 1} end)
  end
  return c
end)

named('audio_visualizer',function(parent,o,t)
  local w,h=size(o,'width',520),size(o,'height',160)
  local mode=o.mode or 'spectrum';assert(mode=='spectrum' or mode=='waveform','audio mode must be spectrum or waveform')
  local analysis=R.resolve(o.analysis)
  if type(analysis)=='string' then analysis=M.data.load(analysis) end
  if analysis then
    assert(type(analysis)=='table' and type(analysis.frames)=='table','analysis must contain frames')
    local last=-math.huge
    for _,frame in ipairs(analysis.frames) do local time=finite(frame.time,'analysis time');assert(time>=last,'analysis times must increase');last=time end
  end
  local bands=R.resolve(o.bands or {'low','mid','high'})
  for _,band in ipairs(bands) do assert(band=='low' or band=='mid' or band=='high' or band=='rms' or band=='peak','unknown analysis band') end
  local count=integer(o.count,'audio count',mode=='waveform' and 96 or analysis and #bands or #R.resolve(o.values or {0,0,0}),256)
  if analysis and mode=='spectrum' then assert(count==#bands,'analysis spectrum has one bar per selected band') end
  local n=root(parent,o,w,h);local parts={bars={},labels={}}
  parts.wave=n:path{stroke=o.color or t.accent,stroke_width=o.line_width or 2,stroke_cap='round',stroke_join='round'}
  parts.envelope=n:path{fill=o.color or t.accent,opacity=.18}
  parts.baseline=line(n,0,h/2,w,h/2,o.axis_color or t.border,1);parts.baseline:set{opacity=mode=='waveform' and .5 or 0}
  if mode=='spectrum' then for i=1,count do parts.bars[i]=rect(n,0,0,0,0,t.accent,o.radius or 3);parts.labels[i]=label(n,'',0,h-26,100,26,t,12,t.muted,{text_align='center'}) end end
  local function frameAt(time)
    if not analysis or #analysis.frames==0 or time<analysis.frames[1].time or time>(analysis.duration or analysis.frames[#analysis.frames].time) then return {} end
    local frames=analysis.frames;local lo,hi=1,#frames
    while lo<hi do local mid=(lo+hi+1)//2;if frames[mid].time<=time then lo=mid else hi=mid-1 end end
    local a,b=frames[lo],frames[math.min(#frames,lo+1)];local p=b.time>a.time and clamp((time-a.time)/(b.time-a.time)) or 0
    local out={};for _,key in ipairs{'low','mid','high','rms','peak'} do out[key]=finite(a[key],'analysis '..key,0)*(1-p)+finite(b[key],'analysis '..key,0)*p end;return out
  end
  local config={};for k,v in pairs(o) do if k~='analysis' then config[k]=v end end
  local c,bind=component(n,parts,config,function(s,ctx,atTime)
    assert((s.mode or 'spectrum')==mode,'audio visualizer mode is fixed')
    assert(s.count==nil or s.count==count,'audio visualizer count is fixed')
    assert(s.channel==nil or s.channel=='rms' or s.channel=='peak','waveform channel must be rms or peak')
    local max=finite(s.max,'audio max',1);assert(max>0,'audio max must be positive')
    local gain=finite(s.gain,'audio gain',1);assert(gain>=0,'audio gain must be non-negative')
    local smoothing=finite(s.smoothing,'audio smoothing',0);assert(smoothing>=0,'audio smoothing must be non-negative')
    local time=finite(s.source_time,'source_time',(ctx.time or 0)-finite(s.offset,'audio offset',0))
    local function valuesAt(sceneTime,sourceTime)
      if analysis then local frame=frameAt(sourceTime);local out={};for i,band in ipairs(bands) do out[i]=frame[band] or 0 end;return out end
      local values=atTime(sceneTime).values or {};assert(type(values)=='table' and #values<=count,'audio values exceed declared count')
      local out={};for i,a in ipairs(values) do
        if type(a)=='table' then
          local f=finite(a.frequency,'audio frequency');local lo,hi=finite(s.min_frequency,'min_frequency',0),finite(s.max_frequency,'max_frequency',1e9)
          assert(lo>=0 and hi>lo,'invalid audio frequency range');out[i]=f>=lo and f<=hi and finite(a.value,'audio value',0) or 0
        else out[i]=finite(a,'audio value',0) end
      end;return out
    end
    local values={};local steps=smoothing>0 and 8 or 0
    for step=0,steps do local delta=steps>0 and smoothing*step/steps or 0;local old=valuesAt((ctx.time or 0)-delta,time-delta)
      for i=1,count do values[i]=(values[i] or 0)+(old[i] or 0)/(steps+1) end
    end
    local out={bars={},wave='',envelope=''}
    if mode=='spectrum' then
      local labels=s.labels or (analysis and bands or {});local labelH=s.show_labels==false and 0 or 28;local bh=h-labelH
      local gap=finite(s.gap,'audio gap',8);local cell=w/count;assert(gap>=0 and gap<cell,'audio gap exceeds bar slot')
      local colors=palette(s,t);assert(#colors>0,'audio palette cannot be empty')
      for i=1,count do local value=clamp(math.abs(values[i] or 0)*gain/max);local height=bh*value
        out.bars[i]={x=(i-1)*cell+gap/2,y=bh-height,width=cell-gap,height=height,color=s.color or colors[(i-1)%#colors+1],label=tostring(labels[i] or '')}
      end
    elseif analysis then
      local window=finite(s.window,'waveform window',2);assert(window>0,'waveform window must be positive')
      local upper,lower={},{ }
      for i=1,count do
        local source=time-window/2+window*(i-1)/math.max(1,count-1);local amplitude=0
        for step=0,steps do local delta=steps>0 and smoothing*step/steps or 0;amplitude=amplitude+(frameAt(source-delta)[s.channel or 'rms'] or 0)/(steps+1) end
        local x=w*(i-1)/math.max(1,count-1);local a=clamp(amplitude*gain/max)*h*.46;upper[i]={x,h/2-a};lower[count-i+1]={x,h/2+a}
      end
      out.wave=path(upper)..' '..path(lower);local shape={};for _,a in ipairs(upper) do shape[#shape+1]=a end;for _,a in ipairs(lower) do shape[#shape+1]=a end;out.envelope=path(shape,true)
    else
      local points={};for i=1,count do points[i]={w*(i-1)/math.max(1,count-1),h/2-math.max(-1,math.min(1,(values[i] or 0)*gain/max))*h*.46} end;out.wave=path(points)
    end
    return out
  end)
  bind(parts.wave,function(v) return {data=v.wave} end);bind(parts.envelope,function(v) return {data=v.envelope} end)
  for i,a in ipairs(parts.bars) do
    bind(a,function(v) local b=v.bars[i];return {x=b.x,y=b.y,width=b.width,height=b.height,fill=b.color} end)
    bind(parts.labels[i],function(v) local b=v.bars[i];return {text=o.show_labels==false and '' or b.label,x=b.x,width=b.width} end)
  end
  local set=c.set_state
  function c:set_state(patch)
    assert(type(patch)=='table' and patch.analysis==nil,'audio analysis is fixed; rebuild to change its source')
    return set(self,patch)
  end
  return c
end)

named('measurement_overlay',function(parent,o,t)
  local w,h=size(o,'width',320),size(o,'height',200)
  local kind=o.kind or 'dimension';assert(kind=='dimension' or kind=='ruler' or kind=='angle','unknown measurement kind')
  local count=integer(o.tick_count,'tick_count',11,128)
  local n=root(parent,o,w,h);local parts={extensions={},arrows={},ticks={},labels={}}
  parts.shaft=n:path{stroke=o.color or t.accent,stroke_width=o.stroke_width or 1.5,stroke_cap='round'}
  for i=1,2 do parts.extensions[i]=n:path{stroke=o.color or t.accent,stroke_width=1,opacity=.6};parts.arrows[i]=n:path{fill=o.color or t.accent} end
  parts.value=label(n,'',0,0,180,30,t,o.font_size or 15,o.label_color or t.foreground,
    {text_align='center',font_family=o.font_family or t.font_family,font_weight=o.font_weight})
  if kind=='ruler' then for i=1,count do parts.ticks[i]=n:path{stroke=o.color or t.accent,stroke_width=1};parts.labels[i]=label(n,'',0,0,60,24,t,11,t.muted,{text_align='center'}) end end
  local c,bind=component(n,parts,o,function(s)
    assert((s.kind or 'dimension')==kind,'measurement kind is fixed')
    local ax,ay=point(s.from,'measurement from',{0,20});local bx,by=point(s.to,'measurement to',{200,20})
    local dx,dy=bx-ax,by-ay;local length=math.sqrt(dx*dx+dy*dy);local ux,uy=length>0 and dx/length or 1,length>0 and dy/length or 0
    local nx,ny=-uy,ux;local offset=finite(s.offset,'measurement offset',24);local arrow=finite(s.arrow_size,'arrow_size',6);assert(arrow>=0,'arrow_size must be non-negative')
    local scale=finite(s.scale,'measurement scale',1);assert(scale>=0,'measurement scale must be non-negative')
    local font=finite(s.font_size,'measurement font_size',15)
    assert(font>=0 and font<=4096,'measurement font_size must be 0 to 4096')
    local measuredFont=math.max(1,math.floor(font+.5))
    local weight=integer(s.font_weight,'measurement font_weight',500,1000)
    local family=s.font_family or t.font_family
    local out={shaft='',extensions={'',''},arrows={'',''},ticks={},labels={},text='',x=0,y=0,
      width=180,height=30,font_size=font,font_weight=weight,font_family=family,
      label_background=H.label_background(s,size(s,'label_padding',8))}
    local function head(x,y,vx,vy) return path({{x,y},{x+vx*arrow-vy*arrow*.45,y+vy*arrow+vx*arrow*.45},{x+vx*arrow+vy*arrow*.45,y+vy*arrow-vx*arrow*.45}},true) end
    if kind=='angle' then
      local vx,vy=point(s.vertex,'angle vertex',{100,100});local a,b=math.atan(ay-vy,ax-vx),math.atan(by-vy,bx-vx)
      local sweep=(b-a)%(2*math.pi);if s.reflex~=true and sweep>math.pi then a,b=b,a;sweep=(b-a)%(2*math.pi) end
      local radius=finite(s.radius,'angle radius',40);assert(radius>0,'angle radius must be positive')
      out.shaft=H.arc(vx,vy,radius,a,sweep,64)
      out.extensions={path{{vx,vy},{ax,ay}},path{{vx,vy},{bx,by}}}
      local middle=a+sweep/2;out.x=vx+math.cos(middle)*(radius+24)-90;out.y=vy+math.sin(middle)*(radius+24)-15
      out.text=s.label and tostring(s.label) or format(sweep*180/math.pi,{decimals=s.decimals or 0,suffix=s.units or '°'})
    else
      local x1,y1,x2,y2=ax+nx*offset,ay+ny*offset,bx+nx*offset,by+ny*offset
      out.shaft=path{{x1,y1},{x2,y2}}
      if kind=='dimension' then
        if s.extension_lines~=false then
          local side=offset<0 and -1 or 1
          out.extensions={
            path{{ax+nx*side*4,ay+ny*side*4},{x1+nx*side*6,y1+ny*side*6}},
            path{{bx+nx*side*4,by+ny*side*4},{x2+nx*side*6,y2+ny*side*6}}
          }
        end
        if length>0 and s.arrows~=false then out.arrows={head(x1,y1,ux,uy),head(x2,y2,-ux,-uy)} end
        local f={decimals=s.decimals or 0,grouping=false,suffix=s.units and ' '..s.units or ' px'}
        for k,v in pairs(s.number_format or {}) do f[k]=v end
        out.text=s.label and tostring(s.label) or format(length*scale,f)
        local metrics=M.text.measure_text(out.text,{width=100000,font_size=measuredFont,
          font_family=family,font_weight=weight,wrap='none'})
        out.width=metrics.width+2;out.height=math.max(metrics.height,measuredFont*1.15)
        local mx,my=(x1+x2)/2,(y1+y2)/2
        out.x=mx-out.width/2;out.y=my-out.height/2
        local padding=finite(s.label_padding,'label_padding',8)
        assert(padding>=0,'label_padding must be non-negative')
        if out.text~='' then
          -- Intersect the shaft with the padded, horizontal text rectangle.
          -- This clears the label on horizontal, vertical and diagonal lines.
          local halfGap=math.min(length/2,
            math.abs(ux)>1e-9 and (out.width/2+padding)/math.abs(ux) or math.huge,
            math.abs(uy)>1e-9 and (out.height/2+padding)/math.abs(uy) or math.huge)
          out.shaft=halfGap<length/2 and
            path{{x1,y1},{mx-ux*halfGap,my-uy*halfGap}}..' '..
            path{{mx+ux*halfGap,my+uy*halfGap},{x2,y2}} or ''
        end
      else
        local major=integer(s.major_every,'major_every',5,128);local lo,hi=finite(s.min,'ruler min',0),finite(s.max,'ruler max',length*scale)
        assert(hi>=lo,'ruler max must not be below min')
        local lastText=format(hi,{decimals=s.decimals or 0,grouping=false,suffix=s.units and ' '..s.units or ''})
        local lastWidth=M.text.measure_text(lastText,{width=10000,font_size=11,font_family=t.font_family,wrap='none'}).width
        for i=1,count do local p=(i-1)/math.max(1,count-1);local x,y=x1+dx*p,y1+dy*p;local isMajor=(i-1)%major==0 or i==count;local tick=isMajor and 12 or 6
          out.ticks[i]=path{{x,y},{x+nx*tick,y+ny*tick}}
          local value=isMajor and format(lo+(hi-lo)*p,{decimals=s.decimals or 0,grouping=false,suffix=s.units and ' '..s.units or ''}) or ''
          if isMajor and i>1 and i<count then
            local width=M.text.measure_text(value,{width=10000,font_size=11,font_family=t.font_family,wrap='none'}).width
            if (1-p)*length<(width+lastWidth)/2+8 then value='' end
          end
          out.labels[i]={text=value,x=x+nx*24-30,y=y+ny*24-12}
        end
      end
    end
    return out
  end)
  bind(parts.shaft,function(v) return {data=v.shaft} end)
  bind(parts.value,function(v) local b=v.label_background;return {text=v.text,x=v.x,y=v.y,width=v.width,height=v.height,
    font_size=v.font_size,font_weight=v.font_weight,font_family=v.font_family,
    background_color=b.background_color,background_radius=b.background_radius,background_padding_x=b.background_padding_x,background_padding_y=b.background_padding_y} end)
  for i=1,2 do bind(parts.extensions[i],function(v) return {data=v.extensions[i]} end);bind(parts.arrows[i],function(v) return {data=v.arrows[i]} end) end
  for i,a in ipairs(parts.ticks) do bind(a,function(v) return {data=v.ticks[i]} end);bind(parts.labels[i],function(v) local a=v.labels[i];local b=v.label_background;return {text=a.text,x=a.x,y=a.y,
    background_color=b.background_color,background_radius=b.background_radius,background_padding_x=b.background_padding_x,background_padding_y=b.background_padding_y} end) end
  return c
end)

-- Cache immutable native outlines; animation samples only change their placement.
local highlightFields={text_color=true,background_color=true,opacity=true,padding_x=true,padding_y=true,radius=true,border_color=true,border_width=true}
local function highlightStyle(value,base)
  local out={};for k,v in pairs(base) do out[k]=v end
  if value==nil then return out end
  if type(value)=='string' then value={text_color=value} end
  assert(type(value)=='table','highlight_style must be a color or style table')
  for k,v in pairs(value) do
    assert(highlightFields[k],'unknown highlight style property: '..tostring(k))
    if k=='text_color' or k=='background_color' or k=='border_color' then
      assert(type(v)=='string' or v==false,k..' must be a color or false')
      out[k]=v~=false and M.text._math_color(v) or false
      if k=='text_color' then out.text_color_specified=true end
    else
      v=finite(v,'highlight '..k);assert(v>=0 and v<=(k=='opacity' and 1 or 16384),'highlight '..k..' is out of range');out[k]=v
    end
  end
  return out
end
local function formulaHighlights(value,style,ids,defaultColor)
  local base=highlightStyle(style,{text_color=false,background_color=defaultColor,opacity=.18,padding_x=4,padding_y=3,radius=4,border_color=false,border_width=1})
  value=value or {};if type(value)=='string' or type(value)=='number' then value={value} end
  assert(type(value)=='table','formula highlight must be term IDs or an ID-to-style map')
  local selected,overrides={},{}
  for k,v in pairs(value) do
    if type(k)=='number' and (type(v)=='string' or type(v)=='number') and ids[v] then selected[v]=base
    else
      assert(ids[k],'unknown highlighted formula ID')
      assert(type(v)=='string' or type(v)=='table','highlight entry must be a color or style')
      overrides[k]=v
    end
  end
  for id,v in pairs(overrides) do
    selected[id]=highlightStyle(v,base)
  end
  return selected
end
H.formulaHighlights=formulaHighlights
H.mergeFormulaHighlightStyle=function(base,override)
  local out={}
  for i=1,2 do local v;if i==1 then v=base else v=override end
    if v~=nil then
      if type(v)=='string' then v={text_color=v} end
      assert(type(v)=='table','highlight_style must be a color or style table')
      for k,a in pairs(v) do out[k]=a end
    end
  end
  return out
end
local latexCache,latexCount={},0
local function latexGeometry(source,font,display,textcolors)
  assert(type(source)=='string','latex must be a string')
  assert(display==nil or type(display)=='boolean','display must be boolean')
  local key=tostring(font)..'\0'..tostring(display~=false)..'\0'..source
  local ids={};for id in pairs(textcolors or {}) do ids[#ids+1]=id end;table.sort(ids)
  for _,id in ipairs(ids) do key=key..'\0'..id..'\0'..tostring(textcolors[id]) end
  if not latexCache[key] then
    if latexCount>=128 then latexCache={};latexCount=0 end
    latexCache[key]=M.text.latex(source,{font_size=font,display=display~=false,textcolors=textcolors});latexCount=latexCount+1
  end
  return latexCache[key]
end
H.latexGeometry=latexGeometry
local function latexFormula(parent,o,t)
  local w,h=size(o,'width',520),size(o,'height',160)
  local initial=R.resolve(o);assert(initial.terms==nil,'choose latex or terms for a formula')
  local px=integer(initial.font_size,'formula font_size',30,256)
  local geometry=latexGeometry(initial.latex,px,initial.display)
  local n=root(parent,o,w,h);local parts={content=n:group{},paths={},terms={},by_id={}}
  local ids={};for id in pairs(geometry.by_id) do ids[#ids+1]=id end;table.sort(ids)
  for _,id in ipairs(ids) do local p={root=parts.content:group{}}
    p.highlight=rect(p.root,-4,-3,1,1,t.warning,4,{opacity=0});parts.by_id[id]=p;parts.terms[#parts.terms+1]=p
  end
  for i=1,96 do parts.paths[i]=parts.content:path{stroke_width=0} end
  for _,id in ipairs(ids) do parts.by_id[id].cancellation=parts.content:path{stroke=t.error,stroke_width=2,stroke_cap='round'} end
  local c,bind=component(n,parts,o,function(s)
    assert(s.terms==nil,'choose latex or terms for a formula')
    assert(type(s.substitutions or {})=='table' and next(s.substitutions or {})==nil,'change latex to substitute values; substitutions requires formula descriptors')
    local g=latexGeometry(s.latex,integer(s.font_size,'formula font_size',30,256),s.display)
    for id in pairs(g.by_id) do assert(parts.by_id[id],'LaTeX term IDs must be declared in the initial expression') end
    assert(s.highlight_color==nil,'set highlight_style.background_color for a formula')
    local highlights=formulaHighlights(s.highlight,s.highlight_style,parts.by_id,t.warning)
    local textcolors={};for id,a in pairs(highlights) do if a.text_color_specified and g.by_id[id] then textcolors[id]=a.text_color end end
    if next(textcolors) then g=latexGeometry(s.latex,s.font_size or 30,s.display,textcolors) end
    local function selected(value,name)
      value=value or {};if type(value)=='string' then value={value} end
      assert(type(value)=='table',name..' must be term IDs')
      local out={};for k,v in pairs(value) do local id=type(v)=='boolean' and k or v;assert(parts.by_id[id],'unknown LaTeX '..name..' term ID');out[id]=v~=false end
      return out
    end
    local cancel=finite(s.cancel_progress,'cancel_progress',1);assert(cancel>=0 and cancel<=1,'cancel_progress must be 0 to 1')
    local scale=s.fit and math.min(1,w/math.max(1,g.width),h/math.max(1,g.height)) or 1
    local align=s.alignment or s.text_align or 'left';assert(align=='left' or align=='center' or align=='right','invalid formula alignment')
    return {geometry=g,scale=scale,x=align=='right' and w-g.width*scale or align=='center' and (w-g.width*scale)/2 or 0,y=(h-g.height*scale)/2,
      color=s.color or t.foreground,highlight=highlights,cancel=selected(s.cancel,'cancel'),progress=cancel,cancel_color=s.cancellation_color or t.error}
  end)
  bind(parts.content,function(v) return {x=v.x,y=v.y,width=v.geometry.width,height=v.geometry.height,scale_x=v.scale,scale_y=v.scale} end)
  for i,p in ipairs(parts.paths) do bind(p,function(v) local a=v.geometry.paths[i];return {data=a and a.path or '',fill=a and (a.color or v.color) or v.color,opacity=a and 1 or 0} end) end
  for _,id in ipairs(ids) do local p=parts.by_id[id]
    bind(p.root,function(v) local b=v.geometry.by_id[id];return {x=b and b.x or 0,y=b and b.y or 0,width=b and b.width or 0,height=b and b.height or 0} end)
    bind(p.highlight,function(v) local b=v.geometry.by_id[id];local a=v.highlight[id] or {padding_x=4,padding_y=3,radius=4,border_width=1}
      return {x=-a.padding_x,y=-a.padding_y,width=b and b.width+2*a.padding_x or 0,height=b and b.height+2*a.padding_y or 0,
        fill=a.background_color or '#00000000',radius=a.radius,stroke=a.border_color or '#00000000',stroke_width=a.border_color and a.border_width or 0,opacity=b and v.highlight[id] and a.opacity or 0} end)
    bind(p.cancellation,function(v) local b=v.geometry.by_id[id];return {data=b and path{{b.x,b.y+b.height*.85},{b.x+b.width,b.y+b.height*.15}} or '',stroke=v.cancel_color,trim_end=v.progress,opacity=b and v.cancel[id] and v.progress>0 and 1 or 0} end)
  end
  return c
end
named('formula_block',function(parent,o,t)
  if o.latex~=nil then return latexFormula(parent,o,t) end
  local w,h=size(o,'width',520),size(o,'height',160)
  local px=integer(o.font_size,'formula font_size',30,256)
  local initial=R.resolve(o.terms or {});local serial,ids,flat=0,{},{}
  local n=root(parent,o,w,h);local parts={terms={},by_id={}}
  local function descriptor(a)
    if type(a)=='string' or type(a)=='number' then return {text=a} end
    assert(type(a)=='table','formula term must be text, a number, or a descriptor');return a
  end
  local function sequence(a)
    if type(a)~='table' or a.type or a.text~=nil or a.value~=nil or a.id then return {a} end
    return a
  end
  local build
  build=function(parent,a,font,depth)
    assert(depth<=12,'formula nesting exceeds 12 levels');a=descriptor(a)
    local kind=a.type or 'text';assert(kind=='text' or kind=='group' or kind=='fraction' or kind=='script' or kind=='root','unknown formula term type')
    serial=serial+1;assert(serial<=256,'formula supports at most 256 terms')
    local node={uid=serial,kind=kind,id=a.id,font=math.max(6,math.floor(font+.5)),children={}}
    if a.id then assert((type(a.id)=='string' or type(a.id)=='number') and not ids[a.id],'formula IDs must be unique');ids[a.id]=node end
    node.root=parent:group{};node.highlight=rect(node.root,-4,-3,0,0,t.warning,4,{opacity=0})
    if kind=='text' then node.text=label(node.root,'',0,0,w,h,t,node.font,o.color or t.foreground,{font_family=o.font_family or t.font_family})
    elseif kind=='group' then
      local list={};if a.left then list[#list+1]={text=a.left} end
      for _,v in ipairs(array(a.terms or {},'formula group terms')) do list[#list+1]=v end
      if a.right then list[#list+1]={text=a.right} end
      for _,v in ipairs(list) do node.children[#node.children+1]=build(node.root,v,font,depth+1) end
    elseif kind=='fraction' then
      node.children[1]=build(node.root,{type='group',terms=sequence(a.numerator or '')},font*.82,depth+1)
      node.children[2]=build(node.root,{type='group',terms=sequence(a.denominator or '')},font*.82,depth+1)
      node.rule=line(node.root,0,0,1,0,o.color or t.foreground,1.5)
    elseif kind=='script' then
      node.children[1]=build(node.root,a.base or '',font,depth+1)
      if a.sup~=nil then node.sup=#node.children+1;node.children[node.sup]=build(node.root,{type='group',terms=sequence(a.sup)},font*.62,depth+1) end
      if a.sub~=nil then node.sub=#node.children+1;node.children[node.sub]=build(node.root,{type='group',terms=sequence(a.sub)},font*.62,depth+1) end
    else
      node.children[1]=build(node.root,{type='group',terms=sequence(a.value or '')},font,depth+1)
      node.rule=line(node.root,0,0,1,0,o.color or t.foreground,1.5)
    end
    flat[node.uid]=node;if a.id then parts.by_id[a.id]=node end
    node.cancellation=node.root:path{stroke=o.cancellation_color or t.error,stroke_width=2,stroke_cap='round'}
    return node
  end
  local tree=build(n,{type='group',terms=initial},px,0);parts.content=tree.root;parts.terms=tree.children
  local cache,cacheCount={},0
  local function measure(value,font,s)
    local family=s.font_family or t.font_family;local key=family..'\0'..tostring(s.font_weight or 500)..'\0'..tostring(font)..'\0'..value
    if not cache[key] then
      if cacheCount>=256 then cache={};cacheCount=0 end
      local m=M.text.measure_text(value,{width=100000,font_size=font,font_family=family,font_weight=s.font_weight or 500,wrap='none'})
      local h=math.max(font*1.2,m.height or 0);local top,bottom=0,h
      if not value:find('\n',1,true) then
        local ink=M.text.shapes(value,{font_size=math.max(1,math.floor(font+.5)),font_family=family,font_weight=s.font_weight or 500}).ink_bounds
        top=(h-m.height)/2+ink.y;bottom=top+ink.height
      end
      cache[key]={w=m.width or 0,h=h,ink_top=top,ink_bottom=bottom};cacheCount=cacheCount+1
    end
    return cache[key]
  end
  local c,bind=component(n,parts,o,function(s)
    assert(s.latex==nil,'formula input mode is fixed; create a LaTeX formula with latex')
    local substitutions=s.substitutions or {};assert(type(substitutions)=='table','formula substitutions must be a table')
    for id in pairs(substitutions) do assert(ids[id] and ids[id].kind=='text','substitution requires a declared text term ID') end
    assert(s.highlight_color==nil,'set highlight_style.background_color for a formula')
    local selected=formulaHighlights(s.highlight,s.highlight_style,ids,t.warning)
    local cancelled={};local cancel=s.cancel or {};if type(cancel)=='string' or type(cancel)=='number' then cancel={cancel} end
    assert(type(cancel)=='table','formula cancel must be an ID or table of IDs')
    for k,v in pairs(cancel) do local id=type(v)=='boolean' and k or v;assert(ids[id],'unknown cancelled formula ID');cancelled[id]=v~=false end
    local cancelProgress=finite(s.cancel_progress,'cancel_progress',1);assert(cancelProgress>=0 and cancelProgress<=1,'cancel_progress must be 0 to 1')
    local views={}
    local layout
    layout=function(node,a,tint)
      a=descriptor(a);local kind=a.type or 'text';assert(kind==node.kind and a.id==node.id,'formula topology and IDs are fixed')
      local highlight=node.id and selected[node.id]
      if highlight and highlight.text_color_specified then tint=highlight.text_color end
      local v={x=0,y=0,w=0,h=0,base=0,text='',data='',color=type(tint)=='string' and tint or a.color or s.color or t.foreground,highlight=highlight,font_family=s.font_family or t.font_family,font_weight=s.font_weight or 500,
        cancel=node.id and cancelled[node.id] and 1 or 0,cancel_progress=cancelProgress,cancel_color=s.cancellation_color or t.error};views[node.uid]=v
      local gap=finite(s.gap,'formula gap',node.font*.17);assert(gap>=0,'formula gap must be non-negative')
      if kind=='text' then
        local value=node.id and substitutions[node.id];if value==nil then value=a.text;if value==nil then value=a.value end end
        if value==nil then value='' end
        if type(value)=='number' then value=format(value,a) else assert(type(value)=='string','formula text must be a string or number') end
        local m=measure(value,node.font,s);v.w,v.h,v.base,v.text=m.w,m.h,m.h*.76,value;v.ink_top,v.ink_bottom=m.ink_top,m.ink_bottom
      elseif kind=='group' then
        local list={};if a.left then list[#list+1]={text=a.left} end
        for _,item in ipairs(array(a.terms or {},'formula terms')) do list[#list+1]=item end
        if a.right then list[#list+1]={text=a.right} end
        assert(#list==#node.children,'formula term count is fixed')
        local children={};local descent=0
        for i,ch in ipairs(node.children) do children[i]=layout(ch,list[i],tint);v.base=math.max(v.base,children[i].base);descent=math.max(descent,children[i].h-children[i].base) end
        for i,child in ipairs(children) do
          child.x=v.w;child.y=v.base-child.base;v.w=v.w+child.w+(i<#children and gap or 0)
          v.ink_top=math.min(v.ink_top or math.huge,child.y+child.ink_top);v.ink_bottom=math.max(v.ink_bottom or 0,child.y+child.ink_bottom)
        end;v.h=v.base+descent
      elseif kind=='fraction' then
        local upper=layout(node.children[1],{type='group',terms=sequence(a.numerator or '')},tint)
        local lower=layout(node.children[2],{type='group',terms=sequence(a.denominator or '')},tint)
        local separation=finite(a.fraction_gap or s.fraction_gap,'fraction_gap',math.max(2,node.font*.1));assert(separation>=0,'fraction_gap must be non-negative')
        local divider=upper.ink_bottom+separation
        v.w=math.max(upper.w,lower.w)+12;upper.x=(v.w-upper.w)/2;upper.y=0;lower.x=(v.w-lower.w)/2;lower.y=divider+separation-lower.ink_top
        v.h=math.max(upper.h,lower.y+lower.h);v.base=divider+node.font*.25;v.data=path{{0,divider},{v.w,divider}}
        v.ink_top,v.ink_bottom=upper.ink_top,lower.y+lower.ink_bottom
      elseif kind=='script' then
        local base=layout(node.children[1],a.base or '',tint);local above,below
        assert((a.sup~=nil)==(node.sup~=nil) and (a.sub~=nil)==(node.sub~=nil),'formula scripts are fixed')
        if node.sup then above=layout(node.children[node.sup],{type='group',terms=sequence(a.sup)},tint) end
        if node.sub then below=layout(node.children[node.sub],{type='group',terms=sequence(a.sub)},tint) end
        local rise=above and math.max(0,above.h-base.base*.45) or 0
        base.y=rise;v.base=base.base+rise;v.h=base.h+rise;v.w=base.w
        if above then above.x=base.w+2;above.y=0;v.w=math.max(v.w,above.x+above.w) end
        if below then below.x=base.w+2;below.y=v.base-node.font*.1;v.w=math.max(v.w,below.x+below.w);v.h=math.max(v.h,below.y+below.h) end
        v.ink_top,v.ink_bottom=base.y+base.ink_top,base.y+base.ink_bottom
        for _,child in ipairs(node.children) do local b=views[child.uid];v.ink_top=math.min(v.ink_top,b.y+b.ink_top);v.ink_bottom=math.max(v.ink_bottom,b.y+b.ink_bottom) end
      else
        local child=layout(node.children[1],{type='group',terms=sequence(a.value or '')},tint);child.x=node.font*.6;child.y=5
        v.w=child.x+child.w+4;v.h=child.h+5;v.base=child.base+5
        v.data=path{{0,v.h*.6},{node.font*.16,v.h*.5},{node.font*.32,v.h-3},{node.font*.53,1},{v.w,1}}
        v.ink_top,v.ink_bottom=math.min(1,child.y+child.ink_top),math.max(v.h-3,child.y+child.ink_bottom)
      end
      v.ink_top,v.ink_bottom=v.ink_top or 0,v.ink_bottom or v.h
      return v
    end
    local v=layout(tree,{type='group',terms=s.terms or {}})
    local align=s.alignment or s.text_align or 'left';assert(align=='left' or align=='center' or align=='right','invalid formula alignment')
    v.scale=s.fit and math.min(1,w/math.max(1,v.w),h/math.max(1,v.h)) or 1
    v.x=align=='right' and w-v.w*v.scale or align=='center' and (w-v.w*v.scale)/2 or 0;v.y=(h-v.h*v.scale)/2
    return views
  end)
  for _,node in ipairs(flat) do
    bind(node.root,function(v) local a=v[node.uid];return {x=a.x,y=a.y,width=a.w,height=a.h,scale_x=a.scale or 1,scale_y=a.scale or 1} end)
    bind(node.highlight,function(v) local a=v[node.uid];local s=a.highlight or {padding_x=4,padding_y=3,radius=4,border_width=1}
      return {x=-s.padding_x,y=-s.padding_y,width=a.w+2*s.padding_x,height=a.h+2*s.padding_y,fill=s.background_color or '#00000000',radius=s.radius,
        stroke=s.border_color or '#00000000',stroke_width=s.border_color and s.border_width or 0,opacity=a.highlight and s.opacity or 0} end)
    if node.text then bind(node.text,function(v) local a=v[node.uid];return {text=a.text,width=a.w+2,height=a.h,y=0,color=a.color,font_family=a.font_family,font_weight=a.font_weight} end) end
    if node.rule then bind(node.rule,function(v) local a=v[node.uid];return {data=a.data,stroke=a.color} end) end
    bind(node.cancellation,function(v) local a=v[node.uid];return {data=path{{0,a.h*.8},{a.w,a.h*.2}},stroke=a.cancel_color,trim_end=a.cancel_progress,opacity=a.cancel_progress>0 and a.cancel or 0} end)
  end
  return c
end)

-- Reordering is sampled analytically, including sort-key changes. No old frame
-- state is kept: pairwise crossings in the recent transition window determine
-- the current position, so random and reverse seeks give the same geometry.
local function positions(order,time,duration,orderAt)
  local ranks={};for i,id in ipairs(order) do ranks[id]=i end
  if duration<=0 or time<=0 then return ranks end
  local memo={[time]=ranks}
  local function rankAt(at)
    if not memo[at] then local r={};for i,id in ipairs(orderAt(at)) do r[id]=i end;memo[at]=r end
    return memo[at]
  end
  local out={}
  for _,id in ipairs(order) do
    local position=1
    for _,other in ipairs(order) do if id~=other then
      local target=ranks[other]<ranks[id] and 1 or 0;local contribution=target
      local function before(at) local r=rankAt(at);return r[id] and r[other] and r[other]<r[id] and 1 or 0 end
      local later=time
      for step=1,8 do
        local earlier=math.max(0,time-duration*step/8);local previous=before(earlier)
        if previous~=target then
          local lo,hi=earlier,later
          for _=1,14 do local middle=(lo+hi)/2;if before(middle)==target then hi=middle else lo=middle end end
          local p=clamp((time-hi)/duration);p=p*p*(3-2*p);contribution=previous+(target-previous)*p;break
        end
        later=earlier
      end
      position=position+contribution
    end end
    out[id]=position
  end
  return out
end

local function tableRows(s)
  assert(s.selected==nil,'select a table row with selected_id')
  local rows=array(s.rows or {},'table rows')
  assert(#rows<=64,'data table supports at most 64 rows')
  local order,by={},{}
  for i,row in ipairs(rows) do
    assert(type(row)=='table' and row[1]==nil,'each table row must be a record with named fields or cells')
    local id=row.id or tostring(i)
    assert((type(id)=='string' or type(id)=='number') and not by[id],'table row IDs must be unique strings or numbers')
    order[i]=id
    by[id]=row
  end
  return order,by
end
named('data_table',function(parent,o,t)
  local initial=R.resolve(o);local columns=array(initial.columns or {},'table columns');assert(#columns<=16,'data table supports at most 16 columns')
  for _,col in ipairs(columns) do assert(type(col)=='table','each table column must be a record') end
  local keys,declared=tableRows(initial)
  local w,row=size(o,'width',640),size(o,'row_height',36);assert(row>0,'table row_height must be positive')
  local visible=finite(o.visible_rows,'visible_rows',math.min(#keys,8))
  assert(visible%1==0 and visible>=0 and visible<=64,'visible_rows must be 0 to 64')
  local h=size(o,'height',row*(visible+1)+8);assert(h>=row,'table height must contain the header')
  local n=root(parent,o,w,h);local mask=n:mask{width=w,height=h,shape='Rectangle',radius=o.radius or t.radius}
  rect(mask,0,0,w,h,o.fill or t.surface,0);rect(mask,0,0,w,row+4,o.header_fill or t.surface_alt,0)
  local body=mask:clip{x=0,y=row+4,width=w,height=math.max(0,math.min(row*visible,h-row-4))}
  local parts={headers={},rows={},row_groups={},by_id={},highlights={},body=body}
  local widths,offsets={},{};local total,fixed=0,0
  for _,col in ipairs(columns) do
    if col.width then fixed=fixed+size(col,'width',0) else total=total+1 end
  end
  assert(fixed<=w,'table column widths exceed table width');local auto=total>0 and (w-fixed)/total or 0;local x=0
  for j,c in ipairs(columns) do
    widths[j]=c.width or auto;offsets[j]=x;x=x+widths[j]
    assert(widths[j]>0,'table columns must have positive width')
    parts.headers[j]=label(mask,c.title or c.key or '',offsets[j]+10,0,math.max(0,widths[j]-20),row,t,14,o.header_color or t.foreground,{text_align=c.align or 'left'})
  end
  for i,id in ipairs(keys) do
    local group=body:group{width=w,height=row};local background=rect(group,0,0,w,row,t.accent,0,{opacity=0});local cells,highlights={},{}
    for j,c in ipairs(columns) do
      highlights[j]=rect(group,offsets[j],0,widths[j],row,o.change_color or t.warning,0,{opacity=0})
      cells[j]=label(group,'',offsets[j]+10,0,math.max(0,widths[j]-20),row,t,o.font_size or 14,t.foreground,{text_align=c.align or 'left'})
    end
    line(group,8,row,w-8,row,t.border,1)
    parts.rows[i]=cells;parts.row_groups[i]=group;parts.highlights[i]=highlights
    parts.by_id[id]={root=group,cells=cells,highlights=highlights,background=background}
  end
  local function rowsOf(s)
    assert(#(s.columns or {})==#columns,'table column count is fixed')
    local order,by=tableRows(s)
    for _,id in ipairs(order) do
      assert(declared[id],'undeclared table row ID')
      local a=by[id]
      local cells={};local values=a.cells or a
      for j,col in ipairs(columns) do local key=col.key;local value
        if key then value=values[key] else value=values[j] end
        if value==nil and key then value=values[j] end
        assert(value==nil or type(value)=='string' or type(value)=='number' or type(value)=='boolean','table cells must be scalar values');cells[j]=value
      end
      by[id]={cells=cells}
    end
    local sort=s.sort
    if sort and #order>0 then
      assert(type(sort)=='table','table sort must specify column and descending');local col=sort.column or 1
      if type(col)=='string' then local found;for j,c in ipairs(columns) do if c.key==col then found=j end end;col=found end
      assert(type(col)=='number' and col%1==0 and columns[col],'unknown table sort column')
      table.sort(order,function(a,b)
        local av,bv=by[a].cells[col],by[b].cells[col];if av==bv then return tostring(a)<tostring(b) end
        if av==nil then return false elseif bv==nil then return true end
        local less=type(av)=='number' and type(bv)=='number' and av<bv or not(type(av)=='number' and type(bv)=='number') and tostring(av)<tostring(bv)
        return sort.descending and not less or not sort.descending and less
      end)
    end
    return by,order
  end
  local c,bind=component(n,parts,o,function(s,ctx,atTime)
    local by,order=rowsOf(s);local time=ctx.time or 0
    local duration=finite(s.reorder_duration,'table reorder_duration',.4);assert(duration>=0,'table reorder_duration must be non-negative')
    local old={};local function rowsAt(at) if not old[at] then local a,b=rowsOf(atTime(at));old[at]={rows=a,order=b} end;return old[at] end
    local ranks=positions(order,time,s.animate_sort==false and 0 or duration,function(at) return rowsAt(at).order end)
    local highlight=finite(s.highlight_duration,'highlight_duration',.7);assert(highlight>=0,'highlight_duration must be non-negative')
    local scroll=finite(s.scroll_offset,'table scroll_offset',0);local out={}
    for _,id in ipairs(keys) do local a=by[id];if a then
      local cells,changes={},{}
      for j,cf in ipairs(columns) do
        local value=a.cells[j]
        cells[j]=value==nil and '' or type(value)=='number' and format(value,cf) or tostring(value)
        local alpha=0
        if s.highlight_changes~=false and highlight>0 and time>0 then
          local function same(at) local rowAt=rowsAt(at).rows[id];return rowAt and rowAt.cells[j]==value end
          local start=math.max(0,time-highlight)
          if not same(start) then
            local lo,hi=start,time;for _=1,12 do local mid=(lo+hi)/2;if same(mid) then hi=mid else lo=mid end end
            alpha=.22*(1-clamp((time-hi)/highlight))
          end
        end
        changes[j]=alpha
      end
      local selected=s.selected_id==id
      out[id]={y=(ranks[id]-1-scroll)*row,cells=cells,changes=changes,selected=selected,opacity=1}
    end end
    return out
  end)
  for i,id in ipairs(keys) do
    local part=parts.by_id[id]
    bind(part.root,function(v) return {y=v[id] and v[id].y or 0,opacity=v[id] and 1 or 0} end)
    bind(part.background,function(v) return {opacity=v[id] and v[id].selected and .12 or 0} end)
    for j,cell in ipairs(part.cells) do
      bind(cell,function(v) local a=v[id];return {text=a and a.cells[j] or '',color=a and a.selected and t.accent or (columns[j].color or t.foreground)} end)
      bind(part.highlights[j],function(v) return {opacity=v[id] and v[id].changes[j] or 0} end)
    end
  end
  return c
end)

end
