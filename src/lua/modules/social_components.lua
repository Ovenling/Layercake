
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local function palette(s,t)
 return{ink=U.color(s.color,t.foreground),muted=U.color(s.muted_color,t.muted),accent=U.color(s.accent,t.accent),
  surface=U.color(s.surface_color,t.surface),alt=U.color(s.secondary_color,t.surface_alt),border=U.color(s.border_color,t.border)}
end
local function text(s,t,value,x,y,w,h,scale,color,weight,align,lines,truncate)
 return U.text(value,x,y,w,h,t,{font_size=math.max(1,math.floor((s.font_size or 16)*(scale or 1))),
  font_family=s.font_family or t.font_family,font_weight=weight or s.font_weight or 500,color=color,
  align=align,lines=lines,truncate=truncate})
end
local function callback(v,key)assert(v==nil or type(v)=='function',key..' must be a callback')end
local function enum(v,key,default,allowed)v=U.string(v,key,default);assert(allowed[v],key..' is invalid');return v end
local function reveal(v)return U.number(v,'reveal',1,0,1)end
local function count(v,key,default)return U.integer(v,key,default or 0,0,1000000000000)end
local function number_label(v)return M.text.format_number(v,{decimals=0,grouping=true})end
local function time_tolerance(a,b,span)
 -- Four machine-epsilon units cover authored decimal sums and loop remainders.
 -- The duration cap keeps even timestamps near 1e9 from consuming short intervals.
 return math.min(4*2.220446049250313e-16*math.max(1,math.abs(a),math.abs(b)),span*.001)
end
local function reached(time,boundary,tolerance)
 return time>=boundary or boundary-time<=tolerance
