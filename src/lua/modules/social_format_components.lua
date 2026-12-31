
return function(M,H)
local U=require('layercake.motion_toolkit_helpers')(M,H)
local function palette(s,t)
 return{ink=U.color(s.color,t.foreground),muted=U.color(s.muted_color,t.muted),accent=U.color(s.accent,t.accent),
  surface=U.color(s.surface_color,t.surface),alt=U.color(s.secondary_color,t.surface_alt),border=U.color(s.border_color,t.border)}
end
local function text(s,t,value,x,y,w,h,scale,color,weight,lines,exact,align)
 return U.text(value,x,y,w,h,t,{font_size=math.max(8,math.floor((s.font_size or 16)*(scale or 1))),
  font_family=s.font_family or t.font_family,font_weight=weight or s.font_weight or 500,color=color,
  lines=lines or 1,truncate=not exact,align=align or 'left'})
end
local function cb(value,key)assert(value==nil or type(value)=='function',key..' must be a callback')end
local function reveal(s)return U.number(s.reveal,'reveal',1,0,1)end
local function count(value,key)return M.text.format_number(U.integer(value,key,0,0,1000000000000),{decimals=0,grouping=true})end
local function label(n,t)return U.label(n,t)end
local function shell(n,w,h,t)return H.rect(n,1,1,w-2,h-2,t.surface,14,{stroke=t.border,stroke_width=1})end
local function link_labels(p,bind,keys)
 for _,key in ipairs(keys)do bind(p[key],function(v)return v[key]end)end
end
local function background(p,bind)
 bind(p.background,function(v)return{fill=v.palette.surface,stroke=v.palette.border}end)
end
local function fallback(slot,w,h,t)
 slot.background=H.rect(slot.content,0,0,w,h,t.surface_alt)
 slot.disc=slot.content:ellipse{x=w*.2,y=h*.1,width=w*.7,height=w*.7,fill=t.accent}
 slot.band=slot.content:path{data=U.path({{0,h*.8},{w,h*.35},{w,h},{0,h}},true),fill=t.surface}
end
local function bind_slot(q,bind)
 if q.background then
  bind(q.background,function(v)return{fill=v.palette.alt}end)
  bind(q.disc,function(v)return{fill=v.palette.accent}end)
  bind(q.band,function(v)return{fill=v.palette.surface}end)
 end
