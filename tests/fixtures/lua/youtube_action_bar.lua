-- Missing builders, stale toggle state, hidden gaps, early click boundaries,
-- non-atomic errors and lost sequence clocks must fail through the real host.
local M,C=Layercake,Layercake.components
assert(type(C.youtube_action_bar)=='function','missing YouTube action bar builder')
local targets={'like','dislike','subscribe','notifications'}
local default,custom,noClicks,scaled,atomic,tight
local masked,nested,reactive,blank={},{},{},{}
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b)assert(math.abs(a-b)<.00001,tostring(a)..' differs from '..tostring(b))end
local function state(c,want)
 for i,target in ipairs(targets)do if c.layout.buttons[target]then
  local active=want[i]
  local idle=target=='subscribe' and '#ffff0033' or '#ff272727'
  assert(get(c.parts[target..'_background'],'fill')==(active and '#ffe5e5e5' or idle),target..' toggle state is wrong')
  if target=='like' or target=='dislike'then
   assert(get(c.parts[target..'_thumb'],'fill')==(active and '#ff0f0f0f' or '#00000000'),target..' icon did not follow its toggle')
  elseif target=='subscribe'then
   assert(get(c.parts.subscribe_label,'text')==(active and 'Subscribed' or 'Subscribe'),'subscribe label is wrong')
   assert(get(c.parts.subscribe_play,'opacity')==(active and 0 or 1),'subscribe play icon is stale')
   assert(get(c.parts.subscribe_check,'opacity')==(active and 1 or 0),'subscribe check icon is stale')
  else
   assert(get(c.parts.notifications_label,'text')==(active and 'All notifications' or 'Notifications'),'notifications label is wrong')
   assert(get(c.parts.notifications_bell,'fill')==(active and '#ff0f0f0f' or '#00000000'),'bell fill is stale')
   assert(get(c.parts.notifications_ringing,'opacity')==(active and 1 or 0),'bell ringing state is stale')
  end
 end end
end
local function cursorTarget(c,target)
 local b=c.layout.buttons[target]
 assert(b,'cursor targets a hidden action')
 near(get(c.parts.cursor,'x')+12*c.layout.cursor_scale,b.click_x)
 near(get(c.parts.cursor,'y')+3.5*c.layout.cursor_scale,b.click_y)
 assert(b.click_x>b.x and b.click_x<b.x+b.width,'cursor misses button horizontally')
 assert(b.click_y>b.y and b.click_y<b.y+b.height,'cursor misses button vertically')
 near(get(c.parts.cursor,'opacity'),1)
end
local function layout(c,visible)
 local first,last,gap,count=nil,nil,nil,0
 for i,target in ipairs(targets)do
  local b=c.layout.buttons[target]
  assert((b~=nil)==visible[i],target..' layout visibility is wrong')
  if b then
   count=count+1
   assert(c.parts[target..'_button'] and c.parts[target..'_background'] and c.parts[target..'_icon'],'visible action has no native parts')
   assert(b.width>0 and b.height>0 and b.x>=0 and b.y>=0,'invalid action bounds')
   assert(b.x+b.width<=c.layout.width and b.y+b.height<=c.layout.height,'button escapes declared canvas')
   if last then
    local current=b.x-last.x-last.width
    assert(current>0,'visible buttons overlap')
    if gap then near(current,gap)else gap=current end
    near(b.y,last.y);near(b.height,last.height)
   end
   first=first or b;last=b
  else
   assert(c.parts[target..'_button']==nil,'hidden action allocated a button')
  end
 end
 if first then
  local rightmost=assert(last)
  near(first.x+rightmost.x+rightmost.width,c.layout.width)
 end
 local actual=0;for _ in pairs(c.layout.buttons)do actual=actual+1 end
 assert(actual==count,'layout exposes phantom actions')
 assert(c.parts.like_label==nil and c.parts.dislike_label==nil,'Like/Dislike gained text labels')
