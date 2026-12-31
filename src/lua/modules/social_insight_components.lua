
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local function palette(s,t)
 return{ink=U.color(s.color,t.foreground),muted=U.color(s.muted_color,t.muted),accent=U.color(s.accent,t.accent),
  surface=U.color(s.surface_color,t.surface),alt=U.color(s.secondary_color,t.surface_alt),border=U.color(s.border_color,t.border),
  success=U.color(s.success_color,t.success),error=U.color(s.error_color,t.error)}
end
local function text(s,t,value,x,y,w,h,size,color,weight,align,lines,exact)
 return U.text(value,x,y,w,h,t,{font_size=math.max(8,math.floor((s.font_size or 16)*(size or 1))),font_family=s.font_family or t.font_family,
  font_weight=weight or 500,color=color,align=align,lines=lines,truncate=not exact})
end
local function callback(v,key)assert(v==nil or type(v)=='function',key..' must be a callback')end
local function records(s,initial,key,defaults,lo,hi)
 local a=U.records(s[key],key,defaults,lo,hi);U.same_records(a,U.records(initial[key],key,defaults,lo,hi),key);return a
end
local function selected(s,a)
 local id=U.string(s.selected,'selected','');local found=id=='';for _,v in ipairs(a)do if v.id==id then found=true end end
 assert(found,'selected must reference an existing ID');return id
end
local function count(v,key,d)return U.integer(v,key,d or 0,0,1000000000000)end
local function fmt(v)return M.text.format_number(v,{decimals=0,grouping=true})end
local function decimal(v)return ('%.2f'):format(v):gsub('0+$',''):gsub('%.$','')end
local function percent(v)return decimal(v)..'%'end
local function clock(v)v=math.floor(v);return ('%d:%02d'):format(math.floor(v/60),v%60)end
local function card(n,w,h,t)return H.rect(n,1,1,w-2,h-2,t.surface,16,{stroke=t.border,stroke_width=1})end
local function fields(p,names,n,t)for _,k in ipairs(names)do p[k]=U.label(n,t)end end
local function bind_fields(p,bind,names,select)
 for _,k in ipairs(names)do bind(p[k],function(v)return (select and select(v)or v)[k]end)end
