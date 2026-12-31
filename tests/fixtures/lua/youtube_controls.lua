-- Missing builders, early/late clicks, unchanged icons, invalid hidden options,
-- mutable timing, lost cursor targeting and accumulated seek state fail here.
local M,C=Layercake,Layercake.components
local specs={
 {name='youtube_subscribe',idle='Subscribe',active='Subscribed'},
 {name='youtube_notifications',idle='Notifications',active='All notifications'},
 {name='youtube_like',idle='Like',active='Liked'},
}
local byName={};for _,spec in ipairs(specs)do
 byName[spec.name]=spec
 assert(type(C[spec.name])=='function','missing YouTube control: '..spec.name)
end
local controls,nested,boundaries,reactive,blank={},{},{},{},{}
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b)assert(math.abs(a-b)<.00001,tostring(a)..' differs from '..tostring(b))end
local function idleColor(name)return name=='youtube_subscribe' and '#ffff0033' or '#ff272727'end
local function iconState(name,c,active)
 local p=c.parts
 if name=='youtube_subscribe'then
  assert(get(p.play,'opacity')==(active and 0 or 1),name..' kept its original icon after confirmation')
  assert(get(p.check,'opacity')==(active and 1 or 0),name..' did not switch its confirmation check')
 elseif name=='youtube_notifications'then
  assert(get(p.bell,'fill')==(active and '#ff0f0f0f' or '#00000000'),'bell did not fill after click')
  assert(get(p.ringing,'opacity')==(active and 1 or 0),'notification ringing state did not change')
 elseif name=='youtube_like'then
  assert(get(p.thumb,'fill')==(active and '#ff0f0f0f' or '#00000000'),name..' did not fill its icon after click')
 end
end
local function reactiveBindings()
 local d=M.state.derived
 return {options={x=d(function(ctx)return 10000+ctx.time*2 end),
  opacity=d(function(ctx)return ctx.time<2 and .7 or .6 end),
  name=d(function(ctx)return ctx.time<.5 and 'ready' or 'updated'end),
  label=d(function(ctx)return ctx.time<.5 and 'Ready' or 'Ready now'end),
  idle_color=d(function(ctx)return ctx.time<.5 and '#123456' or '#234567'end),
  active_color=d(function(ctx)return ctx.time<2 and '#abcdef' or '#fedcba'end),
  text_color=d(function(ctx)return ctx.time<.5 and '#eeeeee' or '#dddddd'end),
  active_text_color=d(function(ctx)return ctx.time<2 and '#222222' or '#333333'end),
  cursor_color=d(function(ctx)return ctx.time<1 and '#fefefe' or '#ababab'end),
  cursor_outline=d(function(ctx)return ctx.time<1 and '#010101' or '#121212'end)},
  patch={completed_label=d(function(ctx)return ctx.time<2 and 'Done' or 'Done again'end),
   show_cursor=d(function(ctx)return ctx.time>=1 end)}}
