
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local function colors(s,t)
 return{ink=U.color(s.color,t.foreground),muted=U.color(s.muted_color,t.muted),accent=U.color(s.accent,t.accent),
  surface=U.color(s.surface_color,t.surface),alt=U.color(s.secondary_color,t.surface_alt),border=U.color(s.border_color,t.border)}
end
local function text(s,t,value,x,y,w,h,scale,color,weight,exact,lines)
 return U.text(value,x,y,w,h,t,{font_size=math.max(8,math.floor((s.font_size or 16)*(scale or 1))),font_family=s.font_family or t.font_family,
  font_weight=weight or 500,color=color,lines=lines or 1,truncate=not exact})
end
local function count(v,k,d)return U.integer(v,k,d or 0,0,1000000000000)end
local function number(v)return M.text.format_number(v,{decimals=0,grouping=true})end
local function progress(s)return U.number(s.progress,'progress',1,0,1)end
local function initials(name,s)
 if s.initials~=nil then return U.string(s.initials,'initials')end
 local out={};for word in name:gmatch('%S+')do out[#out+1]=word:sub(1,(utf8.offset(word,2)or #word+1)-1);if #out==2 then break end end
 return #out>0 and table.concat(out)or '?'
end
local function callback(v)assert(v==nil or type(v)=='function','avatar must be a callback')end
local function money(s)
 local decimals=U.integer(s.decimals,'decimals',2,0,2);local amount=U.number(s.amount,'amount',25,0,1000000000)
 assert(tonumber(('%.'..decimals..'f'):format(amount))==amount,'amount has more precision than decimals')
 local currency=U.string(s.currency,'currency','USD');assert(currency:find('%S'),'currency must be nonempty')
 return currency..' '..M.text.format_number(amount,{decimals=decimals,grouping=true})
end
local function panel(n,w,h,t)
 return H.rect(n,1,1,w-2,h-2,t.surface,18,{stroke=t.border,stroke_width=1})
end
local function icon(n,kind,x,y,size,color)
 local paths={subscriber='M 12 2 L 15 8 L 22 9 L 17 14 L 18 21 L 12 18 L 6 21 L 7 14 L 2 9 L 9 8 Z',
  donation='M 5 2 L 19 2 L 19 22 L 16 20 L 12 22 L 8 20 L 5 22 Z M 8 7 L 16 7 M 8 11 L 16 11 M 8 15 L 13 15',
  raid='M 3 5 L 10 12 L 3 19 M 11 5 L 18 12 L 11 19 M 17 5 L 24 12 L 17 19',
  pin='M 9 2 L 19 2 L 17 9 L 21 13 L 13 15 L 8 21 L 7 20 L 11 14 L 5 10 L 9 8 Z'}
 local group=n:group{x=x,y=y,scale=size/24,width=24,height=24}
 return group:path{data=paths[kind],fill=kind=='subscriber'and color or '#00000000',stroke=color,stroke_width=1.6,stroke_join='round',stroke_cap='round'}
end
local function avatar(parent,x,y,d,fn,t)
 local background
 local slot=U.slot(parent,x,y,d,d,function(content,w,h)
  local mask=content:mask{width=w,height=h,shape='Ellipse'}
  background=H.rect(mask,0,0,w,h,t.surface_alt)
  if fn then fn(mask:group{width=w,height=h},w,h)end
 end)
 slot.background=background;return slot
end
local function alert(kind)
 H.named(kind..'_alert',function(parent,o,t)
  return U.build(parent,o,t,600,250,300,180,function(s,ctx,w,h)
   local p=colors(s,t);local a=progress(s);callback(s.avatar)
   local v={palette=p,body={opacity=a,y=8*(1-a)},celebration=math.sin(math.pi*a)*.65,arrival=a}
   if kind=='donation'then
    v.donor=text(s,t,'FROM '..U.string(s.donor,'donor','Alex Morgan'),24,h*.09,w-82,h*.13,.8,p.muted,600)
    v.amount=text(s,t,money(s),24,h*.25,w-48,h*.27,2,p.accent,750,true)
    v.message=text(s,t,U.string(s.message,'message','Thank you for supporting the studio.'),24,h*.61,w-48,h*.26,.95,p.ink,500,false,2)
   else
    local who=U.string(kind=='subscriber'and s.supporter or s.creator,kind=='subscriber'and 'supporter'or 'creator',kind=='subscriber'and 'Alex Morgan'or '@studiofriend')
    local d=math.min(h*.48,w*.18);local x=d+44;local tw=w-x-24
    v.initials=text(s,t,initials(who,s),24,h*.25,d,d,1.6,p.accent,700);v.initials.opacity=s.avatar and 0 or 1
    v.eyebrow=text(s,t,kind=='subscriber'and 'WELCOME TO THE STUDIO'or 'INCOMING RAID',x,h*.13,tw,h*.11,.65,p.muted,650)
    v.identity=text(s,t,who,x,h*.29,tw,h*.21,1.6,p.ink,750)
    if kind=='subscriber'then
     local months=count(s.months,'months',1);local tier=U.string(s.tier,'tier','Studio member')
     v.membership=text(s,t,tier,x,h*.53,tw*.60,h*.15,.9,p.accent,650)
     v.months=text(s,t,number(months)..(months==1 and ' month'or ' months'),x+tw*.63,h*.53,tw*.37,h*.15,.9,p.accent,650,true)
     v.note=text(s,t,U.string(s.message,'message','Thank you for being part of it.'),x,h*.75,tw,h*.13,.72,p.muted)
    else
     v.viewers=text(s,t,number(count(s.viewers,'viewers',24))..' viewers arriving',x,h*.53,tw,h*.15,1,p.accent,700,true)
     v.note=text(s,t,U.string(s.message,'message','Make yourselves at home.'),x,h*.75,tw-46,h*.13,.72,p.muted)
    end
   end
   return v
  end,function(n,w,h,initial)
   local p={background=panel(n,w,h,t),body=n:group{width=w,height=h}}
   if kind=='donation'then
    p.icon=icon(p.body,'donation',w-52,h*.08,26,t.accent)
    for _,key in ipairs{'donor','amount','message'}do p[key]=U.label(p.body,t)end
    p.rule=H.line(p.body,24,h*.56,w-24,h*.56,t.border,1)
   else
    local d=math.min(h*.48,w*.18);local cx=24+d/2;local cy=h*.25+d/2
    p.celebration=p.body:group{width=w,height=h};p.rays={}
    for i=0,7 do local angle=i*math.pi/4;p.rays[i+1]=H.line(p.celebration,cx+math.cos(angle)*(d*.58),cy+math.sin(angle)*(d*.58),cx+math.cos(angle)*(d*.70),cy+math.sin(angle)*(d*.70),t.accent,2)end
    p.avatar=avatar(p.body,24,h*.25,d,initial.avatar,t)
    p.initials=U.label(p.body,t)
    p.badge_background=p.body:ellipse{x=24+d*.69,y=h*.25+d*.68,width=d*.35,height=d*.35,fill=t.surface,stroke=t.accent,stroke_width=1}
    p.badge=icon(p.body,kind,24+d*.735,h*.25+d*.725,d*.26,t.accent)
    for _,key in ipairs{'eyebrow','identity','note',kind=='subscriber'and 'membership'or 'viewers'}do p[key]=U.label(p.body,t)end
    if kind=='subscriber'then p.months=U.label(p.body,t)end
    if kind=='raid'then p.arrivals=p.body:group{x=w-60,y=h*.75,width=36,height=30};p.arrival_icon=icon(p.arrivals,'raid',0,0,28,t.accent)end
   end
   return p
  end,function(p,bind,w)
   bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end)
   bind(p.body,function(v)return v.body end)
   for _,key in ipairs(kind=='donation'and {'donor','amount','message'}or {'initials','eyebrow','identity','note',kind=='subscriber'and 'membership'or 'viewers'})do bind(p[key],function(v)return v[key]end)end
   if p.months then bind(p.months,function(v)return v.months end)end
   bind(p.badge or p.icon,function(v)return{stroke=v.palette.accent,fill=kind=='subscriber'and v.palette.accent or '#00000000'}end)
   if p.badge_background then bind(p.badge_background,function(v)return{fill=v.palette.surface,stroke=v.palette.accent}end)end
   if p.celebration then bind(p.celebration,function(v)return{opacity=v.celebration}end)
    for _,ray in ipairs(p.rays)do bind(ray,function(v)return{stroke=v.palette.accent}end)end
   end
   if p.avatar then bind(p.avatar.background,function(v)return{fill=v.palette.alt}end)end
   if p.rule then bind(p.rule,function(v)return{stroke=v.palette.border}end)end
   if p.arrival_icon then bind(p.arrival_icon,function(v)return{stroke=v.palette.accent}end)end
   if p.arrivals then bind(p.arrivals,function(v)return{opacity=v.arrival,x=w-60-8*(1-v.arrival)}end)end
  end,{'avatar'})
 end)