end
local function bindings()
 local d=M.state.derived
 return {x=d(function(ctx)return 10000+ctx.time*2 end),
  opacity=d(function(ctx)return ctx.time<2 and .7 or .6 end),
  name=d(function(ctx)return ctx.time<.5 and 'ready' or 'updated'end),
  subscribe_label=d(function(ctx)return ctx.time<.5 and 'Ready' or 'Ready now'end),
  completed_subscribe_label=d(function(ctx)return ctx.time<2 and 'Done' or 'Done again'end),
  idle_color=d(function(ctx)return ctx.time<.5 and '#123456' or '#234567'end),
  subscribe_color=d(function(ctx)return ctx.time<.5 and '#345678' or '#456789'end),
  active_color=d(function(ctx)return ctx.time<2 and '#abcdef' or '#fedcba'end),
  text_color=d(function(ctx)return ctx.time<.5 and '#eeeeee' or '#dddddd'end),
  active_text_color=d(function(ctx)return ctx.time<2 and '#222222' or '#333333'end),
  cursor_color=d(function(ctx)return ctx.time<1 and '#fefefe' or '#ababab'end),
  cursor_outline=d(function(ctx)return ctx.time<1 and '#010101' or '#121212'end),
  show_cursor=d(function(ctx)return ctx.time>=1 end)}
