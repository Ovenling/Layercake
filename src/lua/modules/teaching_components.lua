
return function(M,H)
local R=H.R
local named,finite,size,rect,label,line,root,component=H.named,H.finite,H.size,H.rect,H.label,H.line,H.root,H.component
local clamp,integer=H.clamp,H.integer
local function positive(v,k,d) v=finite(v,k,d);assert(v>0,k..' must be positive');return v end
local function nonnegative(v,k,d) v=finite(v,k,d);assert(v>=0,k..' must be nonnegative');return v end
local function records(v,k,limit)
  assert(type(v)=='table',k..' must be an array');local out,seen={},{}
  for i,a in ipairs(v) do
    if type(a)~='table' then a={value=a} end
    local b={};for key,value in pairs(a) do b[key]=value end;b.id=a.id or tostring(i)
    assert((type(b.id)=='string' or type(b.id)=='number') and not seen[b.id],k..' IDs must be unique strings or numbers')
    seen[b.id]=true;out[i]=b
  end
  assert(#out<=(limit or 128),k..' exceeds capacity');return out
end
local function ids(a) local out={};for i,v in ipairs(a) do out[i]=v.id end;return out end
local function index(a,keys,k)
  local allowed,out={},{};for _,id in ipairs(keys) do allowed[id]=true end
  for _,v in ipairs(a) do assert(allowed[v.id],k..' cannot introduce IDs');out[v.id]=v end;return out
end
local function fixed(s,o,w,h)
  assert(s.width==nil or s.width==w,'component width is fixed');assert(s.height==nil or s.height==h,'component height is fixed')
end
local colors={}
local function color(v,default)
  v=v or default;assert(type(v)=='string','color must be a string')
  if not colors[v] then colors[v]=M.text._math_color(v) end;return colors[v]
end
local function clock(s,ctx) return finite(s.time,'time',ctx.time or 0)-finite(s.time_offset,'time_offset',0) end
local function ease(p,kind)
  p=clamp(p);kind=kind or 'ease_in_out'
  assert(kind=='linear' or kind=='ease_in_out' or kind=='ease_out','unsupported easing')
  return kind=='linear' and p or kind=='ease_out' and 1-(1-p)^3 or p*p*(3-2*p)
end
local function progress(time,at,duration,animate)
  if animate==false or at==nil then return 1 end
  at=nonnegative(at,'at',0);duration=nonnegative(duration,'duration',.6)
  return duration==0 and (time>=at and 1 or 0) or clamp((time-at)/duration)
end
local function lerp(a,b,p) return a+(b-a)*p end
local function path(points,closed)
  local out={};for i,p in ipairs(points) do out[i]=(i==1 and 'M %g %g' or 'L %g %g'):format(p[1],p[2]) end
  return table.concat(out,' ')..(closed and ' Z' or '')
end
local function circle(x,y,r) return ('M %g %g A %g %g 0 1 0 %g %g A %g %g 0 1 0 %g %g Z'):format(x-r,y,r,r,x+r,y,r,r,x-r,y) end
-- Labels always clear construction geometry; a background is explicit styling.
local labelMetrics,labelMetricCount={},0
local function labelStyle(s,t)
  local padding=nonnegative(s.label_padding,'label_padding',3)
  return {padding=padding,
    color=color(s.point_outline_color or s.background_color,t.background),
    point_width=nonnegative(s.point_outline_width,'point_outline_width',2),
    background=H.label_background(s,padding,padding)}
end
local function makeLabel(parent,p,w,h,t,px,ink)
  p.label=label(parent,'',0,0,w,h,t,px,ink,{text_align='center'})
end
local function labelOpacity(a)
  return a and (a.label_opacity or a.opacity) or 0
end
local function bindLabel(bind,p,get,w,h,px,default)
  bind(p.label,function(v)
    local a=get(v)
    local b=v.label_style.background
    return {x=a and a.x or 0,y=a and a.y or 0,width=w,text=a and a.text or '',
      color=a and a.color or default,opacity=labelOpacity(a),font_family=v.family,
      background_color=b.background_color,background_radius=b.background_radius,
      background_padding_x=b.background_padding_x,background_padding_y=b.background_padding_y}
  end)
end
local function labelBox(v,a,w,h,px)
    local style=v.label_style;local text=a and a.text or ''
    local box
    if text:find('%S') and labelOpacity(a)>0 then
      local key=v.family..'\0'..px..'\0'..text
      if not labelMetrics[key] then
        if labelMetricCount>=512 then labelMetrics={};labelMetricCount=0 end
        local m=M.text.measure_text(text,{width=100000,font_size=px,font_family=v.family,font_weight=500,wrap='none'})
        local left,top,right,bottom=math.huge,math.huge,-math.huge,-math.huge
        for i,line in ipairs(m.lines) do
          local shape=M.text.shapes(line,{font_size=px,font_family=v.family,font_weight=500});local ink=shape.ink_bounds
          if ink.width>0 and ink.height>0 then
            local width=#m.lines==1 and m.width or M.text.measure_text(line,{width=100000,font_size=px,font_family=v.family,font_weight=500,wrap='none'}).width
            local x,y=ink.x-width/2,ink.y+(i-1)*m.line_height
            left,top,right,bottom=math.min(left,x),math.min(top,y),math.max(right,x+ink.width),math.max(bottom,y+ink.height)
          end
        end
        labelMetrics[key]={width=m.width,height=m.height,line_height=m.line_height,ink=left<math.huge and {x=left,y=top,width=right-left,height=bottom-top} or {x=0,y=0,width=0,height=0}}
        labelMetricCount=labelMetricCount+1
      end
      local m=labelMetrics[key];local ink=m.ink;local pad=style.padding
      box={x=a.x+w/2+ink.x-pad,y=a.y+(h-m.height)/2+ink.y-pad,
        width=ink.width+2*pad,height=ink.height+2*pad}
      if style.background.background_color~='#00000000' then
        -- Clear the full font box too, so rounded corners expose the scene.
        local left=math.min(box.x,a.x+(w-m.width)/2-pad)
        local leading=(m.line_height-m.line_height/1.15)/2
        local top=math.min(box.y,a.y+(h-m.height)/2-leading-pad)
        local right=math.max(box.x+box.width,a.x+(w+m.width)/2+pad)
        local bottom=math.max(box.y+box.height,a.y+(h+m.height)/2+pad)
        box={x=left,y=top,width=right-left,height=bottom-top}
      end
    end
    return box
end
local function addLabelBoxes(boxes,v,items,w,h,px)
  for _,a in pairs(items) do local box=labelBox(v,a,w,h,px);if box then boxes[#boxes+1]=box end end
end
local function cut(data,boxes,progress)
  return M.geometry._path_rect_gaps(data,boxes,progress)
end

-- Term ownership comes from cached native outlines, not raster crops.
named('math_transform',function(parent,o,t)
  local w,h=size(o,'width',640),size(o,'height',200)
  local default={{id='first',latex='x',at=0}}
  local initial=records(R.resolve(o.steps or default),'math steps',16);assert(#initial>0,'math_transform needs a step')
  local stepIds=ids(initial);local capacity=integer(o.path_capacity,'path_capacity',8,96)
  local cache,cacheCount={},0
  local function geometry(a,s)
    assert(type(a.latex)=='string','math step needs latex');local px=positive(s.font_size,'font_size',40)
    assert(px<=256,'font_size exceeds 256');assert(s.display==nil or type(s.display)=='boolean','display must be boolean')
    local key=tostring(px)..'\0'..tostring(s.display~=false)..'\0'..a.latex
    if not cache[key] then
      if cacheCount>=64 then cache={};cacheCount=0 end
      cache[key]=M.text.latex(a.latex,{font_size=px,display=s.display~=false,separate_terms=true});cacheCount=cacheCount+1
    end
    return cache[key]
  end
  local declared={};for _,a in ipairs(initial) do for _,seg in ipairs(geometry(a,R.resolve(o)).segments) do declared[seg.id]=true end end
  declared['']=true;local keys={};for id in pairs(declared) do keys[#keys+1]=id end;table.sort(keys)
  assert(#keys<=33 and #keys*capacity*2<=1024,'math_transform exceeds term/path capacity')
  local n=root(parent,o,w,h);local parts={content=n:clip{width=w,height=h},terms={},by_id={}}
  for _,id in ipairs(keys) do local p={from={root=parts.content:group{},paths={}},to={root=parts.content:group{},paths={}}}
    for _,side in ipairs{p.from,p.to} do for i=1,capacity do side.paths[i]=side.root:path{stroke_width=0} end end
    parts.terms[#parts.terms+1]=p;parts.by_id[id]=p
  end
  local c,bind=component(n,parts,o,function(s,ctx)
    fixed(s,o,w,h);assert(s.path_capacity==nil or s.path_capacity==capacity,'path_capacity is fixed')
    local steps=records(s.steps or default,'math steps',16);index(steps,stepIds,'math steps');assert(#steps==#initial,'math step count is fixed')
    for i,a in ipairs(steps) do assert(a.id==stepIds[i],'math step order is fixed') end
    local frames={};local lastEnd=-math.huge;local time=clock(s,ctx)
    for i,a in ipairs(steps) do
      local g=geometry(a,s);local by={};for _,seg in ipairs(g.segments) do assert(declared[seg.id],'math term IDs must be declared initially');assert(#seg.paths<=capacity,'math term exceeds path_capacity');by[seg.id]=seg end
      local at=nonnegative(a.at,'step at',(i-1)*1.5);local duration=nonnegative(a.duration,'step duration',s.duration or .8)
      assert(i==1 or at+1e-9>=lastEnd,'math steps cannot overlap');lastEnd=i==1 and at or at+duration
      local noteH=s.show_note==false and 0 or 34;assert(w>16 and h>noteH+12,'math bounds too small');local scale=s.fit==false and 1 or math.min(1,(w-16)/math.max(1,g.width),(h-noteH-12)/math.max(1,g.height))
      local align=s.alignment or 'center';assert(align=='left' or align=='center' or align=='right','invalid alignment')
      frames[i]={g=g,segments=by,scale=scale,x=align=='left' and 8 or align=='right' and w-8-g.width*scale or (w-g.width*scale)/2,y=(h-noteH-g.height*scale)/2,at=at,duration=duration,note=a.note or a.label or ''}
    end
    local before,after,p=frames[1],frames[1],1
    for i=2,#frames do if s.animate==false or time>=frames[i].at then
      before,after=frames[i-1],frames[i];p=ease(progress(time,after.at,after.duration,s.animate),s.easing)
    end end
    if s.progress~=nil then assert(#frames==2,'manual progress requires exactly two steps');before,after=frames[1],frames[2];p=ease(finite(s.progress,'progress'),s.easing) end
    local out={terms={},note=tostring(after.note),note_opacity=s.show_note==false and 0 or 1,color=color(s.color,t.foreground),family=s.font_family or t.font_family}
    for _,id in ipairs(keys) do
      local a,b=before.segments[id],after.segments[id];local same=a and b and a.signature==b.signature
      local function center(f,seg) return seg and {f.x+(seg.bounds.x+seg.bounds.width/2)*f.scale,f.y+(seg.bounds.y+seg.bounds.height/2)*f.scale} end
      local from,to=center(before,a),center(after,b);from=from or to or {0,0};to=to or from
      local target={lerp(from[1],to[1],p),lerp(from[2],to[2],p)};local scale=lerp(before.scale,after.scale,p)
      local function pose(seg,frame,opacity)
        return {x=seg and target[1]-(seg.bounds.x+seg.bounds.width/2)*scale or 0,y=seg and target[2]-(seg.bounds.y+seg.bounds.height/2)*scale or 0,
          width=frame.g.width,height=frame.g.height,scale=scale,opacity=seg and opacity or 0,paths=seg and seg.paths or {}}
      end
      out.terms[id]={from=pose(a,before,same and 1 or 1-p),to=pose(b,after,same and 0 or p)}
    end
    return out
  end)
  for _,id in ipairs(keys) do for _,side in ipairs{'from','to'} do local p=parts.by_id[id][side]
    bind(p.root,function(v) local a=v.terms[id][side];return {x=a.x,y=a.y,width=a.width,height=a.height,scale_x=a.scale,scale_y=a.scale,opacity=a.opacity} end)
    for i,node in ipairs(p.paths) do bind(node,function(v) local a=v.terms[id][side].paths[i];return {data=a and a.path or '',fill=a and (a.color or v.color) or v.color,opacity=a and 1 or 0} end) end
  end end
  parts.note=label(n,'',8,h-32,w-16,28,t,14,t.muted,{text_align='center'})
  bind(parts.note,function(v) return {text=v.note,font_family=v.family,opacity=v.note_opacity} end)
  return c
end)

named('number_line',function(parent,o,t)
  local w,h=size(o,'width',640),size(o,'height',220);local tickCount=integer(o.tick_count,'tick_count',11,65);assert(tickCount>=2,'number line needs two ticks')
  local pointKeys=ids(records(R.resolve(o.points or {{id='value',value=0}}),'number line points',64))
  local intervalKeys=ids(records(R.resolve(o.intervals or {}),'number line intervals',32));local jumpKeys=ids(records(R.resolve(o.jumps or {}),'number line jumps',32))
  local n=root(parent,o,w,h);local parts={content=n:clip{width=w,height=h},ticks={},points={},by_id={},intervals={},intervals_by_id={},jumps={},jumps_by_id={}}
  parts.axis=line(parts.content,0,0,1,0,t.border,2);parts.arrows=parts.content:path{stroke=t.border,stroke_width=2}
  for i=1,tickCount do parts.ticks[i]={line=line(parts.content,0,0,0,1,t.border,1)} end
  for _,id in ipairs(intervalKeys) do local p={line=line(parts.content,0,0,1,0,t.accent,6),start=parts.content:path{},finish=parts.content:path{}};parts.intervals[#parts.intervals+1]=p;parts.intervals_by_id[id]=p end
  for _,id in ipairs(jumpKeys) do local p={line=parts.content:path{stroke=t.info,stroke_width=2,stroke_cap='round'},arrow=parts.content:path{stroke=t.info,stroke_width=2}};parts.jumps[#parts.jumps+1]=p;parts.jumps_by_id[id]=p end
  for _,id in ipairs(pointKeys) do local p={point=parts.content:path{}};parts.points[#parts.points+1]=p;parts.by_id[id]=p end
  parts.labels=parts.content:group{}
  for _,p in ipairs(parts.ticks) do makeLabel(parts.labels,p,70,24,t,12,t.muted) end
  for _,p in ipairs(parts.intervals) do makeLabel(parts.labels,p,200,25,t,14,t.accent) end
  for _,p in ipairs(parts.jumps) do makeLabel(parts.labels,p,160,24,t,13,t.info) end
  for _,p in ipairs(parts.points) do makeLabel(parts.labels,p,100,26,t,15,t.foreground) end
  local c,bind=component(n,parts,o,function(s,ctx)
    fixed(s,o,w,h);assert(s.tick_count==nil or s.tick_count==tickCount,'tick_count is fixed')
    local lo,hi=finite(s.min,'min',-5),finite(s.max,'max',5);assert(hi>lo,'number line max must exceed min')
    local pad=nonnegative(s.padding,'padding',28);assert(w>2*pad and h>=120,'number line bounds too small');local y=finite(s.axis_y,'axis_y',h*.6);assert(y>=30 and y<=h-45,'axis_y leaves no label space')
    local function x(a) return pad+(finite(a,'number line value')-lo)/(hi-lo)*(w-2*pad) end
    local out={ticks={},points={},intervals={},jumps={},axis=path{{pad,y},{w-pad,y}},arrows=path{{pad+6,y-4},{pad,y},{pad+6,y+4}}..' '..path{{w-pad-6,y-4},{w-pad,y},{w-pad-6,y+4}},color=color(s.axis_color,t.border),family=s.font_family or t.font_family,label_style=labelStyle(s,t)}
    for i=1,tickCount do local v=lo+(hi-lo)*(i-1)/(tickCount-1);local at=x(v);out.ticks[i]={data=path{{at,y-5},{at,y+5}},x=at-35,y=y+9,text=s.format_tick and tostring(s.format_tick(v)) or H.format(v,{decimals=s.decimals or 1,grouping=false}),color=t.muted,opacity=1} end
    local points=records(s.points or {{id='value',value=0}},'number line points',64);index(points,pointKeys,'number line points')
    for _,a in ipairs(points) do local v=finite(a.value,'point value',0);local at=x(v);local r=positive(a.radius,'point radius',5);out.points[a.id]={data=circle(at,y,r),x=at-50,y=y+34,text=tostring(a.label or H.format(v,{decimals=s.decimals or 1,grouping=false})),color=color(a.color,t.accent),opacity=a.visible==false and 0 or 1} end
    local intervals=records(s.intervals or {},'number line intervals',32);index(intervals,intervalKeys,'number line intervals')
    for _,a in ipairs(intervals) do local start,finish=finite(a.from,'interval from'),finite(a.to,'interval to');assert(finish>=start,'interval is inverted');local l,r=x(start),x(finish);local iy=y-nonnegative(a.offset_y,'interval offset',16)
      out.intervals[a.id]={data=path{{l,iy},{r,iy}},start=circle(l,iy,5),finish=circle(r,iy,5),start_fill=a.closed_start==false and color(s.background_color,t.background) or color(a.color,t.accent),finish_fill=a.closed_end==false and color(s.background_color,t.background) or color(a.color,t.accent),x=(l+r)/2-100,y=iy-30,text=tostring(a.label or ''),color=color(a.color,t.accent),opacity=a.visible==false and 0 or 1}
    end
    local jumps=records(s.jumps or {},'number line jumps',32);index(jumps,jumpKeys,'number line jumps')
    for _,a in ipairs(jumps) do local l,r=x(a.from),x(a.to);local peak=positive(a.height,'jump height',45);local time=clock(s,ctx);local p=progress(time,a.at,a.duration,s.animate);if a.progress~=nil then p=clamp(finite(a.progress,'jump progress')) end
      local points={};for i=0,48 do local u=i/48;points[#points+1]={lerp(l,r,u),y-4-4*peak*u*(1-u)} end
      local u=p;local px,py=lerp(l,r,u),y-4-4*peak*u*(1-u);local dx,dy=r-l,-4*peak*(1-2*u);local len=math.sqrt(dx*dx+dy*dy);local arrow='';if len>1e-9 then dx,dy=dx/len,dy/len;arrow=path{{px-7*dx-4*dy,py-7*dy+4*dx},{px,py},{px-7*dx+4*dy,py-7*dy-4*dx}} end
      out.jumps[a.id]={data=path(points),arrow=arrow,progress=p,opacity=a.visible==false and 0 or p>0 and 1 or 0,label_opacity=a.visible==false and 0 or p,x=(l+r)/2-80,y=y-peak-32,text=tostring(a.label or ''),color=color(a.color,t.info)}
    end
    local boxes={}
    addLabelBoxes(boxes,out,out.ticks,70,24,12);addLabelBoxes(boxes,out,out.points,100,26,15)
    addLabelBoxes(boxes,out,out.intervals,200,25,14);addLabelBoxes(boxes,out,out.jumps,160,24,13)
    out.axis=cut(out.axis,boxes);out.arrows=cut(out.arrows,boxes)
    for _,a in pairs(out.ticks) do a.data=cut(a.data,boxes) end
    for _,a in pairs(out.intervals) do a.data=cut(a.data,boxes) end
    for _,a in pairs(out.jumps) do a.data=cut(a.data,boxes,a.progress);a.arrow=cut(a.arrow,boxes) end
    return out
  end)
  bind(parts.axis,function(v) return {data=v.axis,stroke=v.color} end);bind(parts.arrows,function(v) return {data=v.arrows,stroke=v.color} end)
  for i,p in ipairs(parts.ticks) do bind(p.line,function(v) return {data=v.ticks[i].data,stroke=v.color} end);bindLabel(bind,p,function(v)return v.ticks[i]end,70,24,12,t.muted) end
  for _,id in ipairs(pointKeys) do local p=parts.by_id[id];bind(p.point,function(v) local a=v.points[id];return {data=a and a.data or '',fill=a and a.color or t.accent,stroke=v.label_style.color,stroke_width=v.label_style.point_width,opacity=a and a.opacity or 0} end);bindLabel(bind,p,function(v)return v.points[id]end,100,26,15,t.accent) end
  for _,id in ipairs(intervalKeys) do local p=parts.intervals_by_id[id]
    bind(p.line,function(v) local a=v.intervals[id];return {data=a and a.data or '',stroke=a and a.color or t.accent,opacity=a and a.opacity or 0} end)
    for _,side in ipairs{'start','finish'} do bind(p[side],function(v) local a=v.intervals[id];return {data=a and a[side] or '',fill=a and a[side..'_fill'] or t.background,stroke=a and a.color or t.accent,stroke_width=2,opacity=a and a.opacity or 0} end) end
    bindLabel(bind,p,function(v)return v.intervals[id]end,200,25,14,t.accent)
  end
  for _,id in ipairs(jumpKeys) do local p=parts.jumps_by_id[id]
    bind(p.line,function(v) local a=v.jumps[id];return {data=a and a.data or '',stroke=a and a.color or t.info,trim_end=1,opacity=a and a.opacity or 0} end)
    bind(p.arrow,function(v) local a=v.jumps[id];return {data=a and a.arrow or '',stroke=a and a.color or t.info,opacity=a and a.opacity or 0} end)
    bindLabel(bind,p,function(v)return v.jumps[id]end,160,24,13,t.info)
  end
  return c
end)

named('geometry_board',function(parent,o,t)
  local w,h=size(o,'width',640),size(o,'height',360)
  local defaults={{id='A',x=0,y=0},{id='B',x=1,y=0},{id='C',x=.5,y=.8}}
  local initial=records(R.resolve(o.points or defaults),'geometry points',64);local pointKeys=ids(initial)
  -- Construction order is also paint order where strokes overlap.
  local kinds={'segments','circles','angles','perpendiculars'}
  local limits={segments=128,circles=32,angles=32,perpendiculars=32};local fixedKeys={}
  for _,k in ipairs(kinds) do fixedKeys[k]=ids(records(R.resolve(o[k] or {}),'geometry '..k,limits[k])) end
  local n=root(parent,o,w,h);local parts={content=n:clip{width=w,height=h},points={},by_id={},segments={},circles={},angles={},perpendiculars={},grid={}}
  for i=1,22 do parts.grid[i]=line(parts.content,0,0,1,1,t.border,1) end
  for _,k in ipairs(kinds) do parts[k..'_by_id']={};for _,id in ipairs(fixedKeys[k]) do local p={line=parts.content:path{stroke=t.accent,stroke_width=2}}
    if k=='perpendiculars' then p.marker=parts.content:path{stroke=t.warning,stroke_width=2} end
    parts[k][#parts[k]+1]=p;parts[k..'_by_id'][id]=p
  end end
  for _,id in ipairs(pointKeys) do local p={point=parts.content:path{}};parts.points[#parts.points+1]=p;parts.by_id[id]=p end
  parts.labels=parts.content:group{}
  for _,k in ipairs(kinds) do for _,p in ipairs(parts[k]) do makeLabel(parts.labels,p,110,24,t,13,t.foreground) end end
  for _,p in ipairs(parts.points) do makeLabel(parts.labels,p,70,24,t,15,t.foreground) end
  local c,bind=component(n,parts,o,function(s,ctx)
    fixed(s,o,w,h);local pad=nonnegative(s.padding,'padding',34);assert(w>2*pad and h>2*pad,'geometry bounds too small')
    local xmin,xmax=finite(s.x_min,'x_min',-.2),finite(s.x_max,'x_max',1.2);local ymin,ymax=finite(s.y_min,'y_min',-.2),finite(s.y_max,'y_max',1)
    assert(xmax>xmin and ymax>ymin,'geometry ranges must be positive');local scale=math.min((w-2*pad)/(xmax-xmin),(h-2*pad)/(ymax-ymin));local ox=(w-scale*(xmax-xmin))/2;local oy=(h-scale*(ymax-ymin))/2
    local function xy(x,y) return {ox+(x-xmin)*scale,h-oy-(y-ymin)*scale} end
    local ps=records(s.points or defaults,'geometry points',64);local lookup=index(ps,pointKeys,'geometry points');local mapped={}
    for _,a in ipairs(ps) do mapped[a.id]=xy(finite(a.x,'point x',0),finite(a.y,'point y',0)) end
    local function pt(id) assert(lookup[id],'geometry references an omitted/unknown point');return mapped[id] end
    local out={points={},grid={},show_grid=s.grid==true,family=s.font_family or t.font_family,label_style=labelStyle(s,t)};for _,k in ipairs(kinds) do out[k]={} end
    for i=0,10 do local x=xmin+(xmax-xmin)*i/10;local y=ymin+(ymax-ymin)*i/10;out.grid[i+1]=path{xy(x,ymin),xy(x,ymax)};out.grid[i+12]=path{xy(xmin,y),xy(xmax,y)} end
    for _,a in ipairs(ps) do local p=mapped[a.id];out.points[a.id]={data=circle(p[1],p[2],positive(a.radius,'point radius',4)),x=p[1]-35+finite(a.label_dx,'label_dx',0),y=p[2]-30+finite(a.label_dy,'label_dy',0),text=tostring(a.label or a.id),color=color(a.color,t.foreground),opacity=a.visible==false and 0 or 1} end
    local function base(a,data,x,y,text,default)
      local p=a.progress~=nil and clamp(finite(a.progress,'construction progress')) or progress(clock(s,ctx),a.at,a.duration,s.animate)
      return {data=data,x=x-55,y=y-14,text=tostring(a.label or text or ''),color=color(a.color,default or t.accent),width=positive(a.line_width,'line_width',2),progress=p,opacity=a.visible==false and 0 or p>0 and 1 or 0,dashed=a.dashed==true}
    end
    for _,k in ipairs(kinds) do local current=records(s[k] or {},'geometry '..k,limits[k]);index(current,fixedKeys[k],'geometry '..k)
      for _,a in ipairs(current) do local view
        if k=='segments' then local p,q=pt(a.from),pt(a.to);view=base(a,path{p,q},(p[1]+q[1])/2,(p[2]+q[2])/2-10,'')
        elseif k=='circles' then local p=pt(a.center);local r;if a.through then local q=pt(a.through);r=math.sqrt((q[1]-p[1])^2+(q[2]-p[2])^2) else r=positive(a.radius,'circle radius',.25)*scale end
          assert(r>0,'circle needs a positive radius');view=base(a,circle(p[1],p[2],r),p[1],p[2]-r-14,'',t.info)
        elseif k=='angles' then local p,v,q=pt(a.from),pt(a.vertex),pt(a.to);local dx1,dy1=p[1]-v[1],p[2]-v[2];local dx2,dy2=q[1]-v[1],q[2]-v[2]
          assert(dx1*dx1+dy1*dy1>1e-12 and dx2*dx2+dy2*dy2>1e-12,'angle rays must be nonzero')
          local start,finish=math.atan(dy1,dx1),math.atan(dy2,dx2);local sweep=(finish-start+math.pi)%(2*math.pi)-math.pi
          if a.reflex then sweep=sweep>0 and sweep-2*math.pi or sweep+2*math.pi end
          local radius=positive(a.radius,'angle radius',24);local points={};for i=0,64 do local angle=start+sweep*i/64;points[#points+1]={v[1]+radius*math.cos(angle),v[2]+radius*math.sin(angle)} end
          local mid=start+sweep/2;view=base(a,path(points),v[1]+(radius+25)*math.cos(mid),v[2]+(radius+25)*math.sin(mid),H.format(math.abs(sweep)*180/math.pi,{decimals=a.decimals or 0,grouping=false})..'°',t.warning)
        else local p,u,v=pt(a.from),pt(a.line_from),pt(a.line_to);local dx,dy=v[1]-u[1],v[2]-u[2];local norm=dx*dx+dy*dy;assert(norm>1e-12,'projection line must be nonzero')
          local ratio=((p[1]-u[1])*dx+(p[2]-u[2])*dy)/norm;local foot={u[1]+ratio*dx,u[2]+ratio*dy};local len=math.sqrt(norm);local nx,ny=(p[1]-foot[1]),(p[2]-foot[2]);local height=math.sqrt(nx*nx+ny*ny)
          view=base(a,path{p,foot},foot[1],foot[2]+25,'',t.info);view.marker=''
          if height>1e-9 then dx,dy=dx/len*9,dy/len*9;nx,ny=nx/height*9,ny/height*9;view.marker=path{{foot[1]+dx,foot[2]+dy},{foot[1]+dx+nx,foot[2]+dy+ny},{foot[1]+nx,foot[2]+ny}} end
        end
        out[k][a.id]=view
      end
    end
    local boxes={};addLabelBoxes(boxes,out,out.points,70,24,15)
    for _,k in ipairs(kinds) do addLabelBoxes(boxes,out,out[k],110,24,13) end
    for i,data in ipairs(out.grid) do out.grid[i]=cut(data,boxes) end
    for _,k in ipairs(kinds) do for _,a in pairs(out[k]) do
      a.data=cut(a.data,boxes,a.progress);if a.marker then a.marker=cut(a.marker,boxes) end
    end end
    return out
  end)
  for i,node in ipairs(parts.grid) do bind(node,function(v) return {data=v.grid[i],opacity=v.show_grid and .2 or 0} end) end
  for _,id in ipairs(pointKeys) do local p=parts.by_id[id];bind(p.point,function(v) local a=v.points[id];return {data=a and a.data or '',fill=a and a.color or t.foreground,stroke=v.label_style.color,stroke_width=v.label_style.point_width,opacity=a and a.opacity or 0} end);bindLabel(bind,p,function(v)return v.points[id]end,70,24,15,t.foreground) end
  for _,k in ipairs(kinds) do for _,id in ipairs(fixedKeys[k]) do local p=parts[k..'_by_id'][id]
    bind(p.line,function(v) local a=v[k][id];return {data=a and a.data or '',stroke=a and a.color or t.accent,stroke_width=a and a.width or 2,stroke_dash=a and a.dashed and {5,4} or {},trim_end=1,opacity=a and a.opacity or 0} end)
    bindLabel(bind,p,function(v)return v[k][id]end,110,24,13,t.foreground)
    if p.marker then bind(p.marker,function(v) local a=v[k][id];return {data=a and a.marker or '',stroke=a and a.color or t.info,opacity=a and a.opacity or 0} end) end
  end end
  return c
end)


end