end
alert('subscriber');alert('donation');alert('raid')

local function milestones(s,initial,target)
 local a=U.records(s.milestones,'milestones',{},0,6);local b=U.records(initial.milestones,'milestones',{},0,6);U.same_records(a,b,'milestones')
 local previous=-1
 for _,m in ipairs(a)do local value=count(m.value,'milestone value');assert(value>previous and value<=target,'milestone values must increase and not exceed target');previous=value;U.string(m.label,'milestone label',m.id)end
 return a
end
H.named('stream_goal',function(parent,o,t)
 return U.build(parent,o,t,600,260,300,180,function(s,ctx,w,h,initial)
  local p=colors(s,t);local current=count(s.current,'current');local target=U.integer(s.target,'target',100,1,1000000000000);local a=progress(s)
  local v={palette=p,milestones={},width=(w-48)*U.clamp(current/target)*a}
  v.label=text(s,t,U.string(s.label,'label','Community studio fund'),24,h*.08,w-48,h*.16,1.15,p.ink,700)
  v.readout=text(s,t,number(current)..' / '..number(target),24,h*.29,w-48,h*.20,1.65,p.accent,750,true)
  v.status=text(s,t,current>=target and U.string(s.complete_label,'complete_label','Goal complete')or U.string(s.unit,'unit','supporters'),24,h*.52,w-48,h*.12,.75,p.muted,600)
  local list=milestones(s,initial,target);local cells=math.max(1,#list);local cell=(w-48)/cells
  for i,m in ipairs(list)do local ratio=m.value/target;local markerX=24+(w-48)*ratio;local center=24+(i-.5)*cell
   local color=current>=m.value and p.accent or p.border;local opacity=U.clamp(a*cells-i+1)
   v.milestones[m.id]={x=markerX-4,color=color,opacity=opacity,
    leader={data=U.path{{markerX,h*.72+15},{center,h*.82}},stroke=color,opacity=opacity},
    label=text(s,t,U.string(m.label,'milestone label',m.id),24+(i-1)*cell+4,h*.84,cell-8,h*.11,.62,p.muted,500)}
   v.milestones[m.id].label.text_align='center'
  end
  return v
 end,function(n,w,h,initial)
  local p={background=panel(n,w,h,t),milestones={}}
  p.label=U.label(n,t);p.readout=U.label(n,t);p.status=U.label(n,t)
  p.track=H.rect(n,24,h*.72,w-48,10,t.surface_alt,5);p.fill=H.rect(n,24,h*.72,0,10,t.accent,5)
  for _,m in ipairs(U.records(initial.milestones,'milestones',{},0,6))do
   local root=n:group{width=8,height=20,y=h*.72-5}
   p.milestones[m.id]={root=root,marker=H.rect(root,2,0,4,20,t.border,2),leader=n:path{fill='#00000000',stroke=t.border,stroke_width=1},label=U.label(n,t)}
  end
  return p
 end,function(p,bind)
  bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end)
  bind(p.track,function(v)return{fill=v.palette.alt}end);bind(p.fill,function(v)return{width=v.width,fill=v.palette.accent}end)
  for _,key in ipairs{'label','readout','status'}do bind(p[key],function(v)return v[key]end)end
  for id,m in pairs(p.milestones)do bind(m.root,function(v)return{x=v.milestones[id].x,opacity=v.milestones[id].opacity}end)
   bind(m.marker,function(v)return{fill=v.milestones[id].color}end);bind(m.leader,function(v)return v.milestones[id].leader end)
   bind(m.label,function(v)return v.milestones[id].label end)
  end
 end)
end)