end
local function reactiveControl(parent,first,last,options)
 options=options or bindings();options.clicks={{at=1.2,target='subscribe'}}
 -- A saved parent's state must be authored in that parent's setup scope;
 -- attaching it later through set_state must preserve that original clock.
 local showCursor=options.show_cursor;options.show_cursor=nil
 local c=C.youtube_action_bar(parent,options)
 c:set_state{show_cursor=showCursor}
 reactive[#reactive+1]={control=c,first=first,last=last}
end
local demo=M.composition{width=704,height=224,fps=60,duration_in_frames=960,setup=function(scene)
 default=C.youtube_action_bar(scene,{x=10000})
 assert(default.root.type=='Group' and default.parts.content.type=='Clip' and default.add==default.root.add)
 assert(default.layout.width==640 and default.layout.height==160)
 assert(default.parts.subscribe_label.type=='Text' and default.parts.notifications_label.type=='Text','labels lost native editability')
 layout(default,{true,true,true,true})
 local before=#scene.children
 local invalid={
  {width=319},{height=95},{width=math.huge},{height=0/0},{font_family=false},
  {subscribe_label=false},{completed_subscribe_label=false},{notifications_label=false},{completed_notifications_label=false},
  {subscribe_label='\255'},{completed_notifications_label=string.rep('a',65537)},
  {idle_color='bad'},{subscribe_color='bad'},{active_color=false},{text_color='bad'},{active_text_color='bad'},
  {cursor_color=false},{cursor_outline='bad'},{show_cursor=1},{name=false},{x=math.huge},{opacity=2},
  {duration=0},{duration=-1},{duration=math.huge},{click_sound=1},{click_volume=-1},{click_volume=17},{click_volume=0/0},
  {show_like=1},{show_dislike='false'},{show_subscribe=0},{show_notifications=function()return true end},
  {clicks=false},{clicks='like'},{clicks={{at=-1,target='like'}}},{clicks={{at=0/0,target='like'}}},
  {clicks={{at=math.huge,target='like'}}},{clicks={{at='1',target='like'}}},{clicks={{target='like'}}},
  {clicks={{at=1}}},{clicks={{at=1,target='share'}}},{clicks={{at=1,target=false}}},
  {clicks={{at=1,target='like'},{at=1,target='subscribe'}}},{clicks={{at=2,target='like'},{at=1,target='subscribe'}}},
  {clicks={[1]={at=1,target='like'},[3]={at=3,target='subscribe'}}},{clicks={foo={at=1,target='like'}}},
  {show_like=false,clicks={{at=1,target='like'}}},{show_dislike=false,clicks={{at=1,target='dislike'}}},
  {show_subscribe=false,clicks={{at=1,target='subscribe'}}},{show_notifications=false,clicks={{at=1,target='notifications'}}},
 }
 local excess={};for i=1,129 do excess[i]={at=i,target='like'}end
 invalid[#invalid+1]={clicks=excess}
 for _,bad in ipairs(invalid)do
  assert(not pcall(function()C.youtube_action_bar(scene,bad)end),'invalid action bar construction accepted')
  assert(#scene.children==before,'invalid action bar allocated native nodes')
 end
 atomic=C.youtube_action_bar(scene,{x=10000})
 for _,patch in ipairs{{clicks={}},{duration=2},{click_sound=true},{click_volume=.5},
  {show_like=false},{show_dislike=false},{show_subscribe=false},{show_notifications=false},
  {subscribe_label='MUST ROLL BACK',active_color='bad'},
  {completed_notifications_label='MUST ROLL BACK',cursor_outline='bad'},
  {x=50,notifications_label=false}}do
  assert(not pcall(function()atomic:set_state(patch)end),'invalid/fixed patch accepted')
  near(get(atomic.root,'x'),10000)
  assert(get(atomic.parts.subscribe_label,'text')=='Subscribe','invalid patch mutated visible text')
 end
 local capacity={};for i=1,128 do capacity[i]={at=i,target='like'}end
 C.youtube_action_bar(scene,{x=10000,clicks=capacity})
 for _,size in ipairs{{320,96},{320,1200},{1800,96},{4096,4096}}do
  local c=C.youtube_action_bar(scene,{x=10000,width=size[1],height=size[2],subscribe_label=string.rep('日本語 café ',30)})
  layout(c,{true,true,true,true})
  assert(get(c.parts.subscribe_label,'font_size')>=8,'minimum-size bar made text unreadable')
 end
 for mask=0,15 do
  local options,visible={x=10000},{}
  for i,target in ipairs(targets)do visible[i]=math.floor(mask/2^(i-1))%2==1;options['show_'..target]=visible[i]end
  local c=C.youtube_action_bar(scene,options);layout(c,visible)
  masked[#masked+1]={control=c,visible=visible}
 end
 for _,value in ipairs{'','   '}do
  local c=C.youtube_action_bar(scene,{x=10000,subscribe_label=value,completed_subscribe_label=value,
   notifications_label=value,completed_notifications_label=value})
  blank[#blank+1]={control=c,value=value}
 end
 noClicks=C.youtube_action_bar(scene,{x=10000,clicks={}})
 local events={{at=0,target='like'},{at=.5,target='dislike'},{at=1,target='dislike'},
  {at=1.5,target='like'},{at=2,target='like'},{at=2.5,target='subscribe'},
  {at=3,target='notifications'},{at=3.5,target='subscribe'},{at=4,target='notifications'},
  {at=4.5,target='notifications'}}
 custom=C.youtube_action_bar(scene,{x=10000,clicks=events})
 tight=C.youtube_action_bar(scene,{x=10000,clicks={{at=30/60,target='like'},{at=31/60,target='subscribe'},
  {at=32/60,target='subscribe'},{at=33/60,target='notifications'}}})
 -- A fixed schedule must own its values, not retain caller-mutable event data.
 events[1].at=900;events[2].target='subscribe'
 scaled=C.youtube_action_bar(scene,{x=10000,duration=.5,clicks={{at=1.2,target='like'},{at=4,target='notifications'}}})
 reactiveControl(scene,0,959)
 scene:sequence{start=2,duration=5,time_origin=1.5,setup=function(outer)
  outer:group{}:sequence{start=.5,duration=4,time_origin=.25,setup=function(inner)
   nested[#nested+1]={control=C.youtube_action_bar(inner:group{},{x=10000}),first=150,last=389,like=177,subscribe=261,notifications=345}
  end}
 end}
 local savedBindings
 local saved=scene:sequence{start=2,duration=4,setup=function()savedBindings=bindings()end}:group{}
 local direct=C.youtube_action_bar(saved,{x=10000})
 local factory=saved.add:with_theme{font_family='DejaVu Sans',mono_family='DejaVu Sans Mono'}
 local bound=factory:youtube_action_bar{x=10000}
 local wrapped=C.youtube_action_bar(direct,{x=10000})
 for _,c in ipairs{direct,bound,wrapped}do
  nested[#nested+1]={control=c,first=120,last=359,like=192,subscribe=276,notifications=360}
 end
 reactiveControl(saved,120,359,savedBindings)
 for _,start in ipairs{8,12}do scene:sequence{start=start,duration=4,setup=function(stage)
  nested[#nested+1]={control=C.youtube_action_bar(stage,{x=10000}),first=start*60,last=(start+4)*60-1,
   like=start*60+72,subscribe=start*60+156,notifications=start*60+240}
  if start==8 then
   nested[#nested+1]={control=C.youtube_action_bar(stage,{x=10000,clicks={{at=1.2001,target='like'}}}),
    first=480,last=719,like=553,subscribe=math.huge,notifications=math.huge}
  end
 end}end
 scene:sequence{start=8,duration=8,time_origin=8.1,setup=function(outer)
  outer:group{}:sequence{start=.3,duration=4,time_origin=.3,setup=function(inner)
   nested[#nested+1]={control=C.youtube_action_bar(inner:group{},{x=10000}),first=504,last=743,
    like=576,subscribe=660,notifications=744}
  end}
 end}
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition)
 local want={frame>=72,false,frame>=156,frame>=240}
 state(default,want);state(atomic,want);state(noClicks,{false,false,false,false})
 near(get(noClicks.parts.cursor,'opacity'),0)
 for _,case in ipairs(masked)do state(case.control,want)
  if not(case.visible[1]or case.visible[3]or case.visible[4])then near(get(case.control.parts.cursor,'opacity'),0)end
 end
 -- Literal expected intervals independently specify all toggle transitions.
 local expected
 if frame<30 then expected={true,false,false,false}
 elseif frame<60 then expected={false,true,false,false}
 elseif frame<90 then expected={false,false,false,false}
 elseif frame<120 then expected={true,false,false,false}
 elseif frame<150 then expected={false,false,false,false}
 elseif frame<180 then expected={false,false,true,false}
 elseif frame<210 then expected={false,false,true,true}
 elseif frame<240 then expected={false,false,false,true}
 elseif frame<270 then expected={false,false,false,false}
 else expected={false,false,false,true}end
 state(custom,expected)
 if frame==30 then cursorTarget(tight,'like')end
 if frame==31 or frame==32 then cursorTarget(tight,'subscribe')end
 if frame==33 then cursorTarget(tight,'notifications')end
 if frame==72 then cursorTarget(default,'like');cursorTarget(scaled,'like')end
 if frame==156 then cursorTarget(default,'subscribe')end
 if frame==240 then cursorTarget(default,'notifications')end
 if frame==78 then
  assert(get(default.parts.like_icon,'scale')>1,'Like never popped after the click')
  assert(get(default.parts.like_button,'scale')<1,'Like press ended too early')
  near(get(scaled.parts.like_button,'scale'),1)
 end
 if frame==84 then
  assert(get(default.parts.like_icon,'scale')>1,'default icon pop ended too early')
  near(get(scaled.parts.like_icon,'scale'),1)
 end
 if frame==246 then assert(math.abs(get(default.parts.notifications_icon,'rotation'))>0,'notification bell never rang')end
 if frame==252 then
  assert(math.abs(get(default.parts.notifications_icon,'rotation'))>0,'default bell ring ended too early')
  near(get(scaled.parts.notifications_icon,'rotation'),0)
 end
 if frame==108 then
  near(get(scaled.parts.like_icon,'scale'),1)
  near(get(scaled.parts.like_button,'scale'),1)
 end
 for _,case in ipairs(blank)do for _,target in ipairs{'subscribe','notifications'}do
  local label=case.control.parts[target..'_label']
  assert(get(label,'text')==case.value,'empty or whitespace label changed')
  for _,key in ipairs{'x','y','width','height'}do
   local v=get(label,key);assert(type(v)=='number' and v==v and math.abs(v)<math.huge,'blank text has invalid geometry')
  end
 end end
 for _,case in ipairs(nested)do if frame>=case.first and frame<=case.last then
  state(case.control,{frame>=case.like,false,frame>=case.subscribe,frame>=case.notifications})
 end end
 for _,case in ipairs(reactive)do if frame>=case.first and frame<=case.last then
  local c=case.control;local t=(frame-case.first)/60;local active=frame-case.first>=72
  local label=active and(t<2 and 'Done' or 'Done again')or(t<.5 and 'Ready' or 'Ready now')
  local fill=active and(t<2 and '#ffabcdef' or '#fffedcba')or(t<.5 and '#ff345678' or '#ff456789')
  local color=active and(t<2 and '#ff222222' or '#ff333333')or(t<.5 and '#ffeeeeee' or '#ffdddddd')
  assert(get(c.parts.subscribe_label,'text')==label,'reactive label lost its parent clock')
  assert(get(c.parts.subscribe_background,'fill')==fill,'reactive subscribe color lost its parent clock')
  assert(get(c.parts.like_background,'fill')==(t<.5 and '#ff123456' or '#ff234567'),'reactive idle color lost its parent clock')
  assert(get(c.parts.subscribe_label,'color')==color,'reactive text color lost its parent clock')
  assert(get(c.root,'layer-id')==(t<.5 and 'ready' or 'updated'),'reactive name did not update')
  near(get(c.root,'x'),10000+t*2);near(get(c.root,'opacity'),t<2 and .7 or .6)
  assert(get(c.parts.cursor_body,'fill')==(t<1 and '#fffefefe' or '#ffababab'),'cursor color did not update')
  assert(get(c.parts.cursor_body,'stroke')==(t<1 and '#ff010101' or '#ff121212'),'cursor outline did not update')
  if t<1 then near(get(c.parts.cursor,'opacity'),0)end
  if frame-case.first==72 then cursorTarget(c,'subscribe')end
 end end
 return tree
end
return demo
