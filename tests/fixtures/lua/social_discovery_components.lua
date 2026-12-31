local M,C=Layercake,Layercake.components
local names={'story_highlights','mention_chip','hashtag_board','creator_list','social_link_hub'}
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local calls=0
local highlights,mention,trends,creators,hub
return M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 for _,name in ipairs(names)do
  assert(type(C[name])=='function','missing discovery component: '..name)
  local c=C[name](scene,{});c.root:set{x=10000}
  assert(c.parts.content.type=='Clip' and c.add==c.root.add)
  for _,bad in ipairs{{width=0},{height=-1},{font_size=12.5},{accent='bad color'}}do
   local before=#scene.children
   assert(not pcall(function()C[name](scene,bad)end),'invalid discovery setup accepted')
   assert(#scene.children==before,'invalid discovery setup allocated nodes')
   assert(not pcall(function()c:set_state(bad)end),'invalid discovery patch accepted')
  end
 end
 local function cover(n,w,h)calls=calls+1;n.add:rectangle{width=w,height=h,fill='#73bbac'}end
 highlights=C.story_highlights(scene,{x=10000,items={{id='one',label='Making',cover=cover},{id='two',label='Travels'}},selected='one'})
 assert(calls==1 and highlights.parts.items.one.cover.root.type=='Clip','highlight callback contract')
 highlights:set_state{secondary_color='#abcdef'}
 assert(get(highlights.parts.items.two.cover.background,'fill')=='#ffabcdef','highlight fallback art ignored palette')
 assert(get(highlights.parts.items.one.ring,'stroke')~=get(highlights.parts.items.two.ring,'stroke'),'selected highlight ring is indistinguishable')
 local retained=get(highlights.parts.items.one.label,'text')
 assert(not pcall(function()highlights:set_state{items={{id='changed'},{id='two'}}}end),'highlight identity changed')
 assert(get(highlights.parts.items.one.label,'text')==retained,'highlight failed patch leaked')
 mention=C.mention_chip(scene,{x=10000,handle='@ana',verified=true,selected=false})
 assert(get(mention.parts.verification,'opacity')==1,'verified mention has no badge')
 mention:set_state{verified=false,selected=true}
 assert(get(mention.parts.verification,'opacity')==0,'mention verification did not update')
 for _,size in ipairs{{180,64},{570,120}}do
  local chip=C.mention_chip(scene,{x=10000,width=size[1],height=size[2],verified=true,
   handle='@'..string.rep('日本語café',12)})
  local badge=chip.parts.verification
  assert(get(badge,'width')==32 and get(badge,'height')==32,'verification badge must be readable')
  assert(math.abs(get(badge,'y')+16-size[2]/2)<.001,'verification badge is not centered')
  assert(get(badge,'x')+32<=size[1]-12,'verification badge escaped its right inset')
  local handle=chip.parts.handle
  assert(get(handle,'x')+get(handle,'width')<get(badge,'x'),'verified handle overlaps the badge')
  chip:set_state{verified=false}
  assert(get(badge,'opacity')==0 and chip.parts.verification==badge)
  chip:set_state{verified=true}
  assert(get(badge,'opacity')==1 and chip.parts.verification==badge)
 end
 trends=C.hashtag_board(scene,{x=10000,items={{id='a',tag='#motion',posts=12345,growth=12.25},{id='b',tag='#design',posts=0,growth=-2}},selected='b'})
 assert(get(trends.parts.items.a.count,'text')=='12,345','trend count lost precision')
 assert(get(trends.parts.items.a.growth,'text')=='+12.25%','growth formatting')
 assert(get(trends.parts.items.b.growth,'text')=='−2%','negative growth formatting')
 creators=C.creator_list(scene,{x=10000,items={{id='ana',name='Ana',followers=10001,follow_state='following'},{id='jo',name='Jo',follow_state='requested'}}})
 assert(get(creators.parts.items.ana.follow_label,'text')=='Following','creator follow state')
 assert(get(creators.parts.items.ana.followers,'text')=='10,001 followers','creator count precision')
 hub=C.social_link_hub(scene,{x=10000,links={{id='work',label='Selected work',url='example.test/work'},{id='shop',label='Shop',enabled=false}},selected='work'})
 assert(get(hub.parts.links.shop.root,'opacity')<1,'disabled link must have visual state')
 for _,case in ipairs{{highlights,{selected='missing'}},{trends,{items={{id='a',posts=-1},{id='b'}}}},
  {creators,{items={{id='ana',follow_state='unknown'},{id='jo'}}}},{hub,{selected='missing'}}}do
  assert(not pcall(function()case[1]:set_state(case[2])end),'invalid discovery semantic state accepted')
 end
 for _,name in ipairs{'story_highlights','hashtag_board','creator_list'}do
  local empty=C[name](scene,{x=10000,items={}})
  assert(get(empty.parts.empty,'opacity')==1,'empty discovery collection missing placeholder')
 end
 local empty=C.social_link_hub(scene,{x=10000,links={}})
 assert(get(empty.parts.empty,'opacity')==1,'empty hub missing placeholder')
 for _,case in ipairs{{'story_highlights',{items=false}},{'hashtag_board',{items={{id='a'},{id='a'}}}},
  {'creator_list',{items={{id='a',avatar=false}}}},{'social_link_hub',{links={{id='a',url=false}}}},
  {'mention_chip',{handle='\255'}},{'mention_chip',{avatar=false}},{'story_highlights',{items={{id='a',seen='yes'}}}}}do
  local before=#scene.children
  assert(not pcall(function()C[case[1]](scene,case[2])end),'invalid discovery input accepted')
  assert(#scene.children==before,'invalid discovery input attached nodes')
 end
 local source={items={{id='a',name='Original'}},x=10000}
 local fixed=C.creator_list(scene,source);source.items[1].id='b'
 assert(not pcall(function()fixed:set_state{items=source.items}end),'caller mutation changed fixed IDs')
 local d=M.state.derived
 highlights:set_state{selected=d(function(ctx)return ctx.time<2 and 'one' or 'two'end),progress=d(function(ctx)return (ctx.time%3)/3 end)}
 mention:set_state{selected=d(function(ctx)return ctx.time>=1 end)}
 trends:set_state{reveal=d(function(ctx)return math.min(1,ctx.time/2)end)}
 creators:set_state{reveal=d(function(ctx)return math.min(1,ctx.time/2)end)}
 hub:set_state{selected=d(function(ctx)return ctx.time<2 and 'work' or 'shop'end)}
end}
