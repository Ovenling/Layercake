
return function(M,H)
local R,finite,root,component,label=H.R,H.finite,H.root,H.component,H.label
local function number(v,k,d,lo,hi)
 v=finite(v,k,d);assert((lo==nil or v>=lo) and (hi==nil or v<=hi),k..' is out of range');return v
end
local function positive(v,k,d)return number(v,k,d,1e-12)end
local function dense(v,k,limit)
 assert(type(v)=='table',k..' must be a dense array');local count=0
 for i in pairs(v)do assert(type(i)=='number' and i%1==0 and i>=1,k..' must be a dense array');count=count+1 end
 assert(count==#v and count<=(limit or 128),k..' is sparse or exceeds capacity');return v
end
local function records(v,k,limit)
 local seen={};for _,a in ipairs(dense(v,k,limit))do
  assert(type(a)=='table' and type(a.id)=='string' and a.id~='' and not seen[a.id],k..' require unique nonempty string IDs');seen[a.id]=true
  assert(a.label==nil or type(a.label)=='string',k..' labels must be strings')
 end;return v
end
local function exact(a,initial,k)
 assert(#a==#initial,k..' count is fixed');for i,v in ipairs(a)do assert(v.id==initial[i].id,k..' IDs and order are fixed')end
end
local function fallback(value,default)if value==nil then return default end;return value end
local function color(v,k,d)if v==nil then return d end;assert(type(v)=='string' and v~='',k..' must be a color string');return v end
local function dims(o)
 local w,h=number(o.width,'width',640,240,100000),number(o.height,'height',360,180,100000);return w,h
end
local function fixed(s,initial)
 for _,k in ipairs{'width','height','font_family','font_size','font_weight','radius','gap_angle','start_angle','show_labels','label_width'}do assert(s[k]==initial[k],k..' is fixed at construction')end
end
local function progress(s)return number(s.progress,'progress',1,0,1)end
local function path(points,closed)
 local out={};for i,p in ipairs(points)do out[i]=(i==1 and 'M %.9g %.9g' or 'L %.9g %.9g'):format(p[1],p[2])end
 return #out>0 and table.concat(out,' ')..(closed and ' Z' or '') or ''
end
local function line(x,y,xx,yy)return path({{x,y},{xx,yy}})end
local function palette(t)return{t.accent,t.info,t.warning,t.success,t.error,'#c5a2e8','#e7a1bb'}end
local function selected(s,a)
 if s.selected_id==nil then return end
 for _,v in ipairs(a)do if v.id==s.selected_id then return end end
 error('selected_id must name a declared item')
end
local function alpha(s,id)return (s.selected_id==nil or s.selected_id==id) and 1 or .25 end
local function text(value,w,h,px,s,t)
 px=number(s.font_size,'font_size',px,8,64);assert(px%1==0,'font_size must be an integer')
 local weight=number(s.font_weight,'font_weight',600,1,1000);assert(weight%1==0,'font_weight must be an integer')
 local out=M.text.fit_text(tostring(value),{width=math.max(1,w),height=math.max(1,h),font_family=s.font_family or t.font_family,
  font_weight=weight,min_font_size=math.min(10,px),max_font_size=px,wrap='none',max_lines=1})
 return out.text,out.font_size
end
local function build(parent,o,w,h,view,make,connect)
 local initial=R.resolve(o)
 if initial.font_family~=nil then assert(type(initial.font_family)=='string' and initial.font_family~='','font_family must be a nonempty string')end
 local px=number(initial.font_size,'font_size',14,8,64);assert(px%1==0,'font_size must be an integer')
 local weight=number(initial.font_weight,'font_weight',600,1,1000);assert(weight%1==0,'font_weight must be an integer')
 view(initial) -- All semantic validation precedes retained node allocation.
 local n=root(parent,o,w,h);local clip=n:clip{width=w,height=h};local parts=make(clip);parts.content=clip
 local function typography(node)
  if node.type=='Text' then node:set{font_family=o.font_family,font_weight=o.font_weight or 600}end
  for _,child in ipairs(node.children or {})do typography(child)end
 end
 typography(clip)
 local c,bind=component(n,parts,o,view);connect(parts,bind);return c
end
local function bindShape(bind,node,fn)
 bind(node,function(v)local a=fn(v);return{data=a.data,fill=a.color,opacity=a.opacity or 1}end)
end
local function bindLabel(bind,node,fn)
 bind(node,function(v)local a=fn(v);return{text=a.text,x=a.x,y=a.y,width=a.w,height=a.h or 24,font_size=a.font or 14,color=a.color,opacity=a.opacity or 1}end)
end
local function plot(w,h)return{x=48,y=24,w=w-72,h=h-64,bottom=h-40,right=w-24}end
local function domain(lo,hi,k)
 lo,hi=finite(lo,k..' min'),finite(hi,k..' max');assert(hi>lo,k..' max must exceed min');finite(hi-lo,k..' span');return lo,hi
end
local defaultSeries={{id='north',label='North',values={20,35,60,45,70,50}},{id='south',label='South',values={15,25,15,30,20,35}}}
local function itemData(s,defaults,initial,minimum,maximum)
 local a=records(fallback(s.items,defaults),'items',maximum or 16)
 assert(#a>=(minimum or 1),'not enough items');if initial then exact(a,initial,'items')end;selected(s,a);return a
end
local function seriesData(s,defaults,initial,signed,maximum)
 local a=records(fallback(s.series,defaults),'series',16);if initial then exact(a,initial,'series')end
 local count
 for i,v in ipairs(a)do
  local values=dense(v.values,'series values',128)
  assert(#values==0 or #values>=2,'series needs zero or at least two samples')
  count=count or #values;assert(#values==count,'all series must share sample count')
  if initial then assert(#values==#initial[i].values,'sample count is fixed')end
  for _,value in ipairs(values)do if signed then finite(value,'sample')else number(value,'sample',nil,0,maximum)end end
 end
 selected(s,a);return a,count or 0
end
local function numericTick(value,width,s,t,tolerance)
 local candidates={H.format(value,{decimals=1})}
 for _,precision in ipairs{17,15,12,10,9,8,7,6,5,4,3,2,1}do
  local compact=('%.'..precision..'g'):format(value):gsub('e([+-]?)0*(%d+)',function(sign,exponent)return 'e'..(sign=='-' and '-' or '')..exponent end)
  candidates[#candidates+1]=compact
 end
 for px=10,8,-1 do for _,candidate in ipairs(candidates)do
  local parsed=tonumber((candidate:gsub(',','')))
  local acceptable=parsed and (value==0 or parsed~=0) and math.abs(parsed-value)<=(tolerance or math.abs(value)*.005)
  if acceptable then
   local measured=M.text.measure_text(candidate,{width=100000,font_family=s.font_family or t.font_family,font_weight=s.font_weight or 600,font_size=px,wrap='none'})
   if measured.width<=width and measured.height<=20 then return candidate,px end
  end
 end end
 error('numeric tick labels need a wider layout or a narrower font')
end
local function axisView(s,b,lo,hi,t)
 local ticks={};for i=1,5 do local u=(i-1)/4;local value=lo+(hi-lo)*u
  local txt,px=numericTick(value,b.x-8,s,t,(hi-lo)/200)
  ticks[i]={data=line(b.x,b.bottom-u*b.h,b.right,b.bottom-u*b.h),text=txt,font=px,y=b.bottom-u*b.h-10}
 end
 return ticks
end
local function axes(n,b,t)
 local p={grid={},ticks={},x_labels={}}
 for i=1,5 do p.grid[i]=n:path{fill='#00000000',stroke=t.border,stroke_width=1,opacity=.3};p.ticks[i]=label(n,'',0,0,b.x-8,20,t,10,t.muted,{text_align='right'})end
 for i=1,2 do p.x_labels[i]=label(n,'',0,b.bottom+8,64,20,t,10,t.muted,{text_align=i==1 and 'left' or 'right'})end
 return p
end
local function bindAxes(bind,parts,b)
 for i=1,5 do bind(parts.grid[i],function(v)return{data=v.ticks[i].data,opacity=.3}end);bind(parts.ticks[i],function(v)return{text=v.ticks[i].text,font_size=v.ticks[i].font,y=v.ticks[i].y,opacity=1}end)end
 for i=1,2 do bind(parts.x_labels[i],function(v)return{text=v.x_labels[i],x=i==1 and b.x or b.right-64}end)end
end
local function seriesChart(parent,o,t,kind)
 local initial=R.resolve(o);local w,h=dims(initial);local b=plot(w,h)
 local defaults=defaultSeries
 local declared,count=seriesData(initial,defaults,nil,kind=='area')
 local function view(s)
  fixed(s,initial);local a,n=seriesData(s,defaults,declared,kind=='area');local p=progress(s);local colors=palette(t);local out={series={}}
  local xlo,xhi=domain(number(s.x_min,'x_min',0),number(s.x_max,'x_max',math.max(1,n-1)),'x domain')
  out.x_labels={H.format(xlo,{decimals=1}),H.format(xhi,{decimals=1})}
  local lo,hi
  if kind=='area' then lo,hi=domain(number(s.y_min,'y_min',-100),number(s.y_max,'y_max',100),'y domain');assert(lo<=0 and hi>=0,'area domain must include zero')
  else lo,hi=0,positive(s.max,'max',100)end
  local function y(value)return b.bottom-(value-lo)/(hi-lo)*b.h end
  out.ticks=axisView(s,b,kind=='stream' and -hi/2 or lo,kind=='stream' and hi/2 or hi,t)
  out.baseline=line(b.x,kind=='area' and y(0) or b.y+b.h/2,b.right,kind=='area' and y(0) or b.y+b.h/2)
  local lower={};if kind=='stream' then for j=1,n do local total=0;for _,series in ipairs(a)do local value=number(series.values[j],'sample',nil,0,hi);total=total+value/hi end;assert(total<=1+1e-12,'streamgraph column total exceeds max');lower[j]=.5+total*p/2 end end
  for i,v in ipairs(a)do
   local top,bottom={},{};local nonzero=false
   for j,value in ipairs(v.values)do
    number(value,'sample',nil,lo,hi);local x=b.x+(j-1)/math.max(1,n-1)*b.w;local yy,base
    if kind=='area' then yy,base=y(value*p),y(0)
    else base=b.y+lower[j]*b.h;lower[j]=lower[j]-value/hi*p;yy=b.y+lower[j]*b.h end
    top[j]={x,yy};bottom[j]={x,base};nonzero=nonzero or value~=0
   end
   local polygon={};for _,point in ipairs(top)do polygon[#polygon+1]=point end;for j=#bottom,1,-1 do polygon[#polygon+1]=bottom[j]end
   local txt,px=text(v.label or v.id,math.max(40,b.w/math.max(1,#a)-8),20,11,s,t)
   out.series[i]={data=nonzero and p>0 and path(polygon,true) or '',line=path(top),text=txt,font=px,
    color=color(v.color,'series color',colors[(i-1)%#colors+1]),opacity=alpha(s,v.id),labelx=b.x+(i-1)*b.w/math.max(1,#a),labely=1,labelw=b.w/math.max(1,#a)-8,label_opacity=b.w/math.max(1,#a)>=48 and 1 or 0}
  end
  return out
 end
 return build(parent,o,w,h,view,function(n)
  local parts=axes(n,b,t);parts.series={};parts.by_id={};parts.baseline=n:path{fill='#00000000',stroke=t.muted,stroke_width=1}
  for i,v in ipairs(declared)do
   local p={area=n:path{},line=n:path{fill='#00000000',stroke_width=2,stroke_join='round'},label=label(n,'',0,0,1,20,t,11,t.foreground)}
   parts.series[i]=p;parts.by_id[v.id]=p
  end;return parts
 end,function(parts,bind)
  bindAxes(bind,parts,b);bind(parts.baseline,function(v)return{data=v.baseline}end)
  for i,p in ipairs(parts.series)do
   bind(p.area,function(v)local a=v.series[i];return{data=a.data,fill=a.color,opacity=a.opacity*(kind=='area' and .32 or .65)}end)
   bind(p.line,function(v)local a=v.series[i];return{data=a.line,stroke=a.color,opacity=a.opacity}end)
   bind(p.label,function(v)local a=v.series[i];return{text=a.text,font_size=a.font,x=a.labelx,y=a.labely,width=math.max(1,a.labelw),color=a.color,opacity=a.opacity*a.label_opacity}end)
  end
 end)
end
H.named('area_chart',function(parent,o,t)return seriesChart(parent,o,t,'area')end)
H.named('streamgraph',function(parent,o,t)return seriesChart(parent,o,t,'stream')end)
local defaultAxes={{id='speed',label='Speed',min=0,max=100},{id='quality',label='Quality',min=0,max=10},{id='cost',label='Cost',min=0,max=1000},{id='impact',label='Impact',min=0,max=100}}
local defaultParallel={{id='a',label='A',values={speed=70,quality=6,cost=350,impact=80}},{id='b',label='B',values={speed=40,quality=9,cost=700,impact=65}},{id='c',label='C',values={speed=85,quality=4,cost=150,impact=45}}}
H.named('parallel_coordinates',function(parent,o,t)
 local initial=R.resolve(o);local w,h=dims(initial);local b=plot(w,h);local declared=records(fallback(initial.axes,defaultAxes),'axes',12);assert(#declared>=2,'parallel coordinates needs at least two axes')
 assert(initial.show_labels==nil or type(initial.show_labels)=='boolean','show_labels must be boolean')
 local showLabels=initial.show_labels==true;local labelWidth=number(initial.label_width,'label_width',112,64,256)
 if showLabels then b.right=w-labelWidth-24;b.w=b.right-b.x;assert(b.w>=48*(#declared-1),'parallel direct labels need more width for the declared axes and label_width')end
 local declaredItems=records(fallback(initial.items,defaultParallel),'items',64)
 if showLabels then assert(b.h>=24*#declaredItems,'parallel direct labels require height >= '..(64+24*#declaredItems)..' for '..#declaredItems..' lines')end
 local function view(s)
  fixed(s,initial);local axis=records(fallback(s.axes,defaultAxes),'axes',12);exact(axis,declared,'axes');local items=records(fallback(s.items,defaultParallel),'items',64);exact(items,declaredItems,'items');selected(s,items)
  local p=progress(s);local out={axes={},items={},progress=p};local colors=palette(t);local known={}
  for i,a in ipairs(axis)do
   local lo,hi=domain(number(a.min,'axis min',0),number(a.max,'axis max',100),'axis '..a.id);known[a.id]=true
   local txt,px=text(a.label or a.id,math.min(100,b.w/(#axis-1)),20,11,s,t)
   local minimum,minFont=numericTick(lo,50,s,t,(hi-lo)/200);local maximum,maxFont=numericTick(hi,50,s,t,(hi-lo)/200)
   out.axes[i]={x=b.x+(i-1)*b.w/(#axis-1),lo=lo,hi=hi,text=txt,font=px,minimum=minimum,maximum=maximum,min_font=minFont,max_font=maxFont}
  end
  for i,v in ipairs(items)do
   assert(type(v.values)=='table','parallel item values must be keyed by axis ID');for key in pairs(v.values)do assert(known[key],'parallel values contain an undeclared axis ID')end
   local pts={};for j,a in ipairs(axis)do local av=out.axes[j];local value=number(v.values[a.id],'parallel value',nil,av.lo,av.hi);pts[j]={av.x,b.bottom-(value-av.lo)/(av.hi-av.lo)*b.h}end
   out.items[i]={data=path(pts),points=pts,color=color(v.color,'item color',colors[(i-1)%#colors+1]),opacity=alpha(s,v.id)}
  end
  if showLabels then
   local sorted={};for i,a in ipairs(out.items)do sorted[i]={index=i,desired=a.points[#axis][2]-10}end
   table.sort(sorted,function(a,b)if a.desired==b.desired then return a.index<b.index end;return a.desired<b.desired end)
   local blocks={}
   for rank,a in ipairs(sorted)do
    blocks[#blocks+1]={first=rank,last=rank,sum=a.desired-(rank-1)*24,count=1}
    while #blocks>=2 do
     local right,left=blocks[#blocks],blocks[#blocks-1]
     if left.sum/left.count<=right.sum/right.count then break end
     left.last=right.last;left.sum=left.sum+right.sum;left.count=left.count+right.count;table.remove(blocks)
    end
   end
   for _,block in ipairs(blocks)do
    local offset=math.max(b.y+2,math.min(b.bottom-22-(#sorted-1)*24,block.sum/block.count))
    for rank=block.first,block.last do
     local index=sorted[rank].index;local a=out.items[index];local item=items[index];local y=offset+(rank-1)*24
     local txt,px=text(item.label or item.id,labelWidth,20,12,s,t);local endpoint=a.points[#axis]
     a.label={text=txt,font=px,x=b.right+16,y=y,w=labelWidth,h=20,color=a.color,opacity=a.opacity*p}
     a.leader=path({endpoint,{b.right+8,endpoint[2]},{b.right+10,y+10}})
    end
   end
  end
  return out
 end
 return build(parent,o,w,h,view,function(n)
  local parts={axes={},axes_by_id={},items={},by_id={}}
  for i,a in ipairs(declared)do
   local p={line=n:path{data=line(b.x+(i-1)*b.w/(#declared-1),b.y,b.x+(i-1)*b.w/(#declared-1),b.bottom),fill='#00000000',stroke=t.border,stroke_width=1}}
   parts.axes[i]=p;parts.axes_by_id[a.id]=p
  end
  -- Native sibling order is deliberate: every axis line paints first, then
  -- data strokes/circles, then endpoint captions and direct line labels.
  parts.plot=n:clip{x=b.x-4,y=b.y-4,width=b.w+8,height=b.h+8}
  for _,p in ipairs(parts.axes)do
   p.label=label(n,'',0,b.bottom+14,100,20,t,11,t.foreground,{text_align='center'})
   p.minimum=label(n,'',0,b.bottom-18,50,18,t,10,t.muted)
   p.maximum=label(n,'',0,b.y,50,18,t,10,t.muted)
  end
  for i,v in ipairs(declaredItems)do
   local p={line=parts.plot:path{x=-b.x+4,y=-b.y+4,fill='#00000000',stroke_width=2},points={},leader=n:path{fill='#00000000',stroke_width=1},label=label(n,'',0,0,labelWidth,20,t,12,t.foreground)}
   for j=1,#declared do p.points[j]=parts.plot:ellipse{width=6,height=6}end
   parts.items[i]=p;parts.by_id[v.id]=p
  end
  return parts
 end,function(parts,bind)
  bind(parts.plot,function(v)return{width=(b.w+8)*v.progress}end)
  for i,p in ipairs(parts.axes)do
   bind(p.label,function(v)local a=v.axes[i];return{x=math.max(0,math.min(w-100,a.x-50)),text=a.text,font_size=a.font}end)
   bind(p.minimum,function(v)local a=v.axes[i];return{x=showLabels and i==#declared and a.x-54 or math.min(w-50,a.x+4),text=a.minimum,font_size=a.min_font}end)
   bind(p.maximum,function(v)local a=v.axes[i];return{x=showLabels and i==#declared and a.x-54 or math.min(w-50,a.x+4),text=a.maximum,font_size=a.max_font}end)
  end
  for i,p in ipairs(parts.items)do
   bind(p.line,function(v)local a=v.items[i];return{data=a.data,stroke=a.color,opacity=a.opacity}end)
   bind(p.leader,function(v)local a=v.items[i];return{data=a.leader or '',stroke=a.color,opacity=showLabels and a.opacity*v.progress or 0}end)
   bindLabel(bind,p.label,function(v)return v.items[i].label or {text='',x=0,y=0,w=labelWidth,h=20,color=t.foreground,opacity=0}end)
   for j,node in ipairs(p.points)do bind(node,function(v)local a=v.items[i];return{x=a.points[j][1]-b.x+1,y=a.points[j][2]-b.y+1,fill=a.color,opacity=a.opacity}end)end
  end
 end)
end)
local function sector(cx,cy,r,a,sweep)
 if r<=0 then return '' end
 local points={('M %.9g %.9g L %.9g %.9g'):format(cx,cy,cx+r*math.cos(a),cy+r*math.sin(a))}
 for i=1,math.ceil(sweep/math.pi)do local u=a+sweep*i/math.ceil(sweep/math.pi);points[#points+1]=('A %.9g %.9g 0 0 1 %.9g %.9g'):format(r,r,cx+r*math.cos(u),cy+r*math.sin(u))end
 return table.concat(points,' ')..' Z'
end
H.named('polar_area_chart',function(parent,o,t)
 local initial=R.resolve(o);local w,h=dims(initial);local defaults={{id='a',label='Design',value=75},{id='b',label='Build',value=45},{id='c',label='Test',value=90},{id='d',label='Learn',value=60}}
 local declared=itemData(initial,defaults,nil,1,16);local radius=number(initial.radius,'radius',math.min(w,h)*.32,8,math.min(w,h)/2-20)
 local start=number(initial.start_angle,'start_angle',-90,-1e9,1e9)*math.pi/180;local sweep=2*math.pi/#declared;local gap=number(initial.gap_angle,'gap_angle',0,0,360/#declared*.4)*math.pi/180;local cx,cy=w/2,h/2
 local function view(s)
  fixed(s,initial);local items=itemData(s,defaults,declared,1,16);local maximum=positive(s.max,'max',100);local p=progress(s);local colors=palette(t);local out={}
  for i,v in ipairs(items)do local value=number(v.value,'polar value',0,0,maximum);local r=radius*math.sqrt(value/maximum*p);local a=start+(i-1)*sweep;local middle=a+sweep/2
   local txt,px=text(v.label or v.id,70,20,11,s,t)
   out[i]={data=sector(cx,cy,r,a+gap/2,sweep-gap),color=color(v.color,'item color',colors[(i-1)%#colors+1]),opacity=alpha(s,v.id),text=txt,font=px,x=cx+(radius+10)*math.cos(middle)-35,y=cy+(radius+10)*math.sin(middle)-10}
  end;return out
 end
 return build(parent,o,w,h,view,function(n)
  local parts={items={},by_id={},rings={}}
  for i=1,3 do local r=radius*math.sqrt(i/3);parts.rings[i]=n:ellipse{x=cx-r,y=cy-r,width=r*2,height=r*2,fill='#00000000',stroke=t.border,stroke_width=1,opacity=.4}end
  for i,v in ipairs(declared)do local p={sector=n:path{},label=label(n,'',0,0,70,20,t,11,t.foreground,{text_align='center'})};parts.items[i]=p;parts.by_id[v.id]=p end;return parts
 end,function(parts,bind)for i,p in ipairs(parts.items)do bindShape(bind,p.sector,function(v)return v[i]end);bindLabel(bind,p.label,function(v)local a=v[i];return{text=a.text,font=a.font,x=a.x,y=a.y,w=70,h=20,color=a.color,opacity=a.opacity}end)end end)
end)
end