end
H.named('link_preview',function(parent,o,t)
 return U.build(parent,o,t,560,300,300,200,function(s,ctx,w,h)
  cb(s.thumbnail,'thumbnail');local p=palette(s,t);local thumb=math.min(w*.32,h-32);local x=32+thumb;local tw=w-x-16
  local available=h-100;local v={palette=p,shown=reveal(s),loading=U.boolean(s.loading,'loading',false) and 1 or 0}
  v.domain=text(s,t,U.string(s.domain,'domain','ovenling.dev'),x,16,tw,24,.75,p.accent,600)
  v.title=text(s,t,U.string(s.title,'title','Something worth opening'),x,46,tw,available*.45,1.35,p.ink,700,2)
  v.excerpt=text(s,t,U.string(s.excerpt,'excerpt','A clear idea, a useful resource, and a little context before you follow the link.'),x,52+available*.45,tw,available*.45,.85,p.muted,500,3)
  v.destination=text(s,t,'Open link  ↗',x,h-44,tw,26,.78,p.accent,600)
  v.loading_label=text(s,t,'Loading preview…',16,0,w-32,24,.8,p.muted,500)
  v.loading_width=(w-32)*(1-v.shown);return v
 end,function(n,w,h,initial)
  local p={background=shell(n,w,h,t)};p.body=n:group{width=w,height=h}
  local thumb=math.min(w*.32,h-32);p.thumbnail=U.slot(p.body,16,16,thumb,h-32,initial.thumbnail)
  if not initial.thumbnail then fallback(p.thumbnail,thumb,h-32,t)end
  for _,key in ipairs{'domain','title','excerpt','destination'}do p[key]=label(p.body,t)end
  p.loading=n:group{x=0,y=h-26,width=w,height=24};p.loading_background=H.rect(p.loading,0,0,w,24,t.surface)
  p.loading_label=label(p.loading,t);p.loading_track=H.rect(p.loading,16,22,w-32,2,t.border)
  p.loading_fill=H.rect(p.loading,16,22,0,2,t.accent)
  return p
 end,function(p,bind)
  background(p,bind);bind_slot(p.thumbnail,bind)
  bind(p.body,function(v)return{opacity=v.shown}end);bind(p.loading,function(v)return{opacity=v.loading}end)
  bind(p.loading_fill,function(v)return{width=v.loading_width,fill=v.palette.accent}end)
  bind(p.loading_background,function(v)return{fill=v.palette.surface}end);bind(p.loading_track,function(v)return{fill=v.palette.border}end)
  link_labels(p,bind,{'domain','title','excerpt','destination','loading_label'})
 end,{'thumbnail'})
end)
H.named('reshare_card',function(parent,o,t)
 return U.build(parent,o,t,560,400,300,280,function(s,ctx,w,h)
  cb(s.media,'media');local p=palette(s,t);local v={palette=p,shown=reveal(s)}
  v.author=text(s,t,U.string(s.author,'author','Studio North'),20,12,w-40,28,1,p.ink,700)
  v.commentary=text(s,t,U.string(s.commentary,'commentary','A useful perspective worth passing along.'),20,44,w-40,h*.16,1,p.ink,500,2)
  local top=h*.32;local mediaW=s.media and w*.28 or 0;local quoteW=w-72-mediaW
  v.quoted_author=text(s,t,U.string(s.quoted_author,'quoted_author','Ana Petrović'),36,top+12,quoteW,26,.85,p.accent,700)
  v.quoted_text=text(s,t,U.string(s.quoted_text,'quoted_text','Good work makes the next step easier to see.'),36,top+44,quoteW,h*.36,.95,p.ink,500,4)
  v.context=text(s,t,U.string(s.context,'context','Shared with a little context'),20,h-42,w-40,24,.7,p.muted,500)
  return v
 end,function(n,w,h,initial)
  local p={background=shell(n,w,h,t)};p.body=n:group{width=w,height=h}
  p.author=label(p.body,t);p.commentary=label(p.body,t)
  p.quote_background=H.rect(p.body,20,h*.32,w-40,h*.50,t.surface_alt,10,{stroke=t.border,stroke_width=1})
  p.quote_rule=H.rect(p.body,20,h*.32+12,3,h*.50-24,t.accent,1.5)
  local mediaW=initial.media and w*.28 or 0
  p.media=U.slot(p.body,w-32-mediaW,h*.32+12,math.max(1,mediaW),h*.50-24,initial.media)
  for _,key in ipairs{'quoted_author','quoted_text','context'}do p[key]=label(p.body,t)end
  return p
 end,function(p,bind)
  background(p,bind);bind(p.body,function(v)return{opacity=v.shown}end)
  bind(p.quote_background,function(v)return{fill=v.palette.alt,stroke=v.palette.border}end)
  bind(p.quote_rule,function(v)return{fill=v.palette.accent}end)
  link_labels(p,bind,{'author','commentary','quoted_author','quoted_text','context'})
 end,{'media'})
end)
local postDefaults={{id='idea',author='Studio North',text='Start with one clear thought.'},
 {id='detail',author='Studio North',text='Give the useful detail enough room.'},{id='share',author='Studio North',text='Leave a clear next step.'}}
local function posts(s,initial)
 local a=U.records(s.posts,'posts',postDefaults,0,5)
 U.same_records(a,U.records(initial.posts,'posts',postDefaults,0,5),'posts');return a
