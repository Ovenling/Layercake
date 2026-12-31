
return function(M,H)
local R=H.R
local named,finite,rect,label,root,component=H.named,H.finite,H.rect,H.label,H.root,H.component
local function positive(v,name,default) v=finite(v,name,default);assert(v>0,name..' must be positive');return v end
local function list(v,name,limit)
  assert(type(v)=='table',name..' must be a dense array');assert(#v<=(limit or 64),name..' exceeds capacity')
  local length,count=#v,0
  for k in pairs(v) do assert(type(k)=='number' and k%1==0 and k>=1 and k<=length,name..' must be a dense array');count=count+1 end
  assert(count==length,name..' must be a dense array')
  return v
end
local function records(v,name)
  local out,seen={},{}
  for i,a in ipairs(list(v or {},name)) do
    assert(type(a)=='table',name..' entries must be records');local id=a.id or tostring(i)
    assert((type(id)=='string' or type(id)=='number') and not seen[id],name..' IDs must be unique strings or numbers')
    if type(id)=='number' then finite(id,name..' ID') end
    seen[id]=true;local b={};for k,x in pairs(a) do b[k]=x end;b.id=id;b.label=tostring(a.label or id);out[i]=b
  end;return out
end
local function ids(items) local out={};for i,a in ipairs(items) do out[i]=a.id end;return out end
local function lookup(items,keys,name)
  local indexed=H.indexById(items,keys,name);local out={};for id,a in pairs(indexed) do out[id]=a.item end;return out
end
local function dimensions(o)
  local w,h=positive(R.resolve(o.width),'width',560),positive(R.resolve(o.height),'height',320)
  assert(w>=160 and h>=100,'component bounds must be at least 160 by 100');return w,h
end
local function fixed(s,w,h)
  assert(s.width==nil or s.width==w,'width is fixed');assert(s.height==nil or s.height==h,'height is fixed')
end
local function domain(s,lo,hi)
  local a,b=finite(s.min,'min',lo),finite(s.max,'max',hi)
  if a==b and s.min==nil and s.max==nil then b=a+1 end
  assert(b>a,'max must exceed min');finite(b-a,'domain span');return a,b
end
local function palette(s,t)
  local p=list(H.palette(s,t),'colors',32);assert(#p>0,'colors cannot be empty');return p
end
local function font(s,t) return s.font_family or t.font_family end
local function textfit(value,w,h,px,s,t)
  px=math.max(1,math.floor(px))
  local fitted=M.text.fit_text(tostring(value),{width=math.max(1,w),height=math.max(1,h),min_font_size=math.min(10,px),max_font_size=px,font_family=font(s,t),max_lines=1,wrap='none'})
  return fitted.text,fitted.font_size
end
local function path(x1,y1,x2,y2) return ('M %g %g L %g %g'):format(x1,y1,x2,y2) end
local function selection(s,keys)
  if s.selected_id==nil then return end
  for _,id in ipairs(keys) do if s.selected_id==id then return end end;error('selected_id must be declared')
end
local function opacity(s,id) return (s.selected_id==nil or s.selected_id==id) and 1 or .3 end
-- Separate stem and paired endpoint encodings share the same signed value axis.
local function horizontal(parent,o,t,paired)
  local w,h=dimensions(o);local initial=records(R.resolve(o.items or {}),'items');local keys=ids(initial)
  local n=root(parent,o,w,h);local content=n:clip{width=w,height=h}
  local parts={content=content,items={},by_id={},ticks={},baseline=content:path{stroke=t.border,stroke_width=1}}
  for i=1,5 do parts.ticks[i]=label(content,'',0,h-22,1,20,t,10,t.muted,{text_align='center'}) end
  for i,a in ipairs(initial) do
    local p={label=label(content,'',0,0,1,20,t,13,t.foreground),value=label(content,'',0,0,1,20,t,12,t.muted,{text_align='right'})}
    if paired then p.connector=content:path{stroke_width=3,stroke_cap='round'};p.from_dot=content:ellipse{width=10,height=10};p.to_dot=content:ellipse{width=10,height=10}
    else p.stem=content:path{stroke_width=3,stroke_cap='round'};p.dot=content:ellipse{width=12,height=12} end
    parts.items[i]=p;parts.by_id[a.id]=p
  end
  local c,bind=component(n,parts,o,function(s)
    fixed(s,w,h);selection(s,keys)
    local items=records(s.items or {},'items');lookup(items,keys,'items');local lo,hi=0,0
    for _,a in ipairs(items) do
      if paired then a.from=finite(a.from,'from');a.to=finite(a.to,'to');lo=math.min(lo,a.from,a.to);hi=math.max(hi,a.from,a.to)
      else a.value=finite(a.value,'value');lo=math.min(lo,a.value);hi=math.max(hi,a.value) end
    end
    lo,hi=domain(s,lo,hi);local colors=palette(s,t)
    local left,right,top,bottom=math.min(120,w*.26),w-math.min(76,w*.2),16,h-30
    local function x(v) return left+H.clamp((v-lo)/(hi-lo))*(right-left) end
    local row=(bottom-top)/math.max(1,#items);local out={items={},baseline=path(x(0),top,x(0),bottom),ticks={},family=font(s,t)}
    for i=1,5 do local value=lo+(hi-lo)*(i-1)/4;out.ticks[i]={x=x(value)-24,text=H.format(value,s)} end
    for i,a in ipairs(items) do
      local y=top+(i-.5)*row;local color=a.color or s.color or colors[(i-1)%#colors+1]
      local av,bv=paired and a.from or 0,paired and a.to or a.value;local ax,bx=x(av),x(bv)
      local txt,px=textfit(a.label,left-12,math.min(24,row),13,s,t)
      local value=paired and H.format(a.from,s)..' → '..H.format(a.to,s) or H.format(a.value,s)
      local vt,vpx=textfit(value,w-right-8,math.min(24,row),12,s,t)
      out.items[a.id]={x=ax,to=bx,y=y,line=path(ax,y,bx,y),label=txt,font=px,value=vt,value_font=vpx,color=color,from_color=a.from_color or s.from_color or t.muted,to_color=a.to_color or s.to_color or color,alpha=opacity(s,a.id),label_alpha=row>=12 and 1 or 0,show=s.show_values~=false and row>=12 and 1 or 0,left=left,right=right}
    end;return out
  end)
  bind(parts.baseline,function(v) return {data=v.baseline} end)
  for i,p in ipairs(parts.ticks) do bind(p,function(v) return {x=v.ticks[i].x,width=48,text=v.ticks[i].text,font_family=v.family} end) end
  for _,id in ipairs(keys) do local p=parts.by_id[id]
    bind(p.label,function(v) local a=v.items[id];return {text=a and a.label or '',x=0,y=a and a.y-11 or 0,width=a and a.left-12 or 1,font_size=a and a.font or 12,font_family=v.family,opacity=a and a.label_alpha or 0} end)
    bind(p.value,function(v) local a=v.items[id];return {text=a and a.value or '',x=a and a.right+8 or 0,y=a and a.y-11 or 0,width=a and w-a.right-8 or 1,font_size=a and a.value_font or 12,font_family=v.family,opacity=a and a.show or 0} end)
    bind(paired and p.connector or p.stem,function(v) local a=v.items[id];return {data=a and a.line or '',stroke=a and a.color or t.accent,opacity=a and a.alpha or 0} end)
    if paired then
      bind(p.from_dot,function(v) local a=v.items[id];return {x=a and a.x-5 or 0,y=a and a.y-5 or 0,fill=a and a.from_color or t.muted,opacity=a and a.alpha or 0} end)
      bind(p.to_dot,function(v) local a=v.items[id];return {x=a and a.to-5 or 0,y=a and a.y-5 or 0,fill=a and a.to_color or t.accent,opacity=a and a.alpha or 0} end)
    else bind(p.dot,function(v) local a=v.items[id];return {x=a and a.to-6 or 0,y=a and a.y-6 or 0,fill=a and a.color or t.accent,opacity=a and a.alpha or 0} end) end
  end;return c
end
named('lollipop_chart',function(parent,o,t) return horizontal(parent,o,t,false) end)
named('dumbbell_chart',function(parent,o,t) return horizontal(parent,o,t,true) end)

named('slope_chart',function(parent,o,t)
  local w,h=dimensions(o);local initial=records(R.resolve(o.items or {}),'items');local keys=ids(initial)
  local n=root(parent,o,w,h);local content=n:clip{width=w,height=h};local left,right=w*.28,w*.72
  local parts={content=content,items={},by_id={},start_label=label(content,'',0,0,w*.5,24,t,13,t.muted,{text_align='center'}),end_label=label(content,'',w*.5,0,w*.5,24,t,13,t.muted,{text_align='center'})}
  H.line(content,left,32,left,h-16,t.border,1);H.line(content,right,32,right,h-16,t.border,1)
  for i,a in ipairs(initial) do local p={line=content:path{stroke_width=2.5,stroke_cap='round'},start_dot=content:ellipse{width=8,height=8},end_dot=content:ellipse{width=8,height=8},start_label=label(content,'',0,0,left-8,24,t,12,t.foreground,{text_align='right'}),end_label=label(content,'',right+8,0,w-right-8,24,t,12,t.foreground)};parts.items[i]=p;parts.by_id[a.id]=p end
  local c,bind=component(n,parts,o,function(s)
    fixed(s,w,h);selection(s,keys);local items=records(s.items or {},'items');lookup(items,keys,'items');local lo,hi=0,0
    for _,a in ipairs(items) do a.start=finite(a.start,'start');a.finish=finite(a.finish,'finish');lo=math.min(lo,a.start,a.finish);hi=math.max(hi,a.start,a.finish) end
    lo,hi=domain(s,lo,hi);local colors=palette(s,t);local function y(v) return h-18-H.clamp((v-lo)/(hi-lo))*(h-62) end
    local out={items={},family=font(s,t),start_label=tostring(s.start_label or 'Before'),end_label=tostring(s.end_label or 'After')}
    for i,a in ipairs(items) do
      local av,bv=y(a.start),y(a.finish);local color=a.color or colors[(i-1)%#colors+1]
      local start=a.label..(s.show_values==false and '' or '  '..H.format(a.start,s));local finish=a.label..(s.show_values==false and '' or '  '..H.format(a.finish,s))
      local at,ap=textfit(start,left-10,24,12,s,t);local bt,bp=textfit(finish,w-right-10,24,12,s,t)
      out.items[a.id]={data=path(left,av,right,bv),start=av,finish=bv,color=color,alpha=opacity(s,a.id),a=at,b=bt,ap=ap,bp=bp}
    end;return out
  end)
  bind(parts.start_label,function(v) return {text=v.start_label,font_family=v.family} end);bind(parts.end_label,function(v) return {text=v.end_label,font_family=v.family} end)
  for _,id in ipairs(keys) do local p=parts.by_id[id]
    bind(p.line,function(v) local a=v.items[id];return {data=a and a.data or '',stroke=a and a.color or t.accent,opacity=a and a.alpha or 0} end)
    for _,side in ipairs{'start','end'} do local isStart=side=='start'
      bind(p[side..'_dot'],function(v) local a=v.items[id];return {x=(isStart and left or right)-4,y=a and (isStart and a.start or a.finish)-4 or 0,fill=a and a.color or t.accent,opacity=a and a.alpha or 0} end)
      bind(p[side..'_label'],function(v) local a=v.items[id];return {text=a and (isStart and a.a or a.b) or '',y=a and (isStart and a.start or a.finish)-12 or 0,color=a and a.color or t.foreground,font_size=a and (isStart and a.ap or a.bp) or 12,font_family=v.family,opacity=a and a.alpha or 0} end)
    end
  end;return c
end)

named('population_pyramid',function(parent,o,t)
  local w,h=dimensions(o);local initial=records(R.resolve(o.items or {}),'items');local keys=ids(initial)
  local n=root(parent,o,w,h);local content=n:clip{width=w,height=h};local center=w/2;local middle=math.min(100,w*.24);local half=center-middle/2-12
  local parts={content=content,items={},by_id={},left_label=label(content,'',8,0,center-middle/2-16,24,t,13,t.info,{text_align='right'}),right_label=label(content,'',center+middle/2+8,0,center-middle/2-16,24,t,13,t.accent)}
  for i,a in ipairs(initial) do local p={left=rect(content,0,0,0,0,t.info,3),right=rect(content,0,0,0,0,t.accent,3),label=label(content,'',center-middle/2,0,middle,24,t,12,t.foreground,{text_align='center'}),left_value=label(content,'',0,0,1,20,t,11,t.foreground,{text_align='right'}),right_value=label(content,'',0,0,1,20,t,11,t.foreground)};parts.items[i]=p;parts.by_id[a.id]=p end
  local c,bind=component(n,parts,o,function(s)
    fixed(s,w,h);selection(s,keys);local items=records(s.items or {},'items');lookup(items,keys,'items');local peak=0
    for _,a in ipairs(items) do a.left=finite(a.left,'left');a.right=finite(a.right,'right');assert(a.left>=0 and a.right>=0,'pyramid magnitudes must be non-negative');peak=math.max(peak,a.left,a.right) end
    local maximum=positive(s.max,'max',peak>0 and peak or 1);local row=(h-40)/math.max(1,#items);local half=center-middle/2-12;local out={items={},left_label=tostring(s.left_label or 'Left'),right_label=tostring(s.right_label or 'Right'),family=font(s,t)}
    for i,a in ipairs(items) do local y=32+(i-1)*row;local bh=math.max(1,row*.65);local txt,px=textfit(a.label,middle-8,math.min(24,row),12,s,t);local lv,lf=textfit(H.format(a.left,s),half-12,20,11,s,t);local rv,rf=textfit(H.format(a.right,s),half-12,20,11,s,t)
      out.items[a.id]={left=H.clamp(a.left/maximum)*half,right=H.clamp(a.right/maximum)*half,y=y,h=bh,label=txt,font=px,alpha=opacity(s,a.id),lc=a.left_color or s.left_color or t.info,rc=a.right_color or s.right_color or t.accent,lv=lv,rv=rv,lf=lf,rf=rf,show=s.show_values~=false and row>=20 and 1 or 0,label_alpha=row>=12 and 1 or 0}
    end;return out
  end)
  bind(parts.left_label,function(v) return {text=v.left_label,font_family=v.family} end);bind(parts.right_label,function(v) return {text=v.right_label,font_family=v.family} end)
  for _,id in ipairs(keys) do local p=parts.by_id[id]
    bind(p.left,function(v) local a=v.items[id];return {x=a and center-middle/2-a.left or 0,y=a and a.y or 0,width=a and a.left or 0,height=a and a.h or 0,fill=a and a.lc or t.info,opacity=a and a.alpha or 0} end)
    bind(p.right,function(v) local a=v.items[id];return {x=center+middle/2,y=a and a.y or 0,width=a and a.right or 0,height=a and a.h or 0,fill=a and a.rc or t.accent,opacity=a and a.alpha or 0} end)
    bind(p.label,function(v) local a=v.items[id];return {text=a and a.label or '',y=a and a.y+(a.h-24)/2 or 0,font_size=a and a.font or 12,font_family=v.family,opacity=a and a.label_alpha or 0} end)
    bind(p.left_value,function(v) local a=v.items[id];return {text=a and a.lv or '',x=8,y=a and a.y+(a.h-20)/2 or 0,width=half-12,font_size=a and a.lf or 11,font_family=v.family,opacity=a and a.show or 0} end)
    bind(p.right_value,function(v) local a=v.items[id];return {text=a and a.rv or '',x=center+middle/2+8,y=a and a.y+(a.h-20)/2 or 0,width=half-12,font_size=a and a.rf or 11,font_family=v.family,opacity=a and a.show or 0} end)
  end;return c
end)

named('bump_chart',function(parent,o,t)
  local w,h=dimensions(o);local initial=records(R.resolve(o.series or {}),'series');local keys=ids(initial)
  local columns=list(R.resolve(o.columns or {'Start','End'}),'columns',24);assert(#columns>=2,'bump chart needs 2 to 24 columns');local count=#columns
  local n=root(parent,o,w,h);local content=n:clip{width=w,height=h};local parts={content=content,series={},by_id={},columns={},ranks={}}
  for i=1,count do parts.columns[i]=label(content,'',0,h-25,1,24,t,11,t.muted,{text_align='center'}) end
  for i=1,#keys do parts.ranks[i]=label(content,tostring(i),0,0,24,20,t,11,t.muted,{text_align='right'}) end
  for i,a in ipairs(initial) do local p={line=content:path{stroke_width=3,stroke_cap='round',stroke_join='round'},points={},label=label(content,'',0,0,1,24,t,12,t.foreground)}
    for j=1,count do p.points[j]=content:ellipse{width=9,height=9} end;parts.series[i]=p;parts.by_id[a.id]=p
  end
  local c,bind=component(n,parts,o,function(s)
    fixed(s,w,h);selection(s,keys);local cols=list(s.columns or {'Start','End'},'columns',24);assert(#cols==count,'columns count is fixed')
    local series=records(s.series or {},'series');lookup(series,keys,'series');local colors=palette(s,t)
    local rankMax=positive(s.max_rank,'max_rank',math.max(1,#keys));assert(rankMax>=1,'max_rank must be at least 1')
    local left,right,top,bottom=36,w-math.min(104,w*.24),22,h-36
    local function y(v) return top+(v-1)/math.max(1,rankMax-1)*(bottom-top) end
    local out={series={},columns={},ranks={},family=font(s,t)}
    for j=1,count do local x=left+(j-1)*(right-left)/(count-1);local tw=math.min(70,(right-left)/(count-1));local txt,px=textfit(cols[j],tw,24,11,s,t);out.columns[j]={x=x-tw/2,w=tw,text=txt,font=px} end
    for i=1,#keys do out.ranks[i]={y=y(i)-10,alpha=i<=rankMax and 1 or 0} end
    for i,a in ipairs(series) do local values=list(a.values or {},'rank values',24);assert(#values==count,'each rank series must match columns');local points,segments={},{}
      for j,v in ipairs(values) do v=finite(v,'rank');assert(v>=1 and v<=rankMax,'rank must be within 1 and max_rank');local x=left+(j-1)*(right-left)/(count-1);local yy=y(v);points[j]={x=x,y=yy};segments[j]=(j==1 and 'M %g %g' or 'L %g %g'):format(x,yy) end
      local txt,px=textfit(a.label,w-right-14,24,12,s,t);out.series[a.id]={data=table.concat(segments,' '),points=points,color=a.color or colors[(i-1)%#colors+1],alpha=opacity(s,a.id),label=txt,font=px,last=points[count].y}
    end;return out
  end)
  for i,p in ipairs(parts.columns) do bind(p,function(v) local a=v.columns[i];return {text=a.text,x=a.x,width=a.w,font_size=a.font,font_family=v.family} end) end
  for i,p in ipairs(parts.ranks) do bind(p,function(v) return {y=v.ranks[i].y,opacity=v.ranks[i].alpha,font_family=v.family} end) end
  for _,id in ipairs(keys) do local p=parts.by_id[id]
    bind(p.line,function(v) local a=v.series[id];return {data=a and a.data or '',stroke=a and a.color or t.accent,opacity=a and a.alpha or 0} end)
    bind(p.label,function(v) local a=v.series[id];return {text=a and a.label or '',x=w-math.min(104,w*.24)+10,y=a and a.last-12 or 0,width=math.min(104,w*.24)-14,color=a and a.color or t.accent,font_size=a and a.font or 12,font_family=v.family,opacity=a and a.alpha or 0} end)
    for j,point in ipairs(p.points) do bind(point,function(v) local a=v.series[id];local q=a and a.points[j];return {x=q and q.x-4.5 or 0,y=q and q.y-4.5 or 0,fill=a and a.color or t.accent,opacity=a and a.alpha or 0} end) end
  end;return c
end)

end
