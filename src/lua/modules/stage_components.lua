
return function(M,H)
local R=H.R
local named,finite,size,rect,label,line,root,component=H.named,H.finite,H.size,H.rect,H.label,H.line,H.root,H.component
local function clamp(x)return math.max(0,math.min(1,x))end
local function str(v,k,d)if v==nil then return d or '' end;assert(type(v)=='string',k..' must be a string');return v end
local function range(v,k,lo,hi,d)v=finite(v,k,d);assert(v>=lo and v<=hi,k..' is out of range');return v end
local function unit(v,k,d)return range(v,k,0,1,d or 0)end
local function integer(v,k,d,lo,hi)v=range(v,k,lo,hi,d);assert(v%1==0,k..' must be an integer');return v end
local function color(v,d)return M.text._math_color(str(v,'color',d))end
local function bounds(o,dw,dh)local w,h=size(o,'width',dw),size(o,'height',dh);assert(w>=100 and h>=100 and w<=8192 and h<=8192,'stage dimensions must be 100 to 8192');return w,h end
local function polygon(points)local out={};for i,p in ipairs(points)do out[i]=(i==1 and 'M %g %g' or 'L %g %g'):format(p[1],p[2])end;return table.concat(out,' ')..' Z'end
local function sector(cx,cy,r,p)
 local points={{cx,cy}};local steps=math.max(1,math.ceil(96*p))
 for i=0,steps do local a=-math.pi/2+math.pi*2*p*i/steps;points[#points+1]={cx+math.cos(a)*r,cy+math.sin(a)*r}end
 return polygon(points)
end
local function make(parent,o,w,h,view,keys)
 view(R.resolve(o),{time=0}) -- Validate before attaching any native node.
 local n=root(parent,o,w,h);local parts={}
 local c,bind=component(n,parts,o,function(s,ctx)
  assert((s.width==nil or s.width==w) and (s.height==nil or s.height==h),'layout dimensions are fixed')
  for _,k in ipairs(keys or {})do assert(s[k]==o[k],k..' is fixed at construction')end
  return view(s,ctx)
 end)
 return n,parts,c,bind
end
local function centered(n,value,x,y,w,h,t,px,c)return label(n,value,x,y,w,h,t,px,c,{text_align='center'})end


named('film_countdown',function(parent,o,t)
 local w,h=bounds(o,300,300);local cx,cy,r=w/2,h/2,math.min(w,h)*.43
 local function view(s,ctx)
  local from=integer(s.from,'from',5,0,99);local duration=finite(s.duration,'duration',1);assert(duration>0,'duration must be positive');local start=finite(s.start,'start',0)
  local elapsed=math.max(0,(ctx.time or 0)-start)/duration;local value=s.value~=nil and integer(s.value,'value',5,0,99) or math.max(0,from-math.floor(elapsed))
  local progress=s.progress~=nil and unit(s.progress,'progress') or (value>0 and elapsed%1 or 0)
  return{value=tostring(value),wipe=progress==0 and '' or sector(cx,cy,r,progress),color=color(s.color,t.accent),label=str(s.label,'label','PICTURE START')}
 end
 local n,p,c,bind=make(parent,o,w,h,view);p.face=n:ellipse{x=cx-r,y=cy-r,width=r*2,height=r*2,fill=o.face_color or t.surface}
 p.wipe=n:path{fill=t.accent,opacity=.30};p.rings={}
 for i,rr in ipairs{r*.74,r*.88}do p.rings[i]=n:ellipse{x=cx-rr,y=cy-rr,width=rr*2,height=rr*2,fill='#00000000',stroke=t.muted,stroke_width=1.5}end
 p.horizontal=line(n,cx-r,cy,cx+r,cy,t.border,1);p.vertical=line(n,cx,cy-r,cx,cy+r,t.border,1)
 p.number=centered(n,'',cx-r*.6,cy-r*.57,r*1.2,r*1.06,t,math.floor(r*.88),t.foreground)
 p.label=centered(n,'',cx-r,cy+r*.48,r*2,r*.16,t,math.max(8,math.floor(r*.09)),t.muted)
 bind(p.wipe,function(v)return{data=v.wipe,fill=v.color}end);bind(p.number,function(v)return{text=v.value}end);bind(p.label,function(v)return{text=v.label}end);return c
end)



named('award_rosette',function(parent,o,t)
 local w,h=bounds(o,300,330);local pleats=integer(o.pleats,'pleats',20,8,48);local cx,cy,r=w/2,h*.37,math.min(w*.34,h*.29)
 local function view(s)return{p=unit(s.progress,'progress',1),label=str(s.label,'label','1ST'),subtitle=str(s.subtitle,'subtitle','OUTSTANDING'),color=color(s.color,t.accent)}end
 local n,p,c,bind=make(parent,o,w,h,view,{'pleats'});p.medal=n:group{width=w,height=h,anchor_x=cx,anchor_y=cy};p.ribbons={}
 p.ribbons[1]=p.medal:path{data=polygon{{cx-r*.75,cy+r*.35},{cx-r*.04,cy+r*.35},{cx-r*.05,h*.92},{cx-r*.45,h*.80},{cx-r*.85,h*.88}},fill=t.accent}
 p.ribbons[2]=p.medal:path{data=polygon{{cx+r*.04,cy+r*.35},{cx+r*.75,cy+r*.35},{cx+r*.85,h*.88},{cx+r*.45,h*.80},{cx+r*.05,h*.92}},fill=t.accent}
 p.pleats={};for i=1,pleats*2 do local a=(i-1)*math.pi/pleats;local b=i*math.pi/pleats;local rr=i%2==0 and r*.87 or r
  p.pleats[i]=p.medal:path{data=polygon{{cx,cy},{cx+math.cos(a)*rr,cy+math.sin(a)*rr},{cx+math.cos(b)*(i%2==0 and r or r*.87),cy+math.sin(b)*(i%2==0 and r or r*.87)}},fill=t.accent}
  if i%2==0 then p.medal:path{data=polygon{{cx,cy},{cx+math.cos(a)*rr,cy+math.sin(a)*rr},{cx+math.cos(b)*r,cy+math.sin(b)*r}},fill='#000000',opacity=.14}end
 end
 p.ring=p.medal:ellipse{x=cx-r*.70,y=cy-r*.70,width=r*1.4,height=r*1.4,fill=t.surface,stroke=t.foreground,stroke_width=1.3}
 p.label=centered(p.medal,'',cx-r*.60,cy-r*.39,r*1.2,r*.57,t,math.floor(r*.42),t.foreground)
 p.subtitle=centered(p.medal,'',cx-r*.63,cy+r*.14,r*1.26,r*.24,t,math.max(8,math.floor(r*.10)),t.muted)
 bind(p.medal,function(v)return{opacity=v.p,scale=.65+.35*v.p}end);bind(p.label,function(v)return{text=v.label}end);bind(p.subtitle,function(v)return{text=v.subtitle}end)
 for _,node in ipairs(p.ribbons)do bind(node,function(v)return{fill=v.color}end)end;for _,node in ipairs(p.pleats)do bind(node,function(v)return{fill=v.color}end)end;return c
end)

named('flip_calendar',function(parent,o,t)
 local w,h=bounds(o,280,300);local x,y,cw,ch=w*.12,h*.30,w*.76,h*.59;local perspective=math.max(1024,ch*6)
 local plate=M.geometry.polyline({x,y,x+cw,y,x+cw,y+ch,x,y+ch},true)
 local fontSize=math.floor(ch*.62)
 local cache={}
 local function shaped(day)
  if cache[day]then return cache[day]end
  local shape=M.text.shapes(tostring(day),{font_family=t.font_family,font_size=fontSize,font_weight=700})
  local b=shape.ink_bounds
  local out={path=shape.path,x=x+(cw-b.width)/2-b.x,y=y+(ch-b.height)/2-b.y}
  cache[day]=out;return out
 end
 local function view(s)
  local a=integer(s.from_day,'from_day',21,1,31);local b=integer(s.to_day,'to_day',22,1,31);local progress=unit(s.progress,'progress',0)
  local old,new=shaped(a),shaped(b);local angle=progress*160
  local departure=clamp((progress-.55)/.45);departure=departure*departure*(3-2*departure)
  return{day=new.path,dx=new.x,dy=new.y,month=str(s.month,'month','OCTOBER'),year=str(s.year,'year','2026'),
   opacity=1-clamp((progress-.75)/.25),departure=-h*.55*departure,shade=progress>0 and progress<1 and math.sin(math.pi*progress)*.25 or 0,
   face=plate:rotate_x(angle,w/2,y,perspective),glyph=old.path:rotate_x(angle,w/2-old.x,y-old.y,perspective),gx=old.x,gy=old.y,back=angle>90 and 1 or 0}
 end
 local n,p,c,bind=make(parent,o,w,h,view);p.clip=n:clip{width=w,height=h};p.body=rect(p.clip,x,y,cw,ch,'#fff2dd',5)
 -- Both dates use the same shaped paths, weight, size, and actual-ink centering.
 p.day=p.clip:path{fill=t.background}
 p.header=rect(p.clip,x,h*.10,cw,h*.20,t.accent,5);p.month=centered(p.clip,'',x,h*.105,cw,h*.10,t,math.floor(h*.065),t.background);p.year=centered(p.clip,'',x,h*.205,cw,h*.06,t,math.floor(h*.038),t.background)
 p.rings={};for _,xx in ipairs{x+cw*.22,x+cw*.78}do p.rings[#p.rings+1]=rect(p.clip,xx,h*.07,7,h*.09,t.muted,3)end
 p.perforations={};for i=0,15 do p.perforations[i+1]=line(p.clip,x+cw*i/16,y+3,x+cw*(i+.55)/16,y+3,t.border,1)end
 -- The turning leaf is above the header hardware in native draw order.
 p.page=p.clip:group{width=w,height=h};p.face=p.page:path{fill='#fff2dd'};p.old_day=p.page:path{fill=t.background};p.shade=p.page:path{fill='#000000'}
 bind(p.day,function(v)return{data=v.day,x=v.dx,y=v.dy}end);bind(p.month,function(v)return{text=v.month}end);bind(p.year,function(v)return{text=v.year}end)
 bind(p.page,function(v)return{opacity=v.opacity,y=v.departure}end);bind(p.face,function(v)return{data=v.face}end)
 bind(p.old_day,function(v)return{data=v.glyph,x=v.gx,y=v.gy,opacity=1-v.back}end);bind(p.shade,function(v)return{data=v.face,opacity=v.shade}end);return c
end)


end
