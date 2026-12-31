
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
local function records(s,initial,key,defaults,maximum)
 local a=U.records(s[key],key,defaults,0,maximum);local b=U.records(initial[key],key,defaults,0,maximum)
 U.same_records(a,b,key);return a,b
end
local function selected(s,a)
 local id=U.string(s.selected,'selected','');local found=id==''
 for _,v in ipairs(a)do if v.id==id then found=true end end
 assert(found,'selected must reference an existing ID');return id
end
local function count(v,key)return U.integer(v,key,0,0,1000000000000)end
local function fmt(v)return M.text.format_number(v,{decimals=0,grouping=true})end
local function initials(value,override)
 if override~=nil then return U.string(override,'initials')end
 local out={};for word in value:gmatch('%S+')do out[#out+1]=word:sub(1,(utf8.offset(word,2)or #word+1)-1);if #out==2 then break end end
 return #out>0 and string.upper(table.concat(out)) or '?'
end
local function card(n,w,h,t)return H.rect(n,1,1,w-2,h-2,t.surface,16,{stroke=t.border,stroke_width=1})end
local function fields(p,names,n,t)for _,k in ipairs(names)do p[k]=U.label(n,t)end end
local function bind_fields(p,bind,names,select)
 for _,k in ipairs(names)do bind(p[k],function(v)return (select and select(v)or v)[k]end)end
end
local function face(n,x,y,d,fn,t)
 local p={root=n:mask{x=x,y=y,width=d,height=d,shape='Ellipse'}}
 p.background=H.rect(p.root,0,0,d,d,t.surface_alt)
 p.slot=U.slot(p.root,0,0,d,d,fn);return p
end
local highlightDefaults={{id='work',label='Work',initials='W'},{id='studio',label='Studio',initials='S'},
 {id='notes',label='Notes',initials='N'},{id='travel',label='Travel',initials='T'}}
H.named('story_highlights',function(parent,o,t)
 return U.build(parent,o,t,640,230,280,150,function(s,ctx,w,h,initial)
  local p=palette(s,t);local a,b=records(s,initial,'items',highlightDefaults,8);local active=selected(s,a)
  local reveal=U.number(s.reveal,'reveal',1,0,1);local progress=U.number(s.progress,'progress',1,0,1)
  local cell=(w-24)/math.max(1,#a);local d=math.min(cell-20,h-84,112)
  assert(#a==0 or d>=28,'highlight covers need at least 28 pixels each')
  local v={palette=p,items={}}
  v.empty=text(s,t,U.string(s.empty_text,'empty_text','No highlights yet'),12,0,w-24,h,1,p.muted,500,'center');v.empty.opacity=#a==0 and 1 or 0
  for i,item in ipairs(a)do
   callback(item.cover,'highlight cover');assert(item.cover==b[i].cover,'highlight cover callbacks are fixed')
   local label=U.string(item.label,'highlight label',item.id);local seen=U.boolean(item.seen,'highlight seen',false)
   local chosen=item.id==active;local q={opacity=U.clamp(reveal*#a-i+1)}
   q.ring={stroke=chosen and p.ink or seen and p.border or p.accent,stroke_width=chosen and 3 or 2,trim_end=chosen and progress or 1}
   q.halo={fill=chosen and p.alt or '#00000000'}
   q.initials=text(s,t,initials(label,item.initials),0,0,d,d,1.8,p.accent,700,'center');q.initials.opacity=item.cover and 0 or 1
   q.label=text(s,t,label,0,d+17,cell-8,h-d-37,.95,chosen and p.ink or p.muted,chosen and 700 or 500,'center',2)
   v.items[item.id]=q
  end
  return v
 end,function(n,w,h,initial)
  local p={items={},empty=U.label(n,t)};local a=U.records(initial.items,'items',highlightDefaults,0,8)
  local cell=(w-24)/math.max(1,#a);local d=math.min(cell-20,h-84,112)
  for i,item in ipairs(a)do
   local x=12+(i-1)*cell;local q={root=n:group{x=x,y=18,width=cell-8,height=h-24}}
   local cx=(cell-8-d)/2
   q.halo=q.root:ellipse{x=cx-7,y=-7,width=d+14,height=d+14,fill='#00000000'}
   q.cover=U.slot(q.root,cx,0,d,d,nil);q.cover.mask=q.cover.content:mask{width=d,height=d,shape='Ellipse'}
   q.cover.background=H.rect(q.cover.mask,0,0,d,d,t.surface_alt);local content=q.cover.mask:group{width=d,height=d}
   if item.cover then item.cover(content,d,d)end;q.cover.content=content
   q.initials_group=q.root:group{x=cx,width=d,height=d}
   q.initials=U.label(q.initials_group,t)
   q.ring=q.root:path{x=cx-4,y=-4,data=('M %.9g 0 A %.9g %.9g 0 1 1 %.9g %.9g A %.9g %.9g 0 1 1 %.9g 0'):format((d+8)/2,(d+8)/2,(d+8)/2,(d+8)/2,d+8,(d+8)/2,(d+8)/2,(d+8)/2),fill='#00000000',stroke=t.accent,stroke_width=2,stroke_cap='round'}
   q.label=U.label(q.root,t);p.items[item.id]=q
  end
  return p
 end,function(p,bind)
  bind(p.empty,function(v)return v.empty end)
  for id,q in pairs(p.items)do
   bind(q.root,function(v)return{opacity=v.items[id].opacity}end)
   bind(q.cover.background,function(v)return{fill=v.palette.alt}end)
   bind_fields(q,bind,{'ring','halo','initials','label'},function(v)return v.items[id]end)
  end
 end)
end)

H.named('mention_chip',function(parent,o,t)
 local badgeSize,badgeInset,badgeGap=32,12,6
 return U.build(parent,o,t,420,100,180,64,function(s,ctx,w,h,initial)
  local p=palette(s,t);callback(s.avatar,'avatar');local handle=U.string(s.handle,'handle','@alexmorgan')
  local verified=U.boolean(s.verified,'verified',false);local chosen=U.boolean(s.selected,'selected',false)
  local d=math.min(h-24,72);local x=d+28;local reserve=verified and (badgeSize+badgeInset+badgeGap) or 16;local v={palette=p}
  v.background={fill=chosen and p.alt or p.surface,stroke=chosen and p.accent or p.border}
  v.initials=text(s,t,initials(U.string(s.name,'name','Alex Morgan'),s.initials),12,(h-d)/2,d,d,1.25,p.accent,700,'center');v.initials.opacity=s.avatar and 0 or 1
  v.handle=text(s,t,handle,x,8,w-x-reserve,h-16,1.35,p.ink,700)
  v.verification={opacity=verified and 1 or 0};v.badge={fill=p.accent}
  return v
 end,function(n,w,h,initial)
  local d=math.min(h-24,72);local p={background=H.rect(n,1,1,w-2,h-2,t.surface,(h-2)/2,{stroke=t.border,stroke_width=1.5})}
  p.avatar=face(n,12,(h-d)/2,d,initial.avatar,t);fields(p,{'initials','handle'},n,t)
  p.verification=n:group{x=w-badgeSize-badgeInset,y=(h-badgeSize)/2,width=badgeSize,height=badgeSize}
  p.badge=p.verification:ellipse{width=badgeSize,height=badgeSize,fill=t.accent}
  p.check=p.verification:path{data='M 8 16 L 14.4 22.4 L 24 9.6',fill='#00000000',stroke=t.background,stroke_width=3.2,stroke_cap='round',stroke_join='round'}
  return p
 end,function(p,bind)
  bind_fields(p,bind,{'background','initials','handle','verification','badge'})
  bind(p.avatar.background,function(v)return{fill=v.palette.alt}end)
 end,{'avatar'})
end)

local trendDefaults={{id='motion',tag='#MotionDesign',category='Design',posts=18240,growth=24.8},
 {id='learn',tag='#LearnInPublic',category='Learning',posts=7630,growth=12.4},{id='create',tag='#CreateEveryDay',category='Creative',posts=4380,growth=-3.2}}
H.named('hashtag_board',function(parent,o,t)
 return U.build(parent,o,t,640,380,360,220,function(s,ctx,w,h,initial)
  local p=palette(s,t);local a=records(s,initial,'items',trendDefaults,6);local active=selected(s,a);local reveal=U.number(s.reveal,'reveal',1,0,1)
  local rh=(h-76)/math.max(1,#a);assert(#a==0 or rh>=44,'hashtag rows need at least 44 pixels each')
  local v={palette=p,items={}}
  v.title=text(s,t,U.string(s.title,'title','Trending topics'),20,12,w-40,38,1.25,p.ink,700)
  v.empty=text(s,t,'No trends yet',20,76,w-40,h-96,1,p.muted,500,'center');v.empty.opacity=#a==0 and 1 or 0
  for i,item in ipairs(a)do
   local growth=U.number(item.growth,'growth',0,-1000,1000);local sign=growth<0 and '−' or growth>0 and '+' or ''
   local value=M.text.format_number(math.abs(growth),{decimals=2,trim_trailing_zeros=true})
   -- Number formatting is normalized here so percentages never show spurious zeros.
   value=value:gsub('(%..-)0+$','%1'):gsub('%.$','')
   local q={root={opacity=U.clamp(reveal*#a-i+1)},background={fill=item.id==active and p.alt or p.surface}}
   q.rank=text(s,t,('%02d'):format(i),8,0,30,rh,.75,p.muted,700,'center')
   q.tag=text(s,t,U.string(item.tag,'tag','#'..item.id),48,1,w*.46-52,rh*.55,1.05,p.ink,700)
   q.category=text(s,t,U.string(item.category,'category','Trending'),48,rh*.52,w*.46-52,rh*.32,.72,p.muted)
   q.count=text(s,t,fmt(count(item.posts,'posts')),w*.49,1,w*.27-8,rh*.55,.92,p.ink,700,'right',1,true)
   q.caption=text(s,t,'posts',w*.49,rh*.52,w*.27-8,rh*.32,.66,p.muted,500,'right')
   q.growth=text(s,t,sign..value..'%',w*.79,0,w*.21-36,rh,.83,growth<0 and p.error or p.success,700,'right',1,true)
   v.items[item.id]=q
  end
  return v
 end,function(n,w,h,initial)
  local p={background=card(n,w,h,t),items={}};fields(p,{'title','empty'},n,t)
  H.line(n,20,62,w-20,62,t.border,1);local a=U.records(initial.items,'items',trendDefaults,0,6);local rh=(h-76)/math.max(1,#a)
  for i,item in ipairs(a)do local q={root=n:group{x=12,y=70+(i-1)*rh,width=w-24,height=rh}}
   q.background=H.rect(q.root,0,0,w-24,rh-4,t.surface,9)
   fields(q,{'rank','tag','category','count','caption','growth'},q.root,t);p.items[item.id]=q
  end;return p
 end,function(p,bind)
  bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end);bind_fields(p,bind,{'title','empty'})
  for id,q in pairs(p.items)do bind_fields(q,bind,{'root','background','rank','tag','category','count','caption','growth'},function(v)return v.items[id]end)end
 end)
end)

local creatorDefaults={{id='alex',name='Alex Morgan',handle='@alexmakes',bio='Design, motion, and small useful things.',followers=12400},
 {id='sam',name='Sam Rivera',handle='@samdraws',bio='Sketching ideas into stories.',followers=8200},
 {id='ana',name='Ana Petrović',handle='@anacreates',bio='Learning something new every week.',followers=5600}}
H.named('creator_list',function(parent,o,t)
 return U.build(parent,o,t,640,400,420,180,function(s,ctx,w,h,initial)
  local p=palette(s,t);local a,b=records(s,initial,'items',creatorDefaults,5);local active=selected(s,a);local reveal=U.number(s.reveal,'reveal',1,0,1)
  local rh=(h-76)/math.max(1,#a);assert(#a==0 or rh>=72,'creator rows need at least 72 pixels each')
  local v={palette=p,items={}};v.title=text(s,t,U.string(s.title,'title','Creators to follow'),20,12,w-40,38,1.25,p.ink,700)
  v.empty=text(s,t,'No creator suggestions',20,70,w-40,h-90,1,p.muted,500,'center');v.empty.opacity=#a==0 and 1 or 0
  for i,item in ipairs(a)do
   callback(item.avatar,'creator avatar');assert(item.avatar==b[i].avatar,'creator avatar callbacks are fixed')
   local name=U.string(item.name,'creator name',item.id);local follow=U.string(item.follow_state,'follow_state','not_following')
   local labels={not_following='Follow',following='Following',requested='Requested'};assert(labels[follow],'invalid creator follow_state')
   local q={root={opacity=U.clamp(reveal*#a-i+1)},background={fill=item.id==active and p.alt or p.surface}}
   q.initials=text(s,t,initials(name,item.initials),6,(rh-44)/2,44,44,1,p.accent,700,'center');q.initials.opacity=item.avatar and 0 or 1
   local tw=w-242
   q.name=text(s,t,name,64,4,tw,rh*.29,1.05,p.ink,700)
   q.handle=text(s,t,U.string(item.handle,'creator handle','@'..item.id),64,rh*.31,tw,rh*.22,.72,p.muted)
   q.bio=text(s,t,U.string(item.bio,'creator bio',''),64,rh*.56,tw,rh*.31,.76,p.muted)
   q.followers=text(s,t,fmt(count(item.followers,'followers'))..' followers',w-170,4,130,rh*.28,.72,p.muted,500,'right',1,true)
   q.follow_label=text(s,t,labels[follow],w-152,rh*.43,112,30,.8,follow=='not_following' and t.background or p.accent,700,'center',1,true)
   q.button={fill=follow=='not_following' and p.accent or p.alt};v.items[item.id]=q
  end;return v
 end,function(n,w,h,initial)
  local p={background=card(n,w,h,t),items={}};fields(p,{'title','empty'},n,t);H.line(n,20,62,w-20,62,t.border,1)
  local a=U.records(initial.items,'items',creatorDefaults,0,5);local rh=(h-76)/math.max(1,#a)
  for i,item in ipairs(a)do
   local q={root=n:group{x=12,y=70+(i-1)*rh,width=w-24,height=rh}}
   q.background=H.rect(q.root,0,0,w-24,rh-4,t.surface,10);q.avatar=face(q.root,6,(rh-44)/2,44,item.avatar,t)
   fields(q,{'initials','name','handle','bio','followers'},q.root,t)
   q.button=H.rect(q.root,w-152,rh*.43,112,30,t.accent,15);q.follow_label=U.label(q.root,t);p.items[item.id]=q
  end;return p
 end,function(p,bind)
  bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end);bind_fields(p,bind,{'title','empty'})
  for id,q in pairs(p.items)do
   bind_fields(q,bind,{'root','background','initials','name','handle','bio','followers','button','follow_label'},function(v)return v.items[id]end)
   bind(q.avatar.background,function(v)return{fill=v.palette.alt}end)
  end
 end)
end)

local linkDefaults={{id='work',label='Selected work',url='example.com/work'},
 {id='learn',label='Tutorials and resources',url='example.com/learn'},{id='newsletter',label='Weekly creative notes',url='example.com/notes'}}
H.named('social_link_hub',function(parent,o,t)
 return U.build(parent,o,t,520,480,320,250,function(s,ctx,w,h,initial)
  local p=palette(s,t);callback(s.avatar,'avatar');local links=records(s,initial,'links',linkDefaults,6);local active=selected(s,links)
  local reveal=U.number(s.reveal,'reveal',1,0,1);local rh=(h-138)/math.max(1,#links)
  assert(#links==0 or rh>=38,'social links need at least 38 pixels per row')
  local name=U.string(s.name,'name','Alex Morgan');local v={palette=p,links={}}
  v.initials=text(s,t,initials(name,s.initials),20,20,56,56,1.2,p.accent,700,'center');v.initials.opacity=s.avatar and 0 or 1
  v.name=text(s,t,name,92,17,w-112,34,1.3,p.ink,700)
  v.handle=text(s,t,U.string(s.handle,'handle','@alexmakes'),92,53,w-112,24,.82,p.muted)
  v.bio=text(s,t,U.string(s.bio,'bio','A few useful places to find me.'),20,88,w-40,28,.85,p.muted)
  v.empty=text(s,t,'No links yet',20,130,w-40,h-150,1,p.muted,500,'center');v.empty.opacity=#links==0 and 1 or 0
  for i,item in ipairs(links)do
   local enabled=U.boolean(item.enabled,'link enabled',true);local chosen=item.id==active
   local q={root={opacity=U.clamp(reveal*#links-i+1)*(enabled and 1 or .4)},background={fill=chosen and p.alt or p.surface,stroke=chosen and p.accent or p.border}}
   q.label=text(s,t,U.string(item.label,'link label',item.id),16,3,w-112,(rh-8)*.55,.98,p.ink,700)
   q.url=text(s,t,U.string(item.url,'link url',''),16,(rh-8)*.54,w-112,(rh-8)*.38,.7,p.muted)
   q.arrow={stroke=chosen and p.accent or p.muted};v.links[item.id]=q
  end;return v
 end,function(n,w,h,initial)
  local p={background=card(n,w,h,t),links={}};p.avatar=face(n,20,20,56,initial.avatar,t)
  fields(p,{'initials','name','handle','bio','empty'},n,t)
  local a=U.records(initial.links,'links',linkDefaults,0,6);local rh=(h-138)/math.max(1,#a)
  for i,item in ipairs(a)do
   local q={root=n:group{x=20,y=126+(i-1)*rh,width=w-40,height=rh-8}}
   q.background=H.rect(q.root,0,0,w-40,rh-8,t.surface,9,{stroke=t.border,stroke_width=1});fields(q,{'label','url'},q.root,t)
   q.arrow=q.root:path{x=w-76,y=(rh-8)/2-8,data='M 0 16 L 16 0 M 2 0 L 16 0 L 16 14',fill='#00000000',stroke=t.muted,stroke_width=1.5,stroke_join='round'}
   p.links[item.id]=q
  end;return p
 end,function(p,bind)
  bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end);bind_fields(p,bind,{'initials','name','handle','bio','empty'})
  bind(p.avatar.background,function(v)return{fill=v.palette.alt}end)
  for id,q in pairs(p.links)do bind_fields(q,bind,{'root','background','label','url','arrow'},function(v)return v.links[id]end)end
 end,{'avatar'})
end)
end