end
local function reactiveControl(parent,spec,first,last,bindings)
 local b=bindings or reactiveBindings()
 local c=C[spec.name](parent,b.options)
 -- Installing a binding through set_state must retain the parent's local clock,
 -- including when the saved parent is used during root composition setup.
 c:set_state(b.patch)
 reactive[#reactive+1]={control=c,name=spec.name,first=first,last=last}
end
local demo=M.composition{width=640,height=360,fps=60,duration_in_frames=960,setup=function(scene)
 for _,spec in ipairs(specs)do
  local name=spec.name
  local c=C[name](scene,{x=10000})
  assert(c.root.type=='Group' and c.parts.content.type=='Clip' and c.add==c.root.add)
  assert(c.parts.label.type=='Text','YouTube label stopped being editable Text')
  assert(c.layout.width==360 and c.layout.height==160)
  assert(get(c.parts.label,'text')==spec.idle,name..' has the wrong default label')
  local before=#scene.children
  for _,bad in ipairs{{width=199},{height=95},{width=4097},{font_size=7},{font_family=false},
    {font_weight=0},{label=false},{completed_label=false},{label='\255'},
    {completed_label=string.rep('a',65537)},{idle_color='bad'},{active_color=false},
    {text_color='bad'},{active_text_color='bad'},{cursor_color=false},{cursor_outline='bad'},
    {click_at=-1},{click_at=0/0},{duration=0},{duration=math.huge},
    {click_sound=1},{click_volume=-1},{click_volume=17},{click_volume=0/0},
    {show_cursor=1},{name=false},{x=math.huge},{opacity=2},{content=function()end}}do
   assert(not pcall(function()C[name](scene,bad)end),name..' accepted invalid construction')
   assert(#scene.children==before,'invalid options allocated native nodes')
   local old=get(c.parts.label,'text')
   assert(not pcall(function()c:set_state(bad)end),name..' accepted invalid patch')
   assert(get(c.parts.label,'text')==old,'invalid patch changed native text')
  end
  for _,patch in ipairs{{click_at=2},{duration=2},{click_sound=true},{click_volume=.5},{font_size=20},{font_family='Other'},{font_weight=700}}do
   assert(not pcall(function()c:set_state(patch)end),'fixed property accepted a replacement')
  end
  assert(not pcall(function()c:set_state{label='MUST ROLL BACK',active_color='bad'}end))
  assert(get(c.parts.label,'text')~='MUST ROLL BACK','invalid hidden active color corrupted idle state')
  c:set_state{label='Ready',completed_label='Complete',idle_color='#123456',active_color='#abcdef',
    text_color='#eeeeee',active_text_color='#222222',cursor_color='#fefefe',cursor_outline='#010101',name='editable'}
  assert(get(c.root,'layer-id')=='editable')
  assert(get(c.parts.background,'fill')=='#ff123456')
  c:set_state{show_cursor=false};assert(get(c.parts.cursor,'opacity')==0)
  for _,size in ipairs{{200,96},{200,1200},{1800,96},{4096,4096}}do
   local small=C[name](scene,{x=10000,width=size[1],height=size[2],label=string.rep('日本語 café ',30)})
   assert(get(small.parts.label,'font_size')>=8,'layout produced unreadable text')
  end
  controls[name]=C[name](scene,{x=10000})
  for _,value in ipairs{'','   '}do
   local empty=C[name](scene,{x=10000,label=value,completed_label=value})
   blank[#blank+1]={control=empty,value=value}
  end
  reactiveControl(scene,spec,0,959)
 end
 scene:sequence{start=2,duration=5,time_origin=1.5,setup=function(outer)
  outer:group{}:sequence{start=.5,duration=4,time_origin=.25,setup=function(inner)
   for _,spec in ipairs(specs)do nested[spec.name]=C[spec.name](inner:group{}, {x=10000})end
  end}
 end}
 -- Decimal subtraction at chapter starts 8 and 12 rounds local 1.2 just below
 -- the authored click. Assert those exact global frames, including reverse seeks.
 local function boundary(parent,name,first,last,click_frame,click_at)
  boundaries[#boundaries+1]={control=C[name](parent,{x=10000,click_at=click_at}),
   name=name,first=first,last=last,click_frame=click_frame}
 end
 -- A saved sequence/group handle may be used directly during root setup;
 -- both public construction paths must still capture that parent's clock.
 local savedLabels,savedBindings={},{}
 local saved=scene:sequence{start=2,duration=4,setup=function()
  for _,spec in ipairs(specs)do
   savedLabels[spec.name]=M.state(spec.idle)
   savedBindings[spec.name]=reactiveBindings()
  end
 end}:group{}
 for _,spec in ipairs(specs)do
  local name=spec.name;local savedLabel=savedLabels[name]
  local direct=C[name](saved,{x=10000,label=savedLabel})
  local factory=saved.add:with_theme{font_family='DejaVu Sans',mono_family='DejaVu Sans Mono'}
  local bound=factory[name](factory,{x=10000,click_sound=name=='youtube_subscribe'})
  local wrapped=C[name](direct,{x=10000})
  for _,c in ipairs{direct,bound,wrapped}do
   c:set_state{cursor_color='#ffffff',label=savedLabel}
   boundaries[#boundaries+1]={control=c,name=name,first=120,last=359,click_frame=192}
  end
  reactiveControl(saved,spec,120,359,savedBindings[name])
 end
 for _,start in ipairs{8,12}do
  scene:sequence{start=start,duration=4,setup=function(stage)
   for _,spec in ipairs(specs)do
    boundary(stage,spec.name,start*60,(start+4)*60-1,start*60+72)
   end
   if start==8 then
    -- An authored sub-frame click must not be pulled onto the preceding frame.
    boundary(stage,'youtube_subscribe',480,719,553,1.2001)
   end
  end}
 end
 scene:sequence{start=8,duration=8,time_origin=8.1,setup=function(outer)
  outer:group{}:sequence{start=.3,duration=4,time_origin=.3,setup=function(inner)
   for _,spec in ipairs(specs)do boundary(inner:group{},spec.name,504,743,576)end
  end}
 end}
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition);local time=frame/60
 for name,c in pairs(controls)do
  local active=time>=1.2;local spec=byName[name]
  assert(get(c.parts.label,'text')==(active and spec.active or spec.idle),name..' text switched at the wrong time')
  assert(get(c.parts.background,'fill')==(active and '#ffe5e5e5' or idleColor(name)),name..' color switched at the wrong time')
  iconState(name,c,active)
  if frame==72 then
   local layout=c.layout
   near(get(c.parts.cursor,'x')+12*layout.cursor_scale,layout.click_x)
   near(get(c.parts.cursor,'y')+3.5*layout.cursor_scale,layout.click_y)
   assert(layout.click_x>layout.button_x and layout.click_x<layout.button_x+layout.button_width)
   assert(layout.click_y>layout.button_y and layout.click_y<layout.button_y+layout.button_height)
  end
  if name=='youtube_like'then
   if frame==78 then assert(get(c.parts.icon,'scale')>1,'like icon never popped after click')end
   if time>=1.8 or not active then near(get(c.parts.icon,'scale'),1)end
  end
  if name=='youtube_notifications' and frame==78 then
   assert(math.abs(get(c.parts.icon,'rotation'))>0,'notification bell never rang after click')
  end
  if time>=1.8 then near(get(c.parts.cursor,'opacity'),0);near(get(c.parts.button,'scale'),1);near(get(c.parts.icon,'rotation'),0)end
 end
 for _,case in ipairs(blank)do
  local label=case.control.parts.label
  assert(label.type=='Text' and get(label,'text')==case.value,'empty or whitespace label changed')
  for _,key in ipairs{'x','y','width','height'}do
   local value=get(label,key)
   assert(type(value)=='number' and value==value and math.abs(value)<math.huge,'blank label has invalid '..key)
  end
 end
 if time>=2 and time<=6.5 then
  for name,c in pairs(nested)do
   local spec=byName[name]
   assert(get(c.parts.label,'text')==(time>=2.95 and spec.active or spec.idle),name..' nested sequence lost its local clock')
  end
 end
 for _,case in ipairs(boundaries)do if frame>=case.first and frame<=case.last then
  local active=frame>=case.click_frame;local spec=byName[case.name]
  assert(get(case.control.parts.label,'text')==(active and spec.active or spec.idle),
   case.name..' missed its exact decimal boundary at global frame '..frame..' (click frame '..case.click_frame..')')
  assert(get(case.control.parts.background,'fill')==(active and '#ffe5e5e5' or idleColor(case.name)),
   'color missed its exact decimal click boundary')
 end end
 for _,case in ipairs(reactive)do if frame>=case.first and frame<=case.last then
  local c=case.control;local localTime=(frame-case.first)/60;local active=frame-case.first>=72
  local label=active and (localTime<2 and 'Done' or 'Done again') or (localTime<.5 and 'Ready' or 'Ready now')
  local fill=active and (localTime<2 and '#ffabcdef' or '#fffedcba') or (localTime<.5 and '#ff123456' or '#ff234567')
  local color=active and (localTime<2 and '#ff222222' or '#ff333333') or (localTime<.5 and '#ffeeeeee' or '#ffdddddd')
  assert(get(c.parts.label,'text')==label,case.name..' reactive label lost its parent clock')
  assert(get(c.parts.background,'fill')==fill,case.name..' reactive background lost its parent clock')
  assert(get(c.parts.label,'color')==color,case.name..' reactive text color lost its parent clock')
  assert(get(c.root,'layer-id')==(localTime<.5 and 'ready' or 'updated'),'reactive name did not update')
  near(get(c.root,'x'),10000+localTime*2);near(get(c.root,'opacity'),localTime<2 and .7 or .6)
  assert(get(c.parts.cursor_body,'fill')==(localTime<1 and '#fffefefe' or '#ffababab'),'reactive cursor color did not update')
  assert(get(c.parts.cursor_body,'stroke')==(localTime<1 and '#ff010101' or '#ff121212'),'reactive cursor outline did not update')
  if localTime<1 then near(get(c.parts.cursor,'opacity'),0)end
  if frame-case.first==72 then near(get(c.parts.cursor,'opacity'),1)end
 end end
 return tree
end
return demo