end
H.named('thread_post',function(parent,o,t)
 return U.build(parent,o,t,560,400,320,240,function(s,ctx,w,h,initial)
  local p=palette(s,t);local records=posts(s,initial);local v={palette=p,posts={}};local ids={}
  for _,a in ipairs(records)do ids[a.id]=true end
  local active=U.string(s.active,'active','');assert(active=='' or ids[active],'active must reference a post ID')
  local shown=reveal(s);local row=(h-62)/math.max(1,#records);assert(row>=34,'thread rows need at least 34 pixels')
  v.title=text(s,t,U.string(s.title,'title','A thought in a few parts'),20,12,w-40,30,1.1,p.ink,700)
  v.empty=text(s,t,'No posts yet',20,h*.45,w-40,30,.9,p.muted,500);v.empty.opacity=#records==0 and 1 or 0
  for i,a in ipairs(records)do
   v.posts[a.id]={opacity=U.clamp(shown*#records-i+1),fill=a.id==active and p.alt or p.surface,
    marker=a.id==active and p.accent or p.border,
    number=text(s,t,tostring(i),0,0,24,24,.8,a.id==active and p.surface or p.ink,700,1,true,'center'),
    author=text(s,t,U.string(a.author,'post author','Studio North'),38,0,w-96,math.max(14,row*.28),.8,p.accent,700),
    text=text(s,t,U.string(a.text,'post text',''),38,math.max(14,row*.28),w-96,math.max(16,row*.59),.95,p.ink,500,row>=68 and 2 or 1)}
  end;return v
 end,function(n,w,h,initial)
  local p={background=shell(n,w,h,t),posts={}};p.title=label(n,t);p.empty=label(n,t)
  local records=posts(initial,initial);local row=(h-62)/math.max(1,#records)
  for i,a in ipairs(records)do
   local q={root=n:group{x=20,y=56+(i-1)*row,width=w-40,height=row}}
   q.background=H.rect(q.root,30,-2,w-70,row-4,t.surface,6)
   if i<#records then q.connector=H.rect(q.root,11,24,2,row-20,t.border,1)end
   q.marker=q.root:ellipse{width=24,height=24,fill=t.border}
   q.number=label(q.root,t);q.author=label(q.root,t);q.text=label(q.root,t);p.posts[a.id]=q
  end;return p
 end,function(p,bind)
  background(p,bind);link_labels(p,bind,{'title','empty'})
  for id,q in pairs(p.posts)do
   bind(q.root,function(v)return{opacity=v.posts[id].opacity}end)
   bind(q.background,function(v)return{fill=v.posts[id].fill}end)
   bind(q.marker,function(v)return{fill=v.posts[id].marker}end)
   if q.connector then bind(q.connector,function(v)return{fill=v.palette.border}end)end
   for _,key in ipairs{'number','author','text'}do bind(q[key],function(v)return v.posts[id][key]end)end
  end
 end)
end)
local function clock(value)
 local seconds=math.floor(value);local hours=math.floor(seconds/3600);local minutes=math.floor(seconds/60)%60
 return hours>0 and ('%d:%02d:%02d'):format(hours,minutes,seconds%60) or ('%d:%02d'):format(minutes,seconds%60)
end
local function video_geometry(w,h)
 local mw=math.min(w,h*9/16);local mh=mw*16/9
 assert(mw>=180 and mh>=320,'short video media needs at least 180 by 320 pixels')
 return(w-mw)/2,(h-mh)/2,mw,mh
end
local function video_rail(w,h)
 local width=math.min(76,w*.36);local top=h*.20;local step=(h-132-top)/3;local labelh=math.min(20,step-24)
 assert(labelh>=16,'short video media needs more space for actions')
 return w-width-8,top,width,step,labelh
end
H.named('short_video',function(parent,o,t)
 return U.build(parent,o,t,236,420,180,340,function(s,ctx,cw,ch)
  cb(s.content,'content');local p=palette(s,t);local x,y,w,h=video_geometry(cw,ch);local v={palette=p,shown=reveal(s)}
  local duration=U.number(s.duration,'duration',30,.001,359999);local time=U.number(s.time,'time',0,0,duration)
  v.creator=text(s,t,U.string(s.creator,'creator','@studionorth'),14,12,w-28,28,.85,p.ink,700)
  v.caption=text(s,t,U.string(s.caption,'caption','One small idea, made useful.'),14,h-116,w-28,54,.9,p.ink,600,3)
  local railx,raily,railw,step,labelh=video_rail(w,h)
  for i,key in ipairs{'likes','comments','shares'}do
   local y=raily+(i-1)*step
   v[key]=text(s,t,count(s[key],key),railx,y+labelh,railw,24,.72,p.ink,700,1,true,'center')
   v[key..'_label']=text(s,t,key,railx,y,railw,labelh,.6,p.muted,600,1,false,'center')
  end
  v.timestamp=text(s,t,clock(time)..' / '..clock(duration),14,h-50,w-28,22,.65,p.ink,600,1,true)
  v.timeline=(w-28)*time/duration;return v
 end,function(n,cw,ch,initial)
  local x,y,w,h=video_geometry(cw,ch);local p={background=shell(n,cw,ch,t)};p.body=n:group{x=x,y=y,width=w,height=h}
  p.media=U.slot(p.body,0,0,w,h,initial.content);if not initial.content then fallback(p.media,w,h,t)end
  p.top_overlay=H.rect(p.body,0,0,w,52,t.surface)
  p.bottom_overlay=H.rect(p.body,0,h-124,w,124,t.surface)
  local railx,raily,railw,step=video_rail(w,h)
  p.action_overlay=H.rect(p.body,railx,raily,railw,step*3,t.surface,10)
  for _,key in ipairs{'creator','caption','likes','comments','shares','likes_label','comments_label','shares_label','timestamp'}do p[key]=label(p.body,t)end
  p.timeline_track=H.rect(p.body,14,h-20,w-28,3,t.border,1.5)
  p.timeline=H.rect(p.body,14,h-20,0,3,t.accent,1.5);return p
 end,function(p,bind)
  background(p,bind);bind_slot(p.media,bind);bind(p.body,function(v)return{opacity=v.shown}end)
  for _,key in ipairs{'top_overlay','bottom_overlay','action_overlay'}do bind(p[key],function(v)return{fill=v.palette.surface}end)end
  bind(p.timeline_track,function(v)return{fill=v.palette.border}end)
  bind(p.timeline,function(v)return{width=v.timeline,fill=v.palette.accent}end)
  link_labels(p,bind,{'creator','caption','likes','comments','shares','likes_label','comments_label','shares_label','timestamp'})
 end,{'content'})
end)
end
