
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local function items(s,initial,key,defaults,lo,hi)
 local a=U.records(s[key],key,defaults,lo,hi)
 U.same_records(a,U.records(initial[key],key,defaults,lo,hi),key);return a
end
local function progress(s)return U.number(s.progress,'progress',1,0,1)end
local function palette(t)return{t.accent,t.info,t.warning,t.error,t.success,'#c5a2e8'}end
local function domain(s,low,high,dlo,dhi)
 local lo,hi=U.number(s[low],low,dlo),U.number(s[high],high,dhi)
 assert(hi>lo,high..' must exceed '..low);U.number(hi-lo,'domain span');return lo,hi
end
local function selection(s,a)
 if s.selected_id==nil then return end;local id=U.string(s.selected_id,'selected_id')
 for _,v in ipairs(a)do if v.id==id then return end end;error('selected_id must name a declared item')
end
local function selectedOpacity(s,id)if s.selected_id==nil or s.selected_id==id then return 1 end;return .25 end
local function fmt(v)
 if math.abs(v)>=10000 or v~=0 and math.abs(v)<.01 then return ('%.3g'):format(v)end
 return ('%.2f'):format(v):gsub('0+$',''):gsub('%.$','')
end
local function text(value,x,y,w,h,s,t,px,color,align,numeric)
 local a=U.text(U.string(value,'label'),x,y,w,h,t,{font_size=s.font_size or px or 13,
  font_family=s.font_family or t.font_family,font_weight=s.font_weight or 500,
  color=color or t.foreground,align=align or 'left',truncate=not numeric})
 assert(a.font_size>=8,'chart text requires at least 8px; increase dimensions or shorten the value');return a
end
local function heading(s,t,w,default)
 return text(U.string(s.title,'title',default),16,7,w-32,25,s,t,18,t.foreground)
