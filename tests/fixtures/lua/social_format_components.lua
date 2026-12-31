local M,C=Layercake,Layercake.components
local names={'link_preview','reshare_card','thread_post','short_video'}
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b)assert(math.abs(a-b)<.001,tostring(a)..' differs from '..tostring(b))end
local callbacks,aspectCallbacks,nested=0,0,{}
local link,reshare,thread,video,mutated
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 assert(C.content_warning==nil and scene.add.content_warning==nil,'removed content warning is still exported')
 for _,name in ipairs(names)do
  assert(type(C[name])=='function','missing social format: '..name)
  local c=C[name](scene,{});c.root:set{x=10000}
  assert(c.root.type=='Group' and c.parts.content.type=='Clip' and c.add==c.root.add)
  local before=#scene.children
  for _,bad in ipairs{{width=0},{height=0},{font_size=7},{font_family=false},{accent='invalid color'},{reveal=2}}do
   assert(not pcall(function()C[name](scene,bad)end),name..' accepted invalid setup')
   assert(#scene.children==before,name..' allocated nodes before validating setup')
   assert(not pcall(function()c:set_state(bad)end),name..' accepted invalid patch')
  end
 end
 local function content(n,w,h)
  callbacks=callbacks+1;assert(n.add.charts and n.add.diagrams,'callback lacks bound add namespace')
  n:rectangle{x=-100,y=-100,width=w+200,height=h+200,fill='#7395a5'}
  nested[#nested+1]=n.add:number_display{width=w,height=math.min(h,48),font_size=16,value=M.state.derived(function(ctx)return ctx.time end)}
 end
 local progress=M.state.derived(function(ctx)return math.min(1,ctx.time/5)end)
 link=C.link_preview(scene,{x=1000,thumbnail=content,domain='ovenling.dev',title='A useful link',reveal=progress})
 assert(link.parts.thumbnail.root.type=='Clip');link:set_state{loading=true}
 assert(get(link.parts.loading,'opacity')==1);link:set_state{loading=false}
 reshare=C.reshare_card(scene,{x=2000,media=content,quoted_author='Ana',commentary='Worth sharing',reveal=progress})
 assert(reshare.parts.media.root.type=='Clip')
 thread=C.thread_post(scene,{x=3000,posts={{id='one',author='Ana',text='First thought'},{id='two',author='Jo',text='Second thought'}},active='two',reveal=progress})
 assert(get(thread.parts.posts.two.marker,'fill')~=get(thread.parts.posts.one.marker,'fill'),'active marker is not distinct')
 local root=thread.parts.posts.one.root
 for _,patch in ipairs{{active='missing'},{posts={{id='two'},{id='one'}}},{posts={{id='one'}}}}do
  assert(not pcall(function()thread:set_state(patch)end),'thread accepted identity mutation')
  assert(thread.parts.posts.one.root==root and get(thread.parts.posts.two.marker,'fill')~=get(thread.parts.posts.one.marker,'fill'))
 end
 local records={{id='stable',author='Ana',text='Original'}}
 mutated=C.thread_post(scene,{x=9000,posts=records});records[1].id='changed';records[1].text='Mutated'
 mutated:set_state{active='stable'};assert(get(mutated.parts.posts.stable.text,'text')=='Original','caller mutation escaped copied state')
 video=C.short_video(scene,{x=4000,content=content,likes=120034,comments=0,shares=9,time=M.state.derived(function(ctx)return ctx.time end),duration=12,reveal=progress})
 assert(video.parts.media.root.type=='Clip');assert(get(video.parts.likes,'text')=='120,034' and get(video.parts.comments,'text')=='0','counts are not exact')
 near(get(video.parts.media.root,'width')/get(video.parts.media.root,'height'),9/16)
 for _,size in ipairs{{180,340},{180,1000},{800,340},{320,1000}}do
  local callbackWidth,callbackHeight
  local fitted=C.short_video(scene,{x=9000,width=size[1],height=size[2],content=function(n,w,h)
   aspectCallbacks=aspectCallbacks+1;callbackWidth,callbackHeight=w,h
   n:rectangle{x=-20,y=-20,width=w+40,height=h+40,fill='#7395a5'}
  end})
  local p=fitted.parts;local mw,mh=get(p.media.root,'width'),get(p.media.root,'height')
  near(mw/mh,9/16);near(callbackWidth,mw);near(callbackHeight,mh)
  near(get(p.body,'x')+get(p.media.root,'x'),(size[1]-mw)/2)
  near(get(p.body,'y')+get(p.media.root,'y'),(size[2]-mh)/2)
  for _,key in ipairs{'creator','caption','likes','comments','shares','likes_label','comments_label','shares_label','timestamp',
   'top_overlay','bottom_overlay','action_overlay','timeline_track'}do
   local node=p[key];local x,y=get(node,'x')or 0,get(node,'y')or 0
   assert(x>=0 and y>=0 and x+get(node,'width')<=mw+.001 and y+get(node,'height')<=mh+.001,'short video overlay escaped fitted media: '..key)
  end
  assert(get(p.action_overlay,'y')+get(p.action_overlay,'height')<=get(p.bottom_overlay,'y'),'short video actions overlap caption surface')
 end
 for _,size in ipairs{{179,1000},{180,339}}do local before=#scene.children;local called=false
  assert(not pcall(function()C.short_video(scene,{width=size[1],height=size[2],content=function()called=true end})end),'unreadable short video canvas accepted')
  assert(#scene.children==before and not called,'invalid short video canvas allocated nodes or invoked content')
 end
 assert(callbacks==3,'callbacks must execute once at construction')
 assert(aspectCallbacks==4,'fitted media callbacks must execute once at construction')
 for _,case in ipairs{{link,{thumbnail=function()end}},{reshare,{media=function()end}},{video,{content=function()end}},
  {video,{likes=-1}},{video,{duration=0}},{video,{time=-1}}}do
  assert(not pcall(function()case[1]:set_state(case[2])end),'invalid format patch accepted')
 end
 video:set_state{likes=120034}
 assert(not pcall(function()video:set_state{likes=9999999999999999,caption='MUST ROLL BACK'}end),'unreadable huge exact count accepted')
 assert(get(video.parts.likes,'text')=='120,034' and get(video.parts.caption,'text')~='MUST ROLL BACK','invalid patch partially applied')
 local before=#scene.children
 assert(not pcall(function()C.short_video(scene,{width=180,height=360,font_size=128,likes=1000000000000})end),'impossible exact readout accepted')
 assert(#scene.children==before,'exact-readout failure allocated a root')
 local long=string.rep('日本語 Кириллица very long ',35)
 for _,spec in ipairs{{'link_preview',{title=long,excerpt=long,domain=long}},{'reshare_card',{author=long,commentary=long,quoted_text=long}},
  {'thread_post',{posts={{id='one',author=long,text=long}}}},{'short_video',{creator=long,caption=long}}}do
  local c=C[spec[1]](scene,spec[2]);c.root:set{x=9000}
 end
 local function measured(n)
  if n.type=='Text' and get(n,'text') and get(n,'text')~='' then
   local size=get(n,'font_size');assert(size>=8,'format text became unreadable')
   local m=M.text.measure_text(get(n,'text'),{width=get(n,'width'),font_family=get(n,'font_family'),font_size=size,font_weight=get(n,'font_weight'),wrap=get(n,'wrap') or 'none'})
   assert(m.width<=get(n,'width')+.1 and m.height<=get(n,'height')+.1,'format text escaped its measured box: '..get(n,'text'))
  end
  for _,child in ipairs(n.children or {})do measured(child)end
 end
 measured(scene)
 local empty=C.thread_post(scene,{x=9000,posts={}});assert(get(empty.parts.empty,'opacity')==1)
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition)
 assert(callbacks==3,'callback ran during playback')
 assert(aspectCallbacks==4,'fitted media callback ran during playback')
 for _,n in ipairs(nested)do assert(get(n.parts.value,'text')==tostring(math.floor(frame/30+.5)),'nested callback time changed')end
 local reveal=math.min(1,frame/150)
 near(get(link.parts.body,'opacity'),reveal);near(get(reshare.parts.body,'opacity'),reveal)
 near(get(video.parts.timeline,'width'),get(video.parts.timeline_track,'width')*(frame/30)/12)
 assert(thread.parts.posts.one.root and mutated.parts.posts.stable.root,'seeking recreated native topology')
 return tree
end
return demo