end
local function mix(a,b,u)
 local out={'#'};for i=2,8,2 do local av=tonumber(a:sub(i,i+1),16);local bv=tonumber(b:sub(i,i+1),16)
  out[#out+1]=('%02x'):format(math.floor(av+(bv-av)*u+.5))end;return table.concat(out)
end
local metricDefaults={{id='reach',label='Reach',value=28400,previous=22100},{id='impressions',label='Impressions',value=41200,previous=36400},
 {id='saves',label='Saves',value=842,previous=620},{id='shares',label='Shares',value=318,previous=280}}
H.named('post_insights',function(parent,o,t)
 return U.build(parent,o,t,640,380,360,260,function(s,ctx,w,h,initial)
  local p=palette(s,t);callback(s.preview,'preview');local a=records(s,initial,'metrics',metricDefaults,1,4)
  local reveal=U.number(s.reveal,'reveal',1,0,1);local columns=#a==1 and 1 or 2;local rows=math.ceil(#a/columns)
  local x=w*.31;local cw=(w-x-20)/columns;local rh=(h-96)/rows;local v={palette=p,metrics={}}
  v.title=text(s,t,U.string(s.title,'title','Post insights'),20,10,w*.62,36,1.25,p.ink,700)
  v.period=text(s,t,U.string(s.period,'period','Last 7 days'),w*.65,14,w*.35-20,28,.78,p.muted,500,'right')
  v.caption=text(s,t,U.string(s.caption,'caption','Published post'),20,h-50,w*.25,32,.75,p.muted,500,'center',2)
  for i,item in ipairs(a)do
   local value=count(item.value,'metric value');local previous=count(item.previous,'previous value');local change=previous==0 and (value==0 and '0%' or 'New') or
    ((value>previous and '+' or value<previous and '−' or '')..percent(math.abs(value-previous)/previous*100))
   local q={root={opacity=U.clamp(reveal*#a-i+1)},background={fill=p.alt}}
   q.label=text(s,t,U.string(item.label,'metric label',item.id),14,10,cw-36,rh*.23,.8,p.muted)
   q.value=text(s,t,fmt(value),14,rh*.30,cw-36,rh*.28,1.65,p.ink,700,'left',1,true)
   q.change=text(s,t,change,14,rh*.63,cw-36,rh*.19,.78,value<previous and p.error or p.success,600,'left',1,true)
   v.metrics[item.id]=q
  end;return v
 end,function(n,w,h,initial)
  local p={background=card(n,w,h,t),metrics={}};fields(p,{'title','period','caption'},n,t)
  p.preview=U.slot(n,20,70,w*.25,h-130,initial.preview)
  if not initial.preview then
   p.preview_background=H.rect(p.preview.content,0,0,w*.25,h-130,t.surface_alt,10)
   local side=math.min(w*.17,(h-130)*.48)
   p.preview_accent=p.preview.content:ellipse{x=(w*.25-side)/2,y=(h-130-side)/2,width=side,height=side,fill=t.accent}
   p.preview_strip=p.preview.content:rectangle{x=0,y=(h-130)*.72,width=w*.25,height=(h-130)*.28,fill=t.border}
  end
  local a=U.records(initial.metrics,'metrics',metricDefaults,1,4);local columns=#a==1 and 1 or 2;local rows=math.ceil(#a/columns)
  local x=w*.31;local cw=(w-x-20)/columns;local rh=(h-96)/rows
  for i,item in ipairs(a)do local q={root=n:group{x=x+(i-1)%columns*cw,y=70+math.floor((i-1)/columns)*rh,width=cw-10,height=rh-10}}
   q.background=H.rect(q.root,0,0,cw-10,rh-10,t.surface_alt,10);fields(q,{'label','value','change'},q.root,t);p.metrics[item.id]=q
  end;return p
 end,function(p,bind)
  bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end);bind_fields(p,bind,{'title','period','caption'})
  if p.preview_background then
   bind(p.preview_background,function(v)return{fill=v.palette.alt}end)
   bind(p.preview_accent,function(v)return{fill=v.palette.accent}end)
   bind(p.preview_strip,function(v)return{fill=v.palette.border}end)
  end
  for id,q in pairs(p.metrics)do bind_fields(q,bind,{'root','background','label','value','change'},function(v)return v.metrics[id]end)end
 end,{'preview'})
end)

local retentionDefaults={{id='start',time=0,value=100},{id='a',time=10,value=86},{id='b',time=20,value=78},
 {id='c',time=30,value=69},{id='d',time=45,value=63},{id='end',time=60,value=57}}
H.named('video_retention',function(parent,o,t)
 return U.build(parent,o,t,640,360,360,240,function(s,ctx,w,h,initial)
  local p=palette(s,t);local samples=records(s,initial,'samples',retentionDefaults,2,64);local times,values={},{}
  for i,item in ipairs(samples)do
   times[i]=U.number(item.time,'sample time',nil,0,86400);values[i]=U.number(item.value,'retention',100,0,100)
   assert(i==1 and times[i]==0 or i>1 and times[i]>times[i-1],'retention times must start at zero and strictly increase')
  end
  local duration=times[#times];local playhead=U.number(s.playhead,'playhead',0,0,duration);local reveal=U.number(s.reveal,'reveal',1,0,1)
  local value=values[#values];for i=2,#times do if playhead<=times[i]then local u=(playhead-times[i-1])/(times[i]-times[i-1]);value=values[i-1]+(values[i]-values[i-1])*u;break end end
  local x,y,pw,ph=52,80,w-80,h-136;local points={}
  for i=1,#samples do points[i]={times[i]/duration*pw,ph*(1-values[i]/100)}end
  local area={{0,ph}};for _,a in ipairs(points)do area[#area+1]=a end;area[#area+1]={pw,ph}
  local v={palette=p,ticks={}}
  v.title=text(s,t,U.string(s.title,'title','Video retention'),20,10,w*.52,34,1.25,p.ink,700)
  v.readout=text(s,t,clock(playhead)..' · '..percent(value),w*.54,12,w*.46-20,30,1.05,p.accent,700,'right',1,true)
  v.clip={width=reveal==0 and 0 or pw*reveal+4};v.curve={data=U.path(points),stroke=p.accent};v.area={data=U.path(area,true),fill='#22'..p.accent:sub(4)}
  local mx=playhead/duration*pw;local my=ph*(1-value/100)
  v.playhead={data=U.path{{x+mx,y},{x+mx,y+ph}},stroke=p.muted,opacity=playhead/duration<=reveal and 1 or 0}
  v.marker={x=x+mx-4,y=y+my-4,fill=p.accent,stroke=p.surface,opacity=playhead/duration<=reveal and 1 or 0}
  for i=1,3 do v.ticks[i]=text(s,t,clock(duration*(i-1)/2),x+(i-1)*pw/2-30,y+ph+9,60,20,.7,p.muted,500,'center',1,true)end
  return v
 end,function(n,w,h,initial)
  local p={background=card(n,w,h,t),ticks={}};fields(p,{'title','readout'},n,t)
  local x,y,pw,ph=52,80,w-80,h-136
  for i=0,4 do H.line(n,x,y+i*ph/4,x+pw,y+i*ph/4,t.border,1)
   local a=U.text(tostring(100-i*25)..'%',5,y+i*ph/4-8,38,16,t,{font_size=10,color=t.muted,align='right'})
   n:text(a)
  end
  p.plot_clip=n:clip{x=x-2,y=y-2,width=pw+4,height=ph+4};p.reveal_clip=p.plot_clip:clip{width=pw+4,height=ph+4}
  p.area=p.reveal_clip:path{x=2,y=2,fill=t.accent};p.curve=p.reveal_clip:path{x=2,y=2,fill='#00000000',stroke=t.accent,stroke_width=2.5,stroke_join='round',stroke_cap='round'}
  p.playhead=n:path{fill='#00000000',stroke=t.muted,stroke_width=1};p.marker=n:ellipse{width=8,height=8,fill=t.accent,stroke=t.surface,stroke_width=1.5}
  for i=1,3 do p.ticks[i]=U.label(n,t)end;return p
 end,function(p,bind)
  bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end);bind_fields(p,bind,{'title','readout','curve','area','playhead','marker'})
  bind(p.reveal_clip,function(v)return v.clip end);for i,n in ipairs(p.ticks)do bind(n,function(v)return v.ticks[i]end)end
 end)
end)

local audienceDefaults={{id='young',label='18–24',value=2400},{id='core',label='25–34',value=4800},
 {id='mid',label='35–44',value=1900},{id='older',label='45+',value=900}}
local function sector(cx,cy,r,inner,start,sweep)
 if sweep<=0 then return ''end
 local function point(radius,a)return cx+radius*math.cos(a),cy+radius*math.sin(a)end
 local x,y=point(r,start);local out={('M %.10g %.10g'):format(x,y)};local steps=math.ceil(sweep/math.pi)
 for i=1,steps do x,y=point(r,start+sweep*i/steps);out[#out+1]=('A %.10g %.10g 0 0 1 %.10g %.10g'):format(r,r,x,y)end
 x,y=point(inner,start+sweep);out[#out+1]=('L %.10g %.10g'):format(x,y)
 for i=1,steps do x,y=point(inner,start+sweep-sweep*i/steps);out[#out+1]=('A %.10g %.10g 0 0 0 %.10g %.10g'):format(inner,inner,x,y)end
 return table.concat(out,' ')..' Z'
end
H.named('audience_breakdown',function(parent,o,t)
 return U.build(parent,o,t,640,380,360,250,function(s,ctx,w,h,initial)
  local p=palette(s,t);local a=records(s,initial,'items',audienceDefaults,0,8);local active=selected(s,a);local reveal=U.number(s.reveal,'reveal',1,0,1)
  local total=0;for _,item in ipairs(a)do total=total+count(item.value,'audience count')end
  local colors={p.accent,t.info,t.warning,t.error,t.success,'#c5a2e8','#82c4d2','#daa5bc'}
  local cx,cy,r=w*.24,h*.56,math.min(w*.18,h*.30);local rh=(h-88)/math.max(1,#a)
  assert(#a==0 or rh>=28,'audience rows need at least 28 pixels each')
  local v={palette=p,items={}};v.title=text(s,t,U.string(s.title,'title','Audience breakdown'),20,10,w-40,38,1.25,p.ink,700)
  v.total=text(s,t,fmt(total),cx-r*.65,cy-17,r*1.3,30,1.5,p.ink,700,'center',1,true)
  v.caption=text(s,t,U.string(s.unit,'unit','people'),cx-r*.65,cy+16,r*1.3,20,.7,p.muted,500,'center')
  v.empty=text(s,t,'No audience data',w*.48,76,w*.52-24,h-100,.9,p.muted,500,'center');v.empty.opacity=#a==0 and 1 or 0
  local start=-math.pi/2;local consumed=0
  for i,item in ipairs(a)do
   local value=count(item.value,'audience count');local fraction=total==0 and 0 or value/total;local color=U.color(item.color,colors[i])
   local shown=math.max(0,math.min(fraction,reveal-consumed));local q={}
   q.arc={data=sector(cx,cy,r,r*.66,start,shown*2*math.pi),fill=color,opacity=(active=='' or active==item.id)and 1 or .38}
   q.swatch={fill=color};q.label=text(s,t,U.string(item.label,'audience label',item.id),18,0,w*.30-24,rh*.48,.88,p.ink,600)
   q.count=text(s,t,fmt(value),18,rh*.49,w*.30-24,rh*.36,.72,p.muted,500,'left',1,true)
   q.percentage=text(s,t,percent(fraction*100),w*.30,0,w*.22-36,rh*.9,1,p.accent,700,'right',1,true)
   v.items[item.id]=q;start=start+fraction*2*math.pi;consumed=consumed+fraction
  end;return v
 end,function(n,w,h,initial)
  local p={background=card(n,w,h,t),items={}};fields(p,{'title','total','caption','empty'},n,t)
  local a=U.records(initial.items,'items',audienceDefaults,0,8);local rh=(h-88)/math.max(1,#a)
  for i,item in ipairs(a)do local q={arc=n:path{fill=t.accent},root=n:group{x=w*.47,y=72+(i-1)*rh,width=w*.53-20,height=rh}}
   q.swatch=H.rect(q.root,0,7,9,9,t.accent,2);fields(q,{'label','count','percentage'},q.root,t);p.items[item.id]=q
  end;return p
 end,function(p,bind)
  bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end);bind_fields(p,bind,{'title','total','caption','empty'})
  for id,q in pairs(p.items)do bind_fields(q,bind,{'arc','swatch','label','count','percentage'},function(v)return v.items[id]end)end
 end)
end)

local heatHours={0,4,8,12,16,20};local dayNames={'Mon','Tue','Wed','Thu','Fri','Sat','Sun'}
local heatDefaults={{3,1,12,26,18,9},{2,1,15,28,22,11},{2,2,17,32,26,15},{4,2,20,38,29,18},{5,3,18,28,32,24},{8,5,12,21,27,31},{7,4,10,19,22,26}}
local function heat_values(s)
 local hours=U.array(s.hours==nil and heatHours or s.hours,'hours',1,24)
 for i,v in ipairs(hours)do U.integer(v,'hour',nil,0,23);assert(i==1 or v>hours[i-1],'hours must strictly increase')end
 local values=s.values
 if values==nil then
  values={};for r=1,7 do values[r]={};for c=1,#hours do values[r][c]=#hours==6 and heatDefaults[r][c]or 0 end end
 end
 U.array(values,'values',7,7);local maximum=0
 for r,row in ipairs(values)do U.array(row,'heatmap row',#hours,#hours);for _,v in ipairs(row)do maximum=math.max(maximum,U.integer(v,'interactions',nil,0,1000000000))end end
 return hours,values,maximum
end
H.named('engagement_heatmap',function(parent,o,t)
 return U.build(parent,o,t,720,400,420,300,function(s,ctx,w,h,initial)
  local p=palette(s,t);local hours,values,maximum=heat_values(s);local limit=U.number(s.max_value,'max_value',maximum,maximum,1000000000)
  local day=U.integer(s.selected_day,'selected_day',4,1,7);local hour=U.integer(s.selected_hour,'selected_hour',math.min(4,#hours),1,#hours)
  local reveal=U.number(s.reveal,'reveal',1,0,1);local v={palette=p,cells={}}
  v.title=text(s,t,U.string(s.title,'title','When your audience engages'),20,10,w-40,34,1.2,p.ink,700)
  v.readout=text(s,t,dayNames[day]..(' · %02d:00 · '):format(hours[hour])..fmt(values[day][hour])..' interactions',20,h-42,w-40,26,.9,p.ink,600,'center',1,true)
  v.legend=text(s,t,'0  →  '..fmt(limit)..' interactions',w*.48,h-77,w*.52-24,20,.7,p.muted,500,'right',1,true)
  for r,row in ipairs(values)do v.cells[r]={};for c,value in ipairs(row)do
   v.cells[r][c]={fill=mix(p.alt,p.accent,limit==0 and 0 or value/limit),opacity=U.clamp(reveal*7-r+1),stroke=r==day and c==hour and p.ink or '#00000000',stroke_width=2}
  end end;return v
 end,function(n,w,h,initial)
  local p={background=card(n,w,h,t),cells={}};fields(p,{'title','readout','legend'},n,t)
  local hours=heat_values(initial);local x,y,pw,ph=60,64,w-84,h-162;local cw,ch=pw/#hours,ph/7
  for r=1,7 do
   n:text(U.text(dayNames[r],10,y+(r-1)*ch,40,ch,t,{font_size=12,color=t.muted,align='right'}));p.cells[r]={}
   for c=1,#hours do p.cells[r][c]=H.rect(n,x+(c-1)*cw+2,y+(r-1)*ch+2,cw-4,ch-4,t.surface_alt,3)end
  end
  for i,hour in ipairs(hours)do n:text(U.text(('%02d'):format(hour),x+(i-1)*cw,y+ph+5,cw,18,t,{font_size=10,color=t.muted,align='center'}))end
  n:text(U.text('Local hour',x,h-77,w*.32,20,t,{font_size=11,color=t.muted}));return p
 end,function(p,bind)
  bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end);bind_fields(p,bind,{'title','readout','legend'})
  for r,row in ipairs(p.cells)do for c,n in ipairs(row)do bind(n,function(v)return v.cells[r][c]end)end end
 end,{'hours'})
end)

local scheduleDefaults={{id='morning',date='Oct 22',time='09:00',channel='Short video',title='A useful design tip',status='published'},
 {id='midday',date='Oct 22',time='13:30',channel='Carousel',title='The process, step by step',status='queued'},
 {id='evening',date='Oct 23',time='18:00',channel='Story',title='Behind the scenes',status='draft'}}
H.named('posting_schedule',function(parent,o,t)
 return U.build(parent,o,t,640,400,400,180,function(s,ctx,w,h,initial)
  local p=palette(s,t);local a=records(s,initial,'items',scheduleDefaults,0,6);local active=selected(s,a);local reveal=U.number(s.reveal,'reveal',1,0,1)
  local rh=(h-76)/math.max(1,#a);assert(#a==0 or rh>=54,'posting rows need at least 54 pixels each')
  local v={palette=p,items={}};v.title=text(s,t,U.string(s.title,'title','Publishing plan'),20,10,w*.6,36,1.25,p.ink,700)
  v.timezone=text(s,t,U.string(s.timezone,'timezone','Local time'),w*.63,14,w*.37-20,28,.75,p.muted,500,'right')
  v.empty=text(s,t,'Nothing scheduled yet',20,70,w-40,h-90,1,p.muted,500,'center');v.empty.opacity=#a==0 and 1 or 0
  for i,item in ipairs(a)do
   local status=U.string(item.status,'status','draft');local labels={draft='Draft',queued='Queued',published='Published'};assert(labels[status],'invalid posting status')
   local q={root={opacity=U.clamp(reveal*#a-i+1)},background={fill=item.id==active and p.alt or p.surface},dot={fill=status=='published' and p.success or status=='queued' and p.accent or p.muted}}
   q.time=text(s,t,U.string(item.time,'scheduled time','09:00'),0,2,70,rh*.45,.95,p.ink,700,'center')
   q.date=text(s,t,U.string(item.date,'scheduled date','Today'),0,rh*.49,70,rh*.3,.68,p.muted,500,'center')
   q.channel=text(s,t,U.string(item.channel,'channel','Post'),110,3,w-256,rh*.35,.75,p.accent,600)
   q.title=text(s,t,U.string(item.title,'post title','Untitled post'),110,rh*.39,w-256,rh*.43,1,p.ink,600)
   q.status=text(s,t,labels[status],w-130,4,98,rh-12,.77,status=='published' and p.success or status=='queued' and p.accent or p.muted,600,'center',1,true)
   v.items[item.id]=q
  end;return v
 end,function(n,w,h,initial)
  local p={background=card(n,w,h,t),items={}};fields(p,{'title','timezone','empty'},n,t);H.line(n,20,60,w-20,60,t.border,1)
  local a=U.records(initial.items,'items',scheduleDefaults,0,6);local rh=(h-76)/math.max(1,#a)
  if #a>1 then p.guide=H.line(n,102,70+rh/2,102,70+(#a-.5)*rh,t.border,1.5)end
  for i,item in ipairs(a)do local q={root=n:group{x=12,y=70+(i-1)*rh,width=w-24,height=rh}}
   q.background=H.rect(q.root,100,0,w-124,rh-5,t.surface,9);q.dot=q.root:ellipse{x=86,y=rh/2-4,width=8,height=8,fill=t.accent}
   fields(q,{'time','date','channel','title','status'},q.root,t);p.items[item.id]=q
  end;return p
 end,function(p,bind)
  bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end);bind_fields(p,bind,{'title','timezone','empty'})
  for id,q in pairs(p.items)do bind_fields(q,bind,{'root','background','dot','time','date','channel','title','status'},function(v)return v.items[id]end)end
 end)
end)
end
