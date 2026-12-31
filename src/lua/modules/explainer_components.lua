
return function(M,H)
local R=H.R
local named,finite,rect,label,root,component=H.named,H.finite,H.rect,H.label,H.root,H.component
local integer,clamp=H.integer,H.clamp
local function positive(v,k,d) v=finite(v,k,d);assert(v>0,k..' must be positive');return v end
local function nonnegative(v,k,d) v=finite(v,k,d);assert(v>=0,k..' must be non-negative');return v end
local function whole(v,k,d,lo,hi) v=finite(v,k,d);assert(v%1==0 and v>=lo and v<=hi,k..' is out of range');return v end
local function list(v,k,limit)
  assert(type(v)=='table',k..' must be a dense array');assert(#v<=(limit or 128),k..' exceeds capacity')
  for i in pairs(v) do assert(type(i)=='number' and i%1==0 and i>=1 and i<=#v,k..' must be a dense array') end;return v
end
local function records(v,k,limit)
  local out,seen={},{}
  for i,a in ipairs(list(v or {},k,limit)) do
    if type(a)=='string' then a={id=a,label=a} end;assert(type(a)=='table',k..' entries must be records')
    local id=a.id or tostring(i);assert((type(id)=='string' or type(id)=='number') and not seen[id],k..' IDs must be unique')
    seen[id]=true;local b={};for key,value in pairs(a) do b[key]=value end;b.id=id;b.label=tostring(a.label or id);out[i]=b
  end;return out
end
local function keys(a) local out={};for i,v in ipairs(a) do out[i]=v.id end;return out end
local function index(a,ids,k) local out={};for id,v in pairs(H.indexById(a,ids,k)) do out[id]=v.item end;return out end
local function known(id,ids,k) assert(id~=nil,k..' requires an ID');H.indexById({{id=id}},ids,k);return id end
local function clock(s,ctx) return finite(s.time,'time',ctx.time or 0)-finite(s.time_offset,'time_offset',0) end
local function progress(time,at,duration,animate)
  if at==nil then return 1 end;at=nonnegative(at,'at')
  if animate==false then return 1 end
  return duration==0 and (time>=at and 1 or 0) or clamp((time-at)/duration)
end
local function fitter(t)
  local cache,count={},0
  return function(value,w,h,px,s,lines)
    value=tostring(value or '');w,h=math.max(1,w),math.max(1,h)
    local family=s.font_family or t.font_family;local weight=integer(s.font_weight,'font_weight',500,1000)
    local key=table.concat({value,w,h,px,family,weight,lines or 1},'\0')
    if not cache[key] then
      if count>=512 then cache={};count=0 end
      local fitted,metrics=M.text.fit_text(value,{width=w,height=h,min_font_size=math.min(10,px),max_font_size=px,
        font_family=family,font_weight=weight,max_lines=lines or 1,wrap='word'})
      fitted.measured_width=metrics.width;cache[key]=fitted;count=count+1
    end;return cache[key]
  end
end
local function mix(a,b,p)
  assert(type(a)=='string' and a:match('^#%x%x%x%x%x%x$') and type(b)=='string' and b:match('^#%x%x%x%x%x%x$'),'interpolated colors require #RRGGBB')
  local c={};for i=2,6,2 do local x,y=tonumber(a:sub(i,i+1),16),tonumber(b:sub(i,i+1),16);c[#c+1]=math.floor(x+(y-x)*clamp(p)+.5) end
  return ('#%02x%02x%02x'):format(table.unpack(c))
end
local monthNames={'Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'}
local function leap(y) return y%4==0 and (y%100~=0 or y%400==0) end
local function yearStart(y) local a=y-1;return 365*a+a//4-a//100+a//400 end
local function monthDays(y,m) return m==2 and (leap(y) and 29 or 28) or (m==4 or m==6 or m==9 or m==11) and 30 or 31 end
local function parseDate(value)
  assert(type(value)=='string','dates must use YYYY-MM-DD');local y,m,d=value:match('^(%d%d%d%d)%-(%d%d)%-(%d%d)$')
  y,m,d=tonumber(y),tonumber(m),tonumber(d);assert(y and y>=1 and y<=9999 and m>=1 and m<=12 and d>=1 and d<=monthDays(y,m),'invalid Gregorian date')
  local day=yearStart(y)+d-1;for i=1,m-1 do day=day+monthDays(y,i) end;return day
end
local function civil(day)
  assert(day>=0 and day<yearStart(10000),'date is outside years 0001–9999')
  local y=math.floor(day/365.2425)+1
  while yearStart(y)>day do y=y-1 end;while yearStart(y+1)<=day do y=y+1 end
  local rem=day-yearStart(y);local m=1;while rem>=monthDays(y,m) do rem=rem-monthDays(y,m);m=m+1 end
  return ('%04d-%02d-%02d'):format(y,m,rem+1),y,m,rem+1
end
named('calendar_heatmap',function(parent,o,t)
  local w,h=positive(o.width,'width',760),positive(o.height,'height',220)
  local start= parseDate(o.start_date or '2000-01-01');local finish=o.end_date and parseDate(o.end_date) or start+364
  assert(finish>=start and finish-start<1096,'calendar range must contain 1–1096 days');civil(finish)
  local week=o.week_start or 'monday';assert(week=='monday' or week=='sunday','week_start must be monday or sunday')
  local offset=(start+(week=='sunday' and 1 or 0))%7;local columns=math.ceil((finish-start+1+offset)/7)
  local n=root(parent,o,w,h);local parts={days={},by_date={},months={},weekdays={},legend={}}
  local months={};local previous
  for day=start,finish do local date,y,m,d=civil(day);local p=rect(n,0,0,1,1,t.surface_alt,2,{stroke_width=1});parts.days[#parts.days+1]=p;parts.by_date[date]=p
    if m~=previous then months[#months+1]={day=day,month=m,year=y};previous=m;parts.months[#months]=label(n,'',0,0,42,24,t,11,t.muted) end
  end
  for i=1,7 do parts.weekdays[i]=label(n,'',0,0,36,22,t,11,t.muted,{text_align='right'}) end
  for i=1,5 do parts.legend[i]=rect(n,0,0,12,12,t.accent,2) end
  parts.less=label(n,'Less',0,0,36,20,t,11,t.muted);parts.more=label(n,'More',0,0,36,20,t,11,t.muted)
  parts.selection=label(n,'',0,0,w,24,t,12,t.foreground)
  local fit=fitter(t)
  local c,bind=component(n,parts,o,function(s)
    assert(s.start_date==nil or parseDate(s.start_date)==start,'calendar start_date is fixed');assert(s.end_date==nil or parseDate(s.end_date)==finish,'calendar end_date is fixed');assert((s.week_start or 'monday')==week,'week_start is fixed')
    local data={};local max=0
    for _,a in ipairs(list(s.items or {},'calendar items',1096)) do assert(type(a)=='table','calendar items require date/value records');local day=parseDate(a.date)
      assert(day>=start and day<=finish and not data[a.date],'calendar dates must be unique and inside the range');local v=nonnegative(a.value,'calendar value',0);data[a.date]={value=v,color=a.color};max=math.max(max,v)
    end
    local lo=nonnegative(s.min,'calendar min',0);local hi=positive(s.max,'calendar max',max>0 and max or 1);assert(hi>lo,'calendar max must exceed min')
    local left=s.show_weekdays==false and 0 or 42;local top=s.show_months==false and 0 or 28;local bottom=s.show_legend==false and 30 or 54
    local gap=nonnegative(s.gap,'calendar gap',3);local size=positive(s.cell_size,'cell_size',math.min(22,(w-left-(columns-1)*gap)/columns,(h-top-bottom-6*gap)/7))
    assert(left+columns*size+(columns-1)*gap<=w and top+7*size+6*gap+bottom<=h,'calendar cells do not fit their bounds')
    local palette=s.colors or {s.empty_color or t.surface_alt,s.color or t.accent};list(palette,'calendar colors',8);assert(#palette>=2,'calendar needs at least two colors')
    local function color(p) local at=clamp(p)*(#palette-1);local i=math.min(#palette-1,math.floor(at)+1);return mix(palette[i],palette[i+1],at-(i-1)) end
    local out={days={},months={},weekdays={},legend={},family=s.font_family or t.font_family,show_months=s.show_months~=false,show_weekdays=s.show_weekdays~=false,show_legend=s.show_legend~=false}
    local selected=s.selected_date;if selected~=nil then local day=parseDate(selected);assert(day>=start and day<=finish,'selection is outside the calendar') end
    for day=start,finish do local date=civil(day);local at=day-start+offset;local item=data[date]
      out.days[date]={x=left+(at//7)*(size+gap),y=top+(at%7)*(size+gap),width=size,height=size,
        fill=item and (item.color or color((item.value-lo)/(hi-lo))) or s.missing_color or t.background,
        opacity=item and 1 or finite(s.missing_opacity,'missing_opacity',.45),stroke=selected==date and (s.selection_color or t.warning) or t.border,stroke_width=selected==date and 2 or .5}
      assert(out.days[date].opacity>=0 and out.days[date].opacity<=1,'missing_opacity must be 0 to 1')
    end
    for i,a in ipairs(months) do local at=a.day-start+offset;local x=left+(at//7)*(size+gap)
      local nextX=months[i+1] and left+((months[i+1].day-start+offset)//7)*(size+gap) or w
      local visible=nextX>x;local lw=math.max(1,math.min(72,nextX-x-4))
      local f=fit(monthNames[a.month]..(finish-start>=365 and (i==1 or a.month==1) and ' '..a.year or ''),lw,24,11,s)
      out.months[i]={x=x,y=0,text=f.text,w=lw,font=f.font_size,visible=visible}
    end
    local dayNames=week=='monday' and {'Mon','Tue','Wed','Thu','Fri','Sat','Sun'} or {'Sun','Mon','Tue','Wed','Thu','Fri','Sat'}
    if s.day_labels then dayNames=list(s.day_labels,'day_labels',7);assert(#dayNames==7,'day_labels requires seven names') end
    for i=1,7 do out.weekdays[i]={x=0,y=top+(i-1)*(size+gap)+(size-22)/2,text=tostring(dayNames[i])} end
    local lx=w-180;local ly=top+7*size+6*gap+10
    for i=1,5 do out.legend[i]={x=lx+40+(i-1)*17,y=ly+3,fill=color((i-1)/4),opacity=out.show_legend and 1 or 0} end
    out.less={x=lx,y=ly,opacity=out.show_legend and 1 or 0};out.more={x=lx+132,y=ly,opacity=out.show_legend and 1 or 0}
    local item=selected and data[selected];out.selection={y=h-24,text=selected and selected..' · '..(item and H.format(item.value,s.value_format or {decimals=0}) or 'No data') or ''};return out
  end)
  for date,p in pairs(parts.by_date) do bind(p,function(v) return v.days[date] end) end
  for i,p in ipairs(parts.months) do bind(p,function(v) local a=v.months[i];return {x=a.x,y=a.y,width=a.w,text=a.text,font_size=a.font,font_family=v.family,opacity=v.show_months and a.visible and 1 or 0} end) end
  for i,p in ipairs(parts.weekdays) do bind(p,function(v) local a=v.weekdays[i];return {x=a.x,y=a.y,text=a.text,font_family=v.family,opacity=v.show_weekdays and 1 or 0} end) end
  for i,p in ipairs(parts.legend) do bind(p,function(v) return v.legend[i] end) end
  bind(parts.less,function(v) return v.less end);bind(parts.more,function(v) return v.more end)
  bind(parts.selection,function(v) return {y=v.selection.y,text=v.selection.text,font_family=v.family} end);return c
end)

local function arc(cx,cy,r,a,b,move)
  local x,y=cx+r*math.cos(a),cy+r*math.sin(a);local out={}
  if move then out[1]=('M %g %g'):format(x,y) end
  local steps=math.max(1,math.ceil((b-a)/math.pi))
  for i=1,steps do x,y=cx+r*math.cos(a+(b-a)*i/steps),cy+r*math.sin(a+(b-a)*i/steps);out[#out+1]=('A %g %g 0 0 1 %g %g'):format(r,r,x,y) end
  return table.concat(out,' ')
end
local function ring(cx,cy,inner,outer,a,b)
  if b<=a then return '' end
  local out=arc(cx,cy,outer,a,b,true)..(' L %g %g'):format(cx+inner*math.cos(b),cy+inner*math.sin(b))
  local steps=math.max(1,math.ceil((b-a)/math.pi))
  for i=1,steps do local angle=b-(b-a)*i/steps;out=out..(' A %g %g 0 0 0 %g %g'):format(inner,inner,cx+inner*math.cos(angle),cy+inner*math.sin(angle)) end
  return out..' Z'
end
named('chord',function(parent,o,t)
  local w,h=positive(o.width,'width',460),positive(o.height,'height',460)
  local groups=records(R.resolve(o.items or {}),'chord groups',32);local ids=keys(groups)
  local links=records(R.resolve(o.links or {}),'chord links',128);local lids=keys(links)
  local n=root(parent,o,w,h);local parts={content=n:clip{width=w,height=h},items={},by_id={},links={},links_by_id={}}
  for i,a in ipairs(links) do local p=parts.content:path{stroke_width=0};parts.links[i]=p;parts.links_by_id[a.id]=p end
  for i,a in ipairs(groups) do local p={shape=parts.content:path{stroke_width=0},label=label(parts.content,'',0,0,1,24,t,12,t.foreground,{text_align='center'})};parts.items[i]=p;parts.by_id[a.id]=p end
  local fit=fitter(t)
  local c,bind=component(n,parts,o,function(s,ctx)
    local current=records(s.items or {},'chord groups',32);local by=index(current,ids,'chord groups');local connections=records(s.links or {},'chord links',128);index(connections,lids,'chord links')
    if s.selected_id~=nil then known(s.selected_id,ids,'chord selection') end
    local r=positive(s.radius,'chord radius',math.min(w,h)/2-48);local thickness=positive(s.ring_width,'ring_width',16);assert(thickness<r,'ring_width must be smaller than radius')
    local inner=r-thickness;local cx,cy=finite(s.center_x,'center_x',w/2),finite(s.center_y,'center_y',h/2)
    assert(cx-r>=0 and cy-r>=0 and cx+r<=w and cy+r<=h,'chord circle must fit its bounds')
    local gap=nonnegative(s.angle_gap,'angle_gap',3)*math.pi/180;assert(gap*#current<2*math.pi,'chord gaps leave no angular space')
    local weights,total={},0;for _,a in ipairs(current) do weights[a.id]=0 end
    for _,a in ipairs(connections) do known(a.from,ids,'chord from');known(a.to,ids,'chord to');a.value=nonnegative(a.value,'chord value',0)
      if by[a.from] and by[a.to] then weights[a.from]=weights[a.from]+a.value;weights[a.to]=weights[a.to]+a.value;total=total+2*a.value;finite(total,'chord total') end
    end
    local palette=H.palette(s,t);list(palette,'colors',32);assert(#palette>0,'colors cannot be empty')
    local unit=total>0 and (2*math.pi-gap*#current)/total or 0;local cursor=finite(s.start_angle,'start_angle',-90)*math.pi/180
    local starts,groupColors={},{};local out={items={},links={},family=s.font_family or t.font_family};local time=clock(s,ctx)
    for i,a in ipairs(current) do
      local span=weights[a.id]*unit;starts[a.id]=cursor;groupColors[a.id]=a.color or palette[(i-1)%#palette+1]
      local angle=cursor+span/2;local labelRadius=r+nonnegative(s.label_gap,'label_gap',17)
      local lw=positive(s.label_width,'label_width',76);local cosine=math.cos(angle);local anchor=cx+cosine*labelRadius;local align='center';local x=anchor-lw/2
      if cosine>.25 then align='left';x=anchor;lw=math.min(lw,w-anchor)
      elseif cosine<-.25 then align='right';lw=math.min(lw,anchor);x=anchor-lw
      else lw=math.min(lw,w);x=math.max(0,math.min(w-lw,x)) end
      local available=lw>=10;lw=math.max(1,lw);local f=fit(a.label,lw,24,integer(s.font_size,'font_size',12,256),s)
      out.items[a.id]={data=ring(cx,cy,inner,r,cursor,cursor+span),fill=groupColors[a.id],stroke=s.selected_id==a.id and t.warning or groupColors[a.id],sw=s.selected_id==a.id and 2 or 0,
        text=f.text,font=f.font_size,x=x,y=cy+math.sin(angle)*labelRadius-12,w=lw,align=align,
        label_opacity=s.show_labels~=false and available and span>=nonnegative(s.min_label_angle,'min_label_angle',8)*math.pi/180 and 1 or 0}
      cursor=cursor+span+gap
    end
    local opacity=finite(s.ribbon_opacity,'ribbon_opacity',.55);assert(opacity>=0 and opacity<=1,'ribbon_opacity must be 0 to 1')
    for _,a in ipairs(connections) do if starts[a.from] and starts[a.to] then
      local fa=starts[a.from];local fb=fa+a.value*unit;starts[a.from]=fb;local ta=starts[a.to];local tb=ta+a.value*unit;starts[a.to]=tb
      local data=''
      if a.value>0 and unit>0 then data=arc(cx,cy,inner,fa,fb,true)..(' Q %g %g %g %g '):format(cx,cy,cx+inner*math.cos(ta),cy+inner*math.sin(ta))..
        arc(cx,cy,inner,ta,tb,false)..(' Q %g %g %g %g Z'):format(cx,cy,cx+inner*math.cos(fa),cy+inner*math.sin(fa)) end
      local selected=s.selected_id==nil or s.selected_id==a.from or s.selected_id==a.to
      out.links[a.id]={data=data,fill=a.color or groupColors[a.from],opacity=opacity*(selected and 1 or .2)*progress(time,a.at,nonnegative(a.duration,'chord duration',.4),s.animate)}
    end end;return out
  end)
  for _,id in ipairs(ids) do local p=parts.by_id[id]
    bind(p.shape,function(v) local a=v.items[id];return {data=a and a.data or '',fill=a and a.fill or t.accent,stroke=a and a.stroke or t.border,stroke_width=a and a.sw or 0} end)
    bind(p.label,function(v) local a=v.items[id];return {x=a and a.x or 0,y=a and a.y or 0,width=a and a.w or 1,text=a and a.text or '',font_size=a and a.font or 12,font_family=v.family,text_align=a and a.align or 'center',opacity=a and a.label_opacity or 0} end)
  end
  for _,id in ipairs(lids) do bind(parts.links_by_id[id],function(v) local a=v.links[id];return {data=a and a.data or '',fill=a and a.fill or t.accent,opacity=a and a.opacity or 0} end) end;return c
end)

local pitchNames={'C','C♯','D','D♯','E','F','F♯','G','G♯','A','A♯','B'}
local function pitchName(p) return pitchNames[p%12+1]..tostring(p//12-1) end
local function blackPitch(p) local c=p%12;return c==1 or c==3 or c==6 or c==8 or c==10 end


local function formulaShape(terms)
  local ids,count={},0
  local function desc(a) if type(a)=='string' or type(a)=='number' then return {text=a} end;assert(type(a)=='table','invalid formula term');return a end
  local function sequence(a) if type(a)~='table' or a.type or a.text~=nil or a.value~=nil or a.id then return {a} end;return a end
  local build
  build=function(a)
    a=desc(a);count=count+1;assert(count<=256,'formula supports at most 256 terms');local kind=a.type or 'text'
    assert(kind=='text' or kind=='group' or kind=='fraction' or kind=='script' or kind=='root','invalid formula kind')
    local out={kind=kind,id=a.id,children={}}
    if a.id then assert((type(a.id)=='string' or type(a.id)=='number') and not ids[a.id],'formula IDs must be unique');ids[a.id]=kind end
    local function child(b) out.children[#out.children+1]=build(b) end
    if kind=='group' then
      if a.left then child{ text=a.left } end
      for _,b in ipairs(list(a.terms or {},'formula terms',256)) do child(b) end
      if a.right then child{ text=a.right } end
    elseif kind=='fraction' then child{type='group',terms=sequence(a.numerator or '')};child{type='group',terms=sequence(a.denominator or '')}
    elseif kind=='script' then child(a.base or '');if a.sup~=nil then child{type='group',terms=sequence(a.sup)} end;if a.sub~=nil then child{type='group',terms=sequence(a.sub)} end;out.sup=a.sup~=nil;out.sub=a.sub~=nil
    elseif kind=='root' then child{type='group',terms=sequence(a.value or '')}
    else local value=a.text;if value==nil then value=a.value end;assert(value==nil or type(value)=='string' or type(value)=='number','formula text must be scalar') end
    return out
  end
  return build{type='group',terms=terms},ids,count
end
local function sameShape(a,b)
  assert(a.kind==b.kind and a.id==b.id and a.sup==b.sup and a.sub==b.sub and #a.children==#b.children,'formula topology and IDs are fixed')
  for i,v in ipairs(a.children) do sameShape(v,b.children[i]) end
end
named('math_derivation',function(parent,o,t)
  local w,h=positive(o.width,'width',640),positive(o.height,'height',360)
  local initial=R.resolve(o);local steps=records(initial.steps or {},'derivation steps',16);local ids=keys(steps)
  local shapes,termIds,modes,total={}, {}, {}, 0
  for _,a in ipairs(steps) do
    modes[a.id]=a.latex~=nil
    if modes[a.id] then
      assert(a.terms==nil,'choose latex or terms for a derivation step')
      local g=H.latexGeometry(a.latex,integer(initial.font_size,'font_size',28,256),a.display)
      termIds[a.id]={};for id in pairs(g.by_id) do termIds[a.id][id]='latex';total=total+1 end
    else local shape,terms,count=formulaShape(a.terms or {});shapes[a.id]=shape;termIds[a.id]=terms;total=total+count end
  end
  assert(total<=512,'derivation supports at most 512 formula nodes')
  local pad=nonnegative(initial.padding,'padding',16);local row=positive(initial.row_height,'row_height',math.min(76,(h-2*pad)/math.max(1,#ids)))
  local numberW=initial.show_numbers==false and 0 or positive(initial.number_width,'number_width',32)
  local noteW=nonnegative(initial.note_width,'note_width',w*.3);local fw=w-2*pad-numberW-noteW-12;assert(fw>=40 and h>2*pad,'derivation bounds too small')
  local n=root(parent,o,w,h);local parts={content=n:clip{width=w,height=h},steps={},by_id={}}
  local fit=fitter(t)
  local c,bind,sample=component(n,parts,o,function(s,ctx)
    for _,k in ipairs{'padding','row_height','number_width','note_width','show_numbers','font_size'} do assert(s[k]==initial[k],'derivation '..k..' is fixed') end
    local current=records(s.steps or {},'derivation steps',16);index(current,ids,'derivation steps')
    if s.active_id~=nil then known(s.active_id,ids,'active derivation step') end
    local scroll=nonnegative(s.scroll_offset,'scroll_offset',0);local time=clock(s,ctx);local out={steps={},family=s.font_family or t.font_family,color=s.color or t.foreground,cancel_color=s.cancellation_color or t.error}
    for i,a in ipairs(current) do
      assert((a.latex~=nil)==modes[a.id],'derivation formula input mode is fixed')
      if modes[a.id] then
        assert(a.terms==nil,'choose latex or terms for a derivation step')
        local g=H.latexGeometry(a.latex,integer(s.font_size,'font_size',28,256),a.display)
        for id in pairs(g.by_id) do assert(termIds[a.id][id],'LaTeX term IDs must be declared in the initial expression') end
      else local shape=formulaShape(a.terms or {});sameShape(shapes[a.id],shape) end
      local function validateMarks(value,name)
        if type(value)=='string' or type(value)=='number' then value={value} end
        assert(type(value)=='table',name..' must be term IDs')
        for k,v in pairs(value) do local id=type(v)=='boolean' and k or v;assert(termIds[a.id][id],'unknown derivation term ID') end
      end
      local highlightStyle=H.mergeFormulaHighlightStyle(s.highlight_style,a.highlight_style)
      assert(s.highlight_color==nil and a.highlight_color==nil,
        'set highlight_style.background_color for a derivation')
      local highlights=H.formulaHighlights(a.highlight,highlightStyle,termIds[a.id],t.warning)
      if modes[a.id] then
        local g=H.latexGeometry(a.latex,initial.font_size or 28,a.display)
        local textcolors={};for id,v in pairs(highlights) do if v.text_color_specified and g.by_id[id] then textcolors[id]=v.text_color end end
        if next(textcolors) then H.latexGeometry(a.latex,initial.font_size or 28,a.display,textcolors) end
      end
      validateMarks(a.cancel or {},'cancel')
      assert(type(a.substitutions or {})=='table','substitutions must be a table')
      for id,value in pairs(a.substitutions or {}) do assert(termIds[a.id][id]=='text' and (type(value)=='string' or type(value)=='number'),'substitutions require text term IDs and scalar values') end
      local p=progress(time,a.at,nonnegative(a.duration,'step duration',.3),s.animate)
      local f=fit(a.note or '',math.max(1,noteW-8),row-8,integer(s.note_font_size,'note_font_size',14,256),s,3)
      out.steps[a.id]={x=pad,y=pad+(i-1)*row-scroll,w=w-2*pad,h=row,opacity=p,active=s.active_id==a.id,number=numberW==0 and '' or tostring(i),
        nw=numberW,note=f.text,note_font=f.font_size,note_x=numberW+fw+12,note_w=noteW,formula_x=numberW,formula_w=fw,
        terms=a.terms or {},latex=a.latex,display=a.display,substitutions=a.substitutions or {},highlight=a.highlight or {},highlight_style=highlightStyle,
        cancel=a.cancel or {},cancel_progress=progress(time,a.cancel_at,nonnegative(a.cancel_duration,'cancel_duration',.2),s.animate)}
    end;return out
  end)
  for i,a in ipairs(steps) do local id=a.id;local p={root=parts.content:group{}}
    p.background=rect(p.root,0,0,1,1,t.surface_alt,6,{opacity=0});p.number=label(p.root,'',0,0,1,1,t,12,t.muted,{text_align='center'});p.note=label(p.root,'',0,0,1,1,t,14,t.muted)
    local function source(field,fallback) return M.state.derived(function(ctx) local b=sample(ctx).steps[id];if b and b[field]~=nil then return b[field] end;return fallback end) end
    local function setting(field) return M.state.derived(function(ctx) return sample(ctx)[field] end) end
    local formula={x=numberW,width=fw,height=row,font_size=initial.font_size or 28,font_family=setting('family'),color=setting('color'),fit=true,
      substitutions=source('substitutions',{}),highlight=source('highlight',{}),highlight_style=source('highlight_style',{}),
      cancel=source('cancel',{}),cancel_progress=source('cancel_progress',1),cancellation_color=setting('cancel_color')}
    if modes[id] then formula.latex=source('latex',a.latex);formula.display=source('display',true) else formula.terms=source('terms',a.terms or {}) end
    p.formula=H.builders.formula_block(p.root,formula,t)
    parts.steps[i]=p;parts.by_id[id]=p
    bind(p.root,function(v) local b=v.steps[id];return {x=b and b.x or 0,y=b and b.y or 0,width=b and b.w or 1,height=b and b.h or 1,opacity=b and b.opacity or 0} end)
    bind(p.background,function(v) local b=v.steps[id];return {width=b and b.w or 1,height=b and b.h or 1,opacity=b and b.active and .45 or 0} end)
    bind(p.number,function(v) local b=v.steps[id];return {width=b and b.nw or 1,height=b and b.h or 1,text=b and b.number or '',font_family=v.family} end)
    bind(p.note,function(v) local b=v.steps[id];return {x=b and b.note_x or 0,y=4,width=b and math.max(1,b.note_w) or 1,height=b and b.h-8 or 1,text=b and b.note or '',font_size=b and b.note_font or 14,font_family=v.family} end)
  end;return c
end)
end