end
local function initials(value,override)
 if override~=nil then return U.string(override,'initials')end
 local out={};for word in value:gmatch('%S+')do out[#out+1]=word:sub(1,(utf8.offset(word,2)or #word+1)-1);if #out==2 then break end end
 return #out>0 and string.upper(table.concat(out)) or '?'
end
local function ellipse(n,x,y,w,h,fill)return n:ellipse{x=x,y=y,width=w,height=h,fill=fill}end
local function card(n,w,h,t)return H.rect(n,1,1,w-2,h-2,t.surface,16,{stroke=t.border,stroke_width=1})end
local function same(v,initial,key,defaults,lo,hi)
 local records=U.records(v,key,defaults,lo,hi);U.same_records(records,U.records(initial,key,defaults,lo,hi),key);return records
end

local profileStats={{id='followers',label='Followers',value=1200},{id='following',label='Following',value=86},{id='posts',label='Posts',value=42}}
H.named('social_profile',function(parent,o,t)
 return U.build(parent,o,t,560,420,280,280,function(s,ctx,w,h,initial)
  local p=palette(s,t);local v={palette=p,stats={}}
  callback(s.cover,'cover');callback(s.avatar,'avatar')
  local name=U.string(s.name,'name','Alex Morgan');local state=enum(s.follow_state,'follow_state','not_following',{not_following=true,following=true,requested=true})
  local d=math.min(h*.21,w*.18);v.initials=text(s,t,initials(name,s.initials),24,h*.21,d,d,1.6,p.accent,700,'center')
  v.initials.opacity=s.avatar and 0 or 1
  v.name=text(s,t,name,24,h*.45,w-48,h*.08,1.3,p.ink,700)
  v.handle=text(s,t,U.string(s.handle,'handle','@alexmorgan'),24,h*.54,w-48,h*.055,.82,p.muted)
  v.bio=text(s,t,U.string(s.bio,'bio','Making useful things, one thoughtful detail at a time.'),24,h*.62,w-48,h*.13,.88,p.ink,500,'left',3)
  local labels={not_following='Follow',following='Following',requested='Requested'}
  v.follow_label=text(s,t,labels[state],w*.65,h*.335,w*.35-24,h*.085,.8,state=='not_following' and t.background or p.accent,700,'center',1,false)
  v.follow_fill=state=='not_following' and p.accent or p.alt
  local stats=same(s.stats,initial.stats,'stats',profileStats,0,4);local sw=(w-48)/math.max(1,#stats);local shown=reveal(s.reveal)
  for i,a in ipairs(stats)do
   v.stats[a.id]={value=text(s,t,number_label(count(a.value,'stat value')),0,0,sw-8,h*.075,1.12,p.ink,700,'center',1,false),
    label=text(s,t,U.string(a.label,'stat label',a.id),0,h*.08,sw-8,h*.05,.66,p.muted,500,'center'),opacity=U.clamp(shown*#stats-i+1)}
  end
  return v
 end,function(n,w,h,initial)
  local p={background=card(n,w,h,t),stats={}}
  p.cover_mask=n:mask{x=1,y=1,width=w-2,height=h-2,shape='Rectangle',radius=16}
  p.cover_content=U.slot(p.cover_mask,1,1,w-4,h*.30,initial.cover)
  if not initial.cover then
   p.cover_background=H.rect(p.cover_content.content,0,0,w,h*.30,t.surface_alt)
   p.cover_accent=ellipse(p.cover_content.content,w*.45,-h*.16,w*.60,w*.60,t.accent)
   ellipse(p.cover_content.content,w*.70,-h*.26,w*.70,w*.70,t.surface)
  end
  local d=math.min(h*.21,w*.18);p.avatar_background=ellipse(n,21,h*.21-3,d+6,d+6,t.surface)
  p.avatar_fill=ellipse(n,24,h*.21,d,d,t.surface_alt);p.avatar_content=U.slot(n,26,h*.21+2,d-4,d-4,initial.avatar)
  p.initials=U.label(n,t)
  for _,key in ipairs{'name','handle','bio'}do p[key]=U.label(n,t)end
  p.follow_button=H.rect(n,w*.65,h*.335,w*.35-24,h*.085,t.accent,8)
  -- The label is above the filled native button in painter order.
  p.follow_label=U.label(n,t)
  H.line(n,24,h*.79,w-24,h*.79,t.border,1)
  local stats=U.records(initial.stats,'stats',profileStats,0,4);local sw=(w-48)/math.max(1,#stats)
  for i,a in ipairs(stats)do local q={root=n:group{x=24+(i-1)*sw,y=h*.825,width=sw-8,height=h*.13}}
   q.value=U.label(q.root,t);q.label=U.label(q.root,t);p.stats[a.id]=q
  end
  return p
 end,function(p,bind)
  bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end)
  bind(p.avatar_fill,function(v)return{fill=v.palette.alt}end)
  bind(p.avatar_background,function(v)return{fill=v.palette.surface}end)
  if p.cover_background then bind(p.cover_background,function(v)return{fill=v.palette.alt}end);bind(p.cover_accent,function(v)return{fill=v.palette.accent}end)end
  for _,key in ipairs{'name','handle','bio','initials','follow_label'}do bind(p[key],function(v)return v[key]end)end
  bind(p.follow_button,function(v)return{fill=v.follow_fill}end)
  for id,q in pairs(p.stats)do bind(q.root,function(v)return{opacity=v.stats[id].opacity}end)
   bind(q.value,function(v)return v.stats[id].value end);bind(q.label,function(v)return v.stats[id].label end)
  end
 end,{'cover','avatar'})
end)

local storyDefaults={{id='make',duration=2,caption='Make something useful.',color='#416e7c'},
 {id='share',duration=2,caption='Share what you learn.',color='#705378'},{id='repeat',duration=3,caption='Keep the good ideas moving.',color='#7b7150'}}
local function story_records(s,initial)
 local a=same(s.stories,initial.stories,'stories',storyDefaults,1,8)
 local b=U.records(initial.stories,'stories',storyDefaults,1,8)
 for i,v in ipairs(a)do callback(v.content,'story content');assert(v.content==b[i].content,'story content callbacks are fixed')end
 return a
end
H.named('story_sequence',function(parent,o,t)
 return U.build(parent,o,t,420,560,240,240,function(s,ctx,w,h,initial)
  local p=palette(s,t);local v={palette=p,stories={},segments={}}
  local stories=story_records(s,initial);local total,shortest=0,math.huge;local durations={}
  for i,a in ipairs(stories)do durations[i]=U.number(a.duration,'story duration',2,.001,86400);total=total+durations[i];shortest=math.min(shortest,durations[i])end
  local time=math.max(0,U.number(s.time,'time',ctx.time or 0,-1000000000,1000000000));local looping=U.boolean(s.loop,'loop',false)
  local tolerance=time_tolerance(time,total,shortest)
  if looping then
   time=time%total;if time<=tolerance or total-time<=tolerance then time=0 end
  elseif reached(time,total,tolerance)then time=total end
  local selected=#stories;local start=0
  for i,duration in ipairs(durations)do if not reached(time,start+duration,tolerance)then selected=i;break end;start=start+duration end
  local past=0;local segmentW=(w-32-6*(#stories-1))/#stories
  for i,a in ipairs(stories)do
   v.stories[a.id]={opacity=i==selected and 1 or 0,color=U.color(a.color,p.alt),number=U.text(('%02d'):format(i),w*.1,h*.34,w*.8,h*.25,t,
    {font_size=math.min(128,math.floor(math.min(w,h)*.18)),font_family=s.font_family or t.font_family,font_weight=700,color=p.ink,align='center'})}
   local value=reached(time,past+durations[i],tolerance)and 1 or time<=past+tolerance and 0 or U.clamp((time-past)/durations[i])
   v.segments[a.id]=segmentW*value;past=past+durations[i]
   -- Validate every caption, including stories that are not currently visible.
   local caption=text(s,t,U.string(a.caption,'story caption',''),20,h*.75,w-40,h*.19,1.25,p.ink,700,'left',3)
   if i==selected then v.caption=caption end
  end
  local author=U.string(s.author,'author','Alex Morgan')
  v.author=text(s,t,author,54,h*.10,w-74,h*.08,.88,p.ink,700)
  v.handle=text(s,t,U.string(s.handle,'handle','@alexmorgan'),54,h*.18,w-74,h*.055,.68,p.muted)
  v.initials=text(s,t,initials(author,s.initials),18,h*.11,27,27,.85,p.accent,700,'center')
  return v
 end,function(n,w,h,initial)
  local p={stories={},segments={}};local stories=U.records(initial.stories,'stories',storyDefaults,1,8)
  for i,a in ipairs(stories)do
   local q=U.slot(n,0,0,w,h,a.content)
   if not a.content then
    q.background=H.rect(q.content,0,0,w,h,t.surface_alt)
    local d=math.min(w,h)*.60;ellipse(q.content,w*(.12+.12*(i%3)),h*.27,d,d,t.accent)
    q.band=q.content:path{data=U.path({{0,h*.7},{w,h*.42},{w,h},{0,h}},true),fill='#66304052'}
    q.number=U.label(q.content,t)
   end
   p.stories[a.id]=q
  end
  H.rect(n,0,0,w,h*.27,'#aa101827');H.rect(n,0,h*.72,w,h*.28,'#cc101827')
  local sw=(w-32-6*(#stories-1))/#stories
  for i,a in ipairs(stories)do local x=16+(i-1)*(sw+6)
   p.segments[a.id]={track=H.rect(n,x,16,sw,3,'#667e8b9c',1.5),fill=H.rect(n,x,16,0,3,t.foreground,1.5)}
  end
  ellipse(n,18,h*.11,27,27,t.surface_alt)
  p.author=U.label(n,t);p.handle=U.label(n,t);p.initials=U.label(n,t);p.caption=U.label(n,t)
  return p
 end,function(p,bind)
  for _,key in ipairs{'author','handle','initials','caption'}do bind(p[key],function(v)return v[key]end)end
  for id,q in pairs(p.stories)do bind(q.root,function(v)return{opacity=v.stories[id].opacity}end)
   if q.background then bind(q.background,function(v)return{fill=v.stories[id].color}end);bind(q.number,function(v)return v.stories[id].number end)end
  end
  for id,q in pairs(p.segments)do bind(q.fill,function(v)return{width=v.segments[id],fill=v.palette.ink}end)end
 end)
end)

local commentDefaults={{id='alex',author='Alex Morgan',text='A useful idea, clearly shared.',reactions=12},
 {id='sam',parent='alex',author='Sam Rivera',text='The small details make the difference.',reactions=4},
 {id='ana',author='Ana Petrović',text='Looking forward to the next chapter.',reactions=7}}
local function comment_records(s,initial)
 local records=same(s.comments,initial.comments,'comments',commentDefaults,0,8)
 local originals=U.records(initial.comments,'comments',commentDefaults,0,8);local byID,children={},{}
 for i,a in ipairs(records)do
  local parent=U.string(a.parent,'comment parent','');assert(parent==U.string(originals[i].parent,'comment parent',''),'comment parents are fixed')
  callback(a.avatar,'comment avatar');assert(a.avatar==originals[i].avatar,'comment avatar callbacks are fixed')
  byID[a.id]={record=a,parent=parent};children[a.id]={}
 end
 local roots={}
 for _,a in ipairs(records)do local p=byID[a.id].parent
  assert(p=='' or byID[p],'comment parent must reference an existing ID')
  local list=p=='' and roots or children[p];list[#list+1]=a.id
 end
 local depths,visiting={},{}
 local function depth(id)
  if depths[id]~=nil then return depths[id]end
  assert(not visiting[id],'comment parents must be acyclic');visiting[id]=true
  local parent=byID[id].parent;local value=parent=='' and 0 or depth(parent)+1
  assert(value<=3,'comment depth must not exceed three replies');visiting[id]=nil;depths[id]=value;return value
 end
 for _,a in ipairs(records)do depth(a.id)end
 local ordered={};local function visit(id)ordered[#ordered+1]=id;for _,child in ipairs(children[id])do visit(child)end end
 for _,id in ipairs(roots)do visit(id)end
 return records,byID,ordered,depths
end
-- Comments use measured content height instead of stretching every record into
-- one fraction of the canvas. Typography stays at the authored size; long prose
-- truncates to two lines, and insufficient canvases reject before allocation.
local function comment_type(s,t,value,x,y,w,h,px,color,weight,lines,exact)
 local family=s.font_family or t.font_family
 local fit=M.text.fit_text(value,{width=w,height=h,font_family=family,font_weight=weight,
  min_font_size=px,max_font_size=px,wrap=lines>1 and 'word' or 'none',max_lines=lines})
 assert(not exact or fit.text==value,'comment readout cannot fit at the authored font size')
 local a=U.text(fit.text,x,y,w,h,t,{font_size=px,font_family=family,font_weight=weight,color=color,lines=lines,truncate=false})
 a.vertical_align='top';return a
end
local function comment_metrics(s,t)
 local base=s.font_size or 16;local family=s.font_family or t.font_family
 local function style(scale,weight)
  local px=math.max(8,math.floor(base*scale));local height=M.text.measure_text('Ag',{width=100000,font_family=family,font_size=px,font_weight=weight,wrap='none'}).height
  return px,math.ceil(height)
 end
 local ap,ah=style(.9,700);local bp,bh=style(.85,500);local fp,fh=style(.7,600)
 return{author_px=ap,author_h=ah,body_px=bp,line_h=bh,footer_px=fp,footer_h=math.max(14,fh),avatar=math.max(26,math.min(36,base*1.6)),indent=32}
end
local function comment_view(s,t,w,h,initial)
 local p=palette(s,t);local records,byID,ordered,depths=comment_records(s,initial);local v={palette=p,comments={}}
 local m=comment_metrics(s,t);local selected=U.string(s.selected,'selected','');assert(selected=='' or byID[selected],'selected must reference a comment ID')
 local shown=reveal(s.reveal);local cursor=64
 v.title=text(s,t,U.string(s.title,'title','Conversation'),16,12,w*.68,30,1.1,p.ink,700)
 v.count=text(s,t,('%d comments'):format(#records),w*.70,12,w*.3-16,30,.7,p.muted,500,'right',1,false)
 v.empty=text(s,t,'No comments yet',16,h*.4,w-32,h*.2,.9,p.muted,500,'center');v.empty.opacity=#records==0 and 1 or 0
 for rank,id in ipairs(ordered)do
  local a=byID[id].record;local cw=w-32-depths[id]*m.indent;local tx=m.avatar+10;local contentW=cw-tx-8
  assert(contentW>=math.max(96,m.body_px*8),'comment width is too small for its reply depth and authored font size')
  local author=U.string(a.author,'comment author',id);local body=U.string(a.text,'comment text','')
  local liked=U.boolean(a.liked,'comment liked',false);local reactions=count(a.reactions,'comment reactions')
  local q={opacity=U.clamp(shown*#ordered-rank+1),fill=id==selected and p.alt or p.surface,
   stroke=id==selected and p.accent or '#00000000',heart_color=liked and p.accent or p.muted}
  q.author=comment_type(s,t,author,tx,4,contentW,m.author_h,m.author_px,p.ink,700,1)
  q.initials=text(s,t,initials(author,a.initials),0,4,m.avatar,m.avatar,.68,p.accent,700,'center');q.initials.opacity=a.avatar and 0 or 1
  local bodyY=4+m.author_h+4
  local fit=comment_type(s,t,body,tx,bodyY,contentW,2*m.line_h,m.body_px,p.ink,500,2)
  local measured=M.text.measure_text(fit.text,{width=contentW,font_family=s.font_family or t.font_family,font_size=m.body_px,font_weight=500,wrap='word'})
  fit.height=math.max(m.line_h,math.ceil(measured.height));q.text=fit
  local footerY=bodyY+fit.height+6;local countX=tx+20
  q.reactions=comment_type(s,t,number_label(reactions),countX,footerY,contentW-20,m.footer_h,m.footer_px,q.heart_color,600,1,true)
  q.heart={x=tx,y=footerY+(m.footer_h-14)/2,width=14,height=14,fill=q.heart_color}
  local rowH=math.max(4+m.avatar+6,footerY+m.footer_h+6)
  q.root={x=16+depths[id]*m.indent,y=cursor,width=cw,height=rowH}
  q.background={x=-6,y=0,width=cw+6,height=rowH,fill=q.fill,stroke=q.stroke,stroke_width=1}
  q.avatar_background={x=0,y=4,width=m.avatar,height=m.avatar,fill=id==selected and p.surface or p.alt,stroke=p.border,stroke_width=.75}
  v.comments[id]=q;cursor=cursor+rowH+10
 end
 assert(#ordered==0 or cursor-10<=h-12,'comment height is too small for readable identity, body and reaction footers')
 for _,id in ipairs(ordered)do
  local q=v.comments[id];local parent=byID[id].parent
  if parent~='' then
   local a=v.comments[parent];local x=a.root.x+m.avatar/2-q.root.x
   local start=a.root.y+4+m.avatar-q.root.y;local finish=4+m.avatar/2
   q.guide={data=U.path({{x,start},{x,finish},{-3,finish}}),stroke=p.border}
  end
 end
 return v
end
H.named('comment_thread',function(parent,o,t)
 return U.build(parent,o,t,560,440,300,240,function(s,ctx,w,h,initial)return comment_view(s,t,w,h,initial)end,function(n,w,h,initial)
  local p={background=card(n,w,h,t),title=U.label(n,t),count=U.label(n,t),empty=U.label(n,t),comments={}}
  H.line(n,16,52,w-16,52,t.border,1)
  local records,byID,ordered,depths=comment_records(initial,initial);local m=comment_metrics(initial,t)
  for _,id in ipairs(ordered)do
   local a=byID[id].record;local q={root=n:group{}}
   if depths[id]>0 then q.guide=q.root:path{data='M 0 0 L 0 1',stroke=t.border,stroke_width=1.5,fill='#00000000',stroke_join='round'}end
   q.background=H.rect(q.root,0,0,1,1,t.surface,7)
   q.avatar_background=ellipse(q.root,0,4,m.avatar,m.avatar,t.surface_alt);q.avatar_content=U.slot(q.root,1,5,m.avatar-2,m.avatar-2,a.avatar)
   for _,key in ipairs{'initials','author','text','reactions'}do q[key]=U.label(q.root,t)end
   q.heart=q.root:path{data='M 7 13 C -2 7 0 0 4 1 C 6 1 7 3 7 3 C 7 3 8 1 10 1 C 15 0 16 7 7 13 Z',width=14,height=14,fill=t.muted}
   p.comments[id]=q
  end
  return p
 end,function(p,bind)
  bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end)
  for _,key in ipairs{'title','count','empty'}do bind(p[key],function(v)return v[key]end)end
  for id,q in pairs(p.comments)do
   bind(q.root,function(v)local a=v.comments[id].root;return{x=a.x,y=a.y,width=a.width,height=a.height,opacity=v.comments[id].opacity}end)
   for _,key in ipairs{'background','avatar_background','author','text','initials','reactions','heart','guide'}do
    if q[key]then bind(q[key],function(v)return v.comments[id][key]end)end
   end
  end
 end)
end)

local reactionIcons={heart='M 12 21 C 2 14 -1 7 4 3 C 7 1 10 3 12 6 C 14 3 17 1 20 3 C 25 7 22 14 12 21 Z',
 star='M 12 1 L 15 8 L 23 9 L 17 14 L 19 23 L 12 18 L 5 23 L 7 14 L 1 9 L 9 8 Z',
 like='M 3 10 L 7 10 L 11 3 Q 14 1 14 5 L 13 9 L 20 9 Q 23 9 22 13 L 20 21 L 8 21 L 7 20 L 3 20 Z',
 smile='M 22 12 A 10 10 0 1 1 2 12 A 10 10 0 1 1 22 12 Z M 7 8 L 7 9 M 17 8 L 17 9 M 7 14 Q 12 20 17 14'}
local function reaction_options(s,w,h)
 local count=U.integer(s.count,'count',18,1,64);local size=U.number(s.size,'size',math.min(32,math.min(w,h)*.10),8,80)
 assert(size<=math.min(w,h)*.25,'reaction size is too large for the canvas')
 local seed=U.integer(s.seed,'seed',7,0,2147483646)
 local icons=U.array(s.icons==nil and {'heart','star','like'} or s.icons,'icons',1,6)
 for _,kind in ipairs(icons)do assert(type(kind)=='string' and reactionIcons[kind],'unsupported reaction icon')end
 return count,size,seed,icons
end
local function hash(seed,index,salt)
 local n=(seed+index*374761+salt*668265)%2147483647
 n=(n*48271)%2147483647;n=(n*48271)%2147483647;return n/2147483647
end
H.named('reaction_burst',function(parent,o,t)
 return U.build(parent,o,t,560,360,180,180,function(s,ctx,w,h,initial)
  local p=palette(s,t);local n,size,seed,icons=reaction_options(s,w,h);local v={palette=p,reactions={}}
  local colors=U.array(s.colors==nil and {t.error,t.warning,t.info,t.accent} or s.colors,'colors',1,8)
  local parsed={};for i,color in ipairs(colors)do parsed[i]=U.color(color)end
  local duration=U.number(s.duration,'duration',2.4,.001,86400)
  local time=U.number(s.time,'time',ctx.time or 0,-1000000000,1000000000)
  local progress=s.progress~=nil and U.number(s.progress,'progress',0,0,1) or U.clamp(time/duration)
  local spread=U.number(s.spread,'spread',1,0,1)
  for i=1,n do
   local delay=(i-1)/n*.18;local u=U.clamp((progress-delay)/(1-delay));local drift=(hash(seed,i,1)*2-1)*w*.40*spread
   local angle=(hash(seed,i,2)*2-1)*220*u
   local alpha=(u==0 or u==1)and 0 or math.sin(math.pi*u)
   -- A padded 24-unit path at any rotation fits within .85*size of its centre.
   local inset=size*.85
   v.reactions[i]={x=U.clamp(w*.5+drift*u,inset,w-inset)-size/2,
    y=U.clamp(h*.8-h*1.8*u+h*1.2*u*u,inset,h-inset)-size/2,
    opacity=alpha,scale=.5+.5*alpha,rotation=angle,color=parsed[(i-1)%#parsed+1]}
  end
  v.emitter={opacity=.2*(1-progress),stroke=p.accent};return v
 end,function(n,w,h,initial)
  local count,size,seed,icons=reaction_options(initial,w,h);local p={reactions={}}
  p.emitter=ellipse(n,w*.5-size*.75,h*.8-size*.75,size*1.5,size*1.5,'#00000000');p.emitter:set{stroke=t.accent,stroke_width=1.5}
  for i=1,count do local kind=icons[(i-1)%#icons+1]
   local q={root=n:group{width=size,height=size,anchor_x=size/2,anchor_y=size/2},kind=kind}
   q.art=q.root:group{scale=size/24,width=24,height=24};q.shape=q.art:path{data=reactionIcons[kind],fill=t.accent,
    stroke=kind=='smile' and t.accent or '#00000000',stroke_width=1.8,stroke_join='round',stroke_cap='round'}
   p.reactions[i]=q
  end
  return p
 end,function(p,bind)
  bind(p.emitter,function(v)return v.emitter end)
  for i,q in ipairs(p.reactions)do
   bind(q.root,function(v)local a=v.reactions[i];return{x=a.x,y=a.y,opacity=a.opacity,scale=a.scale,rotation=a.rotation}end)
   bind(q.shape,function(v)return{fill=q.kind=='smile' and '#00000000' or v.reactions[i].color,stroke=q.kind=='smile' and v.reactions[i].color or '#00000000'}end)
  end
 end,{'count','size','seed','icons'})
end)

end