end
local function annulus(cx,cy,inner,outer,start,sweep)
 if sweep<=0 or outer<=inner then return '' end
 local function point(r,a)return cx+r*math.cos(a),cy+r*math.sin(a)end
 local x,y=point(outer,start);local out={('M %.12g %.12g'):format(x,y)}
 local steps=math.ceil(sweep/math.pi)
 for i=1,steps do x,y=point(outer,start+sweep*i/steps);out[#out+1]=('A %.12g %.12g 0 0 1 %.12g %.12g'):format(outer,outer,x,y)end
 x,y=point(inner,start+sweep);out[#out+1]=('L %.12g %.12g'):format(x,y)
 for i=1,steps do x,y=point(inner,start+sweep-sweep*i/steps);out[#out+1]=('A %.12g %.12g 0 0 0 %.12g %.12g'):format(inner,inner,x,y)end
 return table.concat(out,' ')..' Z'
end
local function emptyPath(n)return n:path{fill='#00000000',stroke_width=0}end
local function legendPart(n,t)return{swatch=n:rectangle{width=8,height=8},label=U.label(n,t)}end
local function bindLegend(bind,part,get)
 bind(part.swatch,function(v)return get(v).swatch end);bind(part.label,function(v)return get(v).label end)
end
local function legend(item,i,count,w,h,s,t,color)
 local slot=(w-32)/count;local x=16+(i-1)*slot
 return{swatch={x=x,y=h-19,width=8,height=8,fill=color},label=text(U.string(item.label,'label',item.id),x+13,h-25,math.max(1,slot-18),20,s,t,11,color)}
end
local function axesPart(n,t,yCount,xCount)
 local p={grid={},y_ticks={},x_ticks={},baseline=n:path{fill='#00000000',stroke=t.border,stroke_width=1}}
 for i=1,yCount do p.grid[i]=n:path{fill='#00000000',stroke=t.border,stroke_width=1,opacity=.35};p.y_ticks[i]=U.label(n,t)end
 for i=1,xCount do p.x_ticks[i]=U.label(n,t)end;return p
end
local function bindAxes(bind,p)
 bind(p.baseline,function(v)return{data=v.axes.baseline}end)
 for i,n in ipairs(p.grid)do bind(n,function(v)return{data=v.axes.grid[i]}end)end
 for i,n in ipairs(p.y_ticks)do bind(n,function(v)return v.axes.y_ticks[i]end)end
 for i,n in ipairs(p.x_ticks)do bind(n,function(v)return v.axes.x_ticks[i]end)end
end
local function axesView(b,xmin,xmax,ymin,ymax,s,t)
 local out={grid={},y_ticks={},x_ticks={},baseline=U.path({{b.x,b.y},{b.x,b.y+b.h},{b.x+b.w,b.y+b.h}})}
 for i=1,5 do local u=(i-1)/4;local y=b.y+b.h*(1-u)
  out.grid[i]=U.path({{b.x,y},{b.x+b.w,y}})
  out.y_ticks[i]=text(fmt(ymin+(ymax-ymin)*u),2,y-10,b.x-10,20,s,t,10,t.muted,'right',true)
 end
 for i=1,3 do local u=(i-1)/2;local x=b.x+b.w*u;local align=i==1 and 'left' or i==3 and 'right' or 'center'
  out.x_ticks[i]=text(fmt(xmin+(xmax-xmin)*u),i==1 and x or i==3 and x-62 or x-31,b.y+b.h+3,62,19,s,t,10,t.muted,align,true)
 end;return out
end

local radialDefaults={{id='design',label='Design',value=82},{id='build',label='Build',value=64},{id='review',label='Review',value=46}}
H.named('radial_bar_chart',function(parent,o,t)
 local function view(s,ctx,w,h,initial)
  local a=items(s,initial,'items',radialDefaults,1,6);selection(s,a)
  local lo,hi=domain(s,'min','max',0,100);local p=progress(s);local colors=palette(t)
  local start=U.number(s.start_angle,'start_angle',-90,-360,360)*math.pi/180
  local sweep=U.number(s.sweep_angle,'sweep_angle',270,90,360)*math.pi/180
  local innerRatio=U.number(s.inner_ratio,'inner_ratio',.22,.1,.6);local gap=U.number(s.ring_gap,'ring_gap',3,0,12)
  local disc=w*.58;local radius=math.min(disc/2-16,(h-74)/2);local cx,cy=disc/2,h/2+5
  local inner=radius*innerRatio;local step=(radius-inner)/#a;assert(step>gap+1,'radial rings need positive thickness')
  local row=math.min(38,(h-80)/#a);local top=cy-row*#a/2;local lx=disc+8;local lw=w-lx-16
  local out={title=heading(s,t,w,'Radial bars'),items={},domain=text(fmt(lo)..' → '..fmt(hi),16,h-27,disc-32,20,s,t,11,t.muted,'center',true)}
  for i,item in ipairs(a)do
   local value=U.number(item.value,'radial value',0,lo,hi);local ink=U.color(item.color,colors[(i-1)%#colors+1]);local alpha=selectedOpacity(s,item.id)
   local r2=radius-(i-1)*step-gap/2;local r1=radius-i*step+gap/2;local y=top+(i-1)*row;local numericWidth=math.max(36,lw*.38)
   out.items[i]={track={data=annulus(cx,cy,r1,r2,start,sweep),fill=U.color(s.track_color,t.surface_alt),opacity=.65},
    bar={data=annulus(cx,cy,r1,r2,start,((value-lo)/(hi-lo))*sweep*p),fill=ink,opacity=alpha},
    swatch={x=lx,y=y+row/2-4,width=8,height=8,fill=ink,opacity=alpha},
    label=text(U.string(item.label,'item label',item.id),lx+14,y,math.max(1,lw-numericWidth-18),row,s,t,12,t.foreground),
    value=text(fmt(value),lx+lw-numericWidth,y,numericWidth,row,s,t,14,ink,'right',true)}
   out.items[i].label.opacity=alpha;out.items[i].value.opacity=alpha
  end;return out
 end
 return U.build(parent,o,t,640,360,320,240,view,function(n,w,h,initial)
  local p={title=U.label(n,t),domain=U.label(n,t),items={},by_id={}}
  for i,a in ipairs(U.records(initial.items,'items',radialDefaults,1,6))do
   local q={track=emptyPath(n),bar=emptyPath(n),swatch=n:rectangle{},label=U.label(n,t),value=U.label(n,t)};p.items[i]=q;p.by_id[a.id]=q
  end;return p
 end,function(p,bind)
  bind(p.title,function(v)return v.title end);bind(p.domain,function(v)return v.domain end)
  for i,q in ipairs(p.items)do for _,key in ipairs{'track','bar','swatch','label','value'}do bind(q[key],function(v)return v.items[i][key]end)end end
 end,{'start_angle','sweep_angle','inner_ratio','ring_gap'})
end)

local stackDefaults={{id='product',label='Product',values={16,22,28,35,42,48}},{id='services',label='Services',values={10,16,17,24,30,34}},{id='support',label='Support',values={7,9,12,16,17,20}}}
H.named('stacked_area_chart',function(parent,o,t)
 local function view(s,ctx,w,h,initial)
  local series=items(s,initial,'series',stackDefaults,1,6);selection(s,series)
  local initialSeries=U.records(initial.series,'series',stackDefaults,1,6)
  local count=#U.array(initialSeries[1].values,'series values',2,64);local sums={};for j=1,count do sums[j]=0 end
  local maximum=0
  for i,a in ipairs(series)do local values=U.array(a.values,'series values',2,64);assert(#values==count,'sample count is fixed and shared by every series')
   assert(#U.array(initialSeries[i].values,'initial series values',2,64)==count,'series must share a sample count')
   for j,value in ipairs(values)do sums[j]=U.number(sums[j]+U.number(value,'series value',nil,0),'stack total',nil,0);maximum=math.max(maximum,sums[j])end
  end
  local max=U.number(s.max,'max',maximum>0 and maximum or 1);assert(max>0 and max>=maximum,'max must be positive and enclose every stack total')
  local xmin,xmax=domain(s,'x_min','x_max',0,count-1);local p=progress(s);local colors=palette(t)
  local b={x=54,y=48,w=w-70,h=h-118};local out={title=heading(s,t,w,'Stacked area'),series={},axes=axesView(b,xmin,xmax,0,max,s,t),
   x_label=text(U.string(s.x_label,'x_label','Sample'),b.x,h-47,b.w,18,s,t,11,t.muted,'center'),
   y_label=text(U.string(s.y_label,'y_label','Total'),b.x,30,b.w,16,s,t,10,t.muted)}
  local previous={};for j=1,count do previous[j]=0 end
  for i,a in ipairs(series)do
   local points={};local ink=U.color(a.color,colors[(i-1)%#colors+1]);local alpha=selectedOpacity(s,a.id)
   for j,value in ipairs(a.values)do points[#points+1]={b.x+(j-1)*b.w/(count-1),b.y+b.h-(previous[j]+value)/max*b.h*p}end
   for j=count,1,-1 do points[#points+1]={b.x+(j-1)*b.w/(count-1),b.y+b.h-previous[j]/max*b.h*p}end
   for j,value in ipairs(a.values)do previous[j]=previous[j]+value end
   out.series[i]={area={data=U.path(points,true),fill=ink,opacity=alpha},legend=legend(a,i,#series,w,h,s,t,ink)}
  end;return out
 end
 return U.build(parent,o,t,640,360,320,240,view,function(n,w,h,initial)
  local p={title=U.label(n,t),x_label=U.label(n,t),y_label=U.label(n,t),series={},by_id={}}
  for i,a in ipairs(U.records(initial.series,'series',stackDefaults,1,6))do local q={area=emptyPath(n),legend=legendPart(n,t)};p.series[i]=q;p.by_id[a.id]=q end
  p.axes=axesPart(n,t,5,3);return p
 end,function(p,bind)
  for _,key in ipairs{'title','x_label','y_label'}do bind(p[key],function(v)return v[key]end)end;bindAxes(bind,p.axes)
  for i,q in ipairs(p.series)do bind(q.area,function(v)return v.series[i].area end);bindLegend(bind,q.legend,function(v)return v.series[i].legend end)end
 end)
end)

local mekkoSegments={{id='desktop',label='Desktop'},{id='mobile',label='Mobile'},{id='tablet',label='Tablet'}}
local mekkoColumns={{id='north',label='North',values={30,25,5}},{id='south',label='South',values={20,40,10}},{id='west',label='West',values={10,15,5}}}
H.named('marimekko_chart',function(parent,o,t)
 local function view(s,ctx,w,h,initial)
  local columns=items(s,initial,'columns',mekkoColumns,1,8);local segments=items(s,initial,'segments',mekkoSegments,1,6);selection(s,columns)
  local sums,total={},0
  for i,a in ipairs(columns)do
   local values=U.array(a.values,'column values',1,6);assert(#values==#segments,'each column requires one value per segment')
   local sum=0;for _,value in ipairs(values)do sum=U.number(sum+U.number(value,'segment value',nil,0),'column total',nil,0)end
   sums[i]=sum;total=U.number(total+sum,'overall total',nil,0)
  end
  local p=progress(s);local b={x=16,y=44,w=w-32,h=h-138};local colors=palette(t);local inks={}
  local out={title=text(U.string(s.title,'title','Marimekko'),16,7,(w-32)*.6,25,s,t,18),
   total=text('Total '..fmt(total),w*.62,7,w*.38-16,25,s,t,14,t.muted,'right',true),columns={},legends={},
   empty=text('No values',b.x,b.y+b.h/2-12,b.w,24,s,t,14,t.muted,'center')}
  out.empty.opacity=total==0 and 1 or 0
  for j,a in ipairs(segments)do inks[j]=U.color(a.color,colors[(j-1)%#colors+1]);out.legends[j]=legend(a,j,#segments,w,h,s,t,inks[j])end
  local cursor=b.x;local labelSlot=b.w/#columns
  for i,a in ipairs(columns)do
   local width=total>0 and b.w*(sums[i]/total) or 0;local top=b.y+b.h;local alpha=selectedOpacity(s,a.id)
   local labelCenter=b.x+(i-.5)*labelSlot;local shapes={}
   for j,value in ipairs(a.values)do
    local height=sums[i]>0 and b.h*(value/sums[i])*p or 0;top=top-height
    shapes[j]={x=cursor,y=top,width=width,height=height,fill=inks[j],opacity=alpha}
   end
   out.columns[i]={segments=shapes,
    leader={data=U.path({{cursor+width/2,b.y+b.h+2},{cursor+width/2,b.y+b.h+6},{labelCenter,b.y+b.h+13}}),opacity=width>0 and .55 or 0},
    label=text(U.string(a.label,'column label',a.id),b.x+(i-1)*labelSlot+2,b.y+b.h+14,labelSlot-4,20,s,t,11,t.foreground,'center'),
    total=text(fmt(sums[i]),b.x+(i-1)*labelSlot+2,b.y+b.h+34,labelSlot-4,18,s,t,10,t.muted,'center',true)}
   cursor=cursor+width
  end;return out
 end
 return U.build(parent,o,t,640,360,320,240,view,function(n,w,h,initial)
  local p={title=U.label(n,t),total=U.label(n,t),columns={},by_id={},legends={}}
  local segments=U.records(initial.segments,'segments',mekkoSegments,1,6)
  for i,a in ipairs(U.records(initial.columns,'columns',mekkoColumns,1,8))do
   local q={segments={},by_id={},leader=n:path{fill='#00000000',stroke=t.muted,stroke_width=1},label=U.label(n,t),total=U.label(n,t)}
   for j,b in ipairs(segments)do local shape=n:rectangle{};q.segments[j]=shape;q.by_id[b.id]=shape end;p.columns[i]=q;p.by_id[a.id]=q
  end
  for j=1,#segments do p.legends[j]=legendPart(n,t)end;p.empty=U.label(n,t);return p
 end,function(p,bind)
  for _,key in ipairs{'title','total','empty'}do bind(p[key],function(v)return v[key]end)end
  for i,q in ipairs(p.columns)do
   for j,n in ipairs(q.segments)do bind(n,function(v)return v.columns[i].segments[j]end)end
   for _,key in ipairs{'leader','label','total'}do bind(q[key],function(v)return v.columns[i][key]end)end
  end
  for i,q in ipairs(p.legends)do bindLegend(bind,q,function(v)return v.legends[i]end)end
 end)
end)

local quadrantRegions={{id='explore',label='Explore'},{id='prioritize',label='Prioritize'},{id='reconsider',label='Reconsider'},{id='maintain',label='Maintain'}}
local quadrantPoints={{id='alpha',label='Alpha',x=24,y=75},{id='beta',label='Beta',x=74,y=82},{id='gamma',label='Gamma',x=66,y=28},{id='delta',label='Delta',x=34,y=24}}
H.named('quadrant_chart',function(parent,o,t)
 local function view(s,ctx,w,h,initial)
  local points=items(s,initial,'points',quadrantPoints,0,32);local regions=items(s,initial,'regions',quadrantRegions,4,4);selection(s,points)
  local xmin,xmax=domain(s,'x_min','x_max',0,100);local ymin,ymax=domain(s,'y_min','y_max',0,100)
  local sx=U.number(s.split_x,'split_x',xmin+(xmax-xmin)/2);local sy=U.number(s.split_y,'split_y',ymin+(ymax-ymin)/2)
  assert(sx>xmin and sx<xmax and sy>ymin and sy<ymax,'quadrant splits must lie strictly inside their domains')
  local radius=U.number(s.radius,'radius',5,2,10);local show=U.boolean(s.show_labels,'show_labels',true);local p=progress(s)
  local b={x=56,y=44,w=w-72,h=h-112};local function x(v)return b.x+(v-xmin)/(xmax-xmin)*b.w end
  local function y(v)return b.y+b.h-(v-ymin)/(ymax-ymin)*b.h end;local splitx,splity=x(sx),y(sy)
  local colors={t.info,t.success,t.error,t.warning};local inks={};local out={regions={},points={},axes=axesView(b,xmin,xmax,ymin,ymax,s,t),
   title=text(U.string(s.title,'title','Quadrants'),16,7,(w-32)*.5,25,s,t,18),
   reference=text('Split '..fmt(sx)..' / '..fmt(sy),w*.52,7,w*.48-16,25,s,t,11,t.muted,'right',true),
   x_label=text(U.string(s.x_label,'x_label','Effort'),b.x,h-45,b.w,18,s,t,11,t.muted,'center'),
   y_label=text(U.string(s.y_label,'y_label','Impact'),b.x,28,b.w,14,s,t,10,t.muted),
   split_x={data=U.path({{splitx,b.y},{splitx,b.y+b.h}})},split_y={data=U.path({{b.x,splity},{b.x+b.w,splity}})}}
  local bounds={{b.x,b.y,splitx-b.x,splity-b.y},{splitx,b.y,b.x+b.w-splitx,splity-b.y},
   {b.x,splity,splitx-b.x,b.y+b.h-splity},{splitx,splity,b.x+b.w-splitx,b.y+b.h-splity}}
  for i,a in ipairs(regions)do local r=bounds[i];inks[i]=U.color(a.color,colors[i]);out.regions[i]={shape={x=r[1],y=r[2],width=r[3],height=r[4],fill=inks[i],opacity=.14},legend=legend(a,i,4,w,h,s,t,inks[i])}end
  for i,a in ipairs(points)do
   local vx,vy=U.number(a.x,'point x',nil,xmin,xmax),U.number(a.y,'point y',nil,ymin,ymax)
   local xx,yy=splitx+(x(vx)-splitx)*p,splity+(y(vy)-splity)*p
   local region=vy>=sy and (vx<sx and 1 or 2) or (vx<sx and 3 or 4);local ink=U.color(a.color,inks[region]);local alpha=selectedOpacity(s,a.id)
   local lw=math.min(100,b.w*.32);local lx=U.clamp(xx+radius+4,b.x+3,b.x+b.w-lw-3)
   local ly=U.clamp(yy-22,b.y+2,b.y+b.h-22)
   out.points[i]={point={x=xx-radius,y=yy-radius,width=2*radius,height=2*radius,fill=ink,opacity=alpha},
    label=text(U.string(a.label,'point label',a.id),lx,ly,lw,20,s,t,11,ink)}
   out.points[i].label.opacity=show and p*alpha or 0
  end;return out
 end
 return U.build(parent,o,t,640,360,320,240,view,function(n,w,h,initial)
  local p={title=U.label(n,t),reference=U.label(n,t),x_label=U.label(n,t),y_label=U.label(n,t),regions={},regions_by_id={},points={},by_id={}}
  for i,a in ipairs(U.records(initial.regions,'regions',quadrantRegions,4,4))do local q={shape=n:rectangle{},legend=legendPart(n,t)};p.regions[i]=q;p.regions_by_id[a.id]=q end
  p.axes=axesPart(n,t,5,3);p.split_x=n:path{fill='#00000000',stroke=t.muted,stroke_width=1.5};p.split_y=n:path{fill='#00000000',stroke=t.muted,stroke_width=1.5}
  for i,a in ipairs(U.records(initial.points,'points',quadrantPoints,0,32))do local q={point=n:ellipse{},label=U.label(n,t)};p.points[i]=q;p.by_id[a.id]=q end;return p
 end,function(p,bind)
  for _,key in ipairs{'title','reference','x_label','y_label','split_x','split_y'}do bind(p[key],function(v)return v[key]end)end;bindAxes(bind,p.axes)
  for i,q in ipairs(p.regions)do bind(q.shape,function(v)return v.regions[i].shape end);bindLegend(bind,q.legend,function(v)return v.regions[i].legend end)end
  for i,q in ipairs(p.points)do bind(q.point,function(v)return v.points[i].point end);bind(q.label,function(v)return v.points[i].label end)end
 end,{'radius','show_labels'})
end)

end