local labelInk,labelInkCount={},0
local function centerLabelInk(label)
 local key=label.font_family..'\0'..label.font_size..'\0'..label.font_weight..'\0'..label.text
 if not labelInk[key]then
  if labelInkCount>=256 then labelInk={};labelInkCount=0 end
  local shape=M.text.shapes(label.text,{font_size=label.font_size,font_family=label.font_family,font_weight=label.font_weight})
  -- Match the editable text baseline when font fallback changes the shaped ascent.
  labelInk[key]={center=shape.ink_bounds.y+shape.ascent-shape.line_ascent+shape.ink_bounds.height/2,
   height=shape.height}
  labelInkCount=labelInkCount+1
 end
 local ink=labelInk[key]
 label.y=label.y+label.height/2-ink.center
 label.height=ink.height;label.line_height=ink.height;label.vertical_align='top'
end

local reactionPath='M 8 14 C -6 5 2 -2 8 4 C 14 -2 22 5 8 14 Z'
H.named('pinned_comment',function(parent,o,t)
 local reactionBounds=M._path_from_svg(reactionPath):bounds()
 return U.build(parent,o,t,600,260,300,180,function(s,ctx,w,h)
  local p=colors(s,t);local a=progress(s);callback(s.avatar)
  local pin=U.string(s.pin_id,'pin_id','highlight');assert(pin:find('%S'),'pin_id must be nonempty')
  local author=U.string(s.author,'author','Alex Morgan');local d=math.min(38,h*.18)
  local v={palette=p,body={opacity=a,y=6*(1-a)}}
  v.pin_label=text(s,t,'PINNED · '..pin,50,h*.06,w-74,h*.12,.65,p.accent,700)
  v.initials=text(s,t,initials(author,s),24,h*.25,d,d,.9,p.accent,700);v.initials.opacity=s.avatar and 0 or 1
  v.author=text(s,t,author,36+d,h*.25,w-60-d,d,1,p.ink,700)
  v.message=text(s,t,U.string(s.message,'message','A thoughtful message worth keeping in view.'),24,h*.47,w-48,h*.28,1.05,p.ink,500,false,3)
  v.reactions=text(s,t,number(count(s.reactions,'reactions'))..' reactions',48,h*.83,w-72,h*.11,.7,p.muted,600,true)
  centerLabelInk(v.pin_label)
  centerLabelInk(v.reactions)
  v.reaction_color=U.boolean(s.liked,'liked',false)and p.accent or p.muted
  return v
 end,function(n,w,h,initial)
  local p={background=panel(n,w,h,t),body=n:group{width=w,height=h}}
  local pinSize,pinInkCenter=19,11.5
  p.pin_icon=icon(p.body,'pin',24,h*.12-pinInkCenter*pinSize/24,pinSize,t.accent)
  p.pin_label=U.label(p.body,t)
  p.divider=H.line(p.body,24,h*.21,w-24,h*.21,t.border,1)
  local d=math.min(38,h*.18);p.avatar=avatar(p.body,24,h*.25,d,initial.avatar,t)
  for _,key in ipairs{'initials','author','message','reactions'}do p[key]=U.label(p.body,t)end
  p.reaction=p.body:path{x=24,y=h*(.83+.11/2)-reactionBounds.y-reactionBounds.height/2,
   width=16,height=16,data=reactionPath,fill='#00000000',stroke=t.muted,stroke_width=1.4}
  return p
 end,function(p,bind)
  bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end);bind(p.body,function(v)return v.body end)
  for _,key in ipairs{'initials','pin_label','author','message','reactions'}do bind(p[key],function(v)return v[key]end)end
  bind(p.pin_icon,function(v)return{stroke=v.palette.accent}end)
  bind(p.divider,function(v)return{stroke=v.palette.border}end)
  bind(p.avatar.background,function(v)return{fill=v.palette.alt}end)
  bind(p.reaction,function(v)return{stroke=v.reaction_color}end)
 end,{'avatar','pin_id'})
end)
end
