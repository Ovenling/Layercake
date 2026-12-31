local M,C=Layercake,Layercake.components
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b)assert(math.abs(a-b)<.001,tostring(a)..' is not '..tostring(b))end
local function fitted(n)
 local m=M.text.measure_text(get(n,'text'),{width=100000,font_family=get(n,'font_family'),font_size=get(n,'font_size'),font_weight=get(n,'font_weight'),wrap='none'})
 assert(m.width<=get(n,'width')+.02 and m.height<=get(n,'height')+.02,'communication text escaped its fitted bounds')
 assert(get(n,'font_size')%1==0,'native font size must be integral')
end
---@type Layercake.CallScreen?
local call
---@type Layercake.NumberDisplay?
local retained
local callbacks=0
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 assert(type(C.call_screen)=='function','missing call screen')
 local defaults=C.call_screen(scene,{});defaults.root:set{x=9000}
 assert(defaults.root.type=='Group' and defaults.parts.content.type=='Clip','default call screen must retain native content')
 for _,patch in ipairs{{width=1},{font_size=12.5},{font_family=''}, {accent='not a color'}}do
  assert(not pcall(function()defaults:set_state(patch)end),'call screen accepted invalid state')
 end
 local before=#scene.children
 for _,o in ipairs{{width=-1},{height=0},{font_size=12.5},{font_family=4},{accent='not a color'},{elapsed=math.huge},{avatar=2}}do
  assert(not pcall(function()C.call_screen(scene,o)end),'call screen accepted invalid construction')
  assert(#scene.children==before,'invalid call screen options allocated a root')
 end
 local clock=M.state.derived(function(ctx)return 61.9+ctx.time end)
 local progress=M.state.derived(function(ctx)return math.max(0,math.min(1,ctx.time/3))end)
 local function avatar(n,w,h)
  callbacks=callbacks+1;assert(n.add.charts and n.add.diagrams,'avatar callback lacks bound constructors')
  n:rectangle{x=-20,y=-20,width=w+40,height=h+40,fill='#3c6182'}
  retained=n.add:number_display{width=w,height=h,value=progress*100,font_size=18}
 end
 call=C.call_screen(scene,{x=10,y=10,width=600,height=340,name='Sam Rivera',state='active',elapsed=clock,muted=true,speaker=false,avatar=avatar})
 assert(callbacks==1,'avatar callback must run exactly once during setup')
 assert(call.parts.avatar_content.root.type=='Clip','call screen avatar must clip callback ink')
 assert(get(call.parts.timer,'text')=='01:01','authored elapsed seconds must floor, not round')
 assert(get(call.parts.mute_label,'text')=='Muted','mute control does not match authored state')
 for _,patch in ipairs{{state='dialled'},{elapsed=-1},{muted=1},{avatar=function()end},{speaker=1}}do
  assert(not pcall(function()call:set_state(patch)end),'invalid call screen patch accepted')
  assert(get(call.parts.status,'text')=='Connected','rejected call patch did not preserve state')
 end
 local opts={x=9000,width=300,height=300,name='Fixed caller'}
 local fixed=C.call_screen(scene,opts);opts.width=320
 assert(not pcall(function()fixed:set_state{width=320}end),'caller mutation bypassed fixed width')
 fixed:set_state{name='Still valid'}
 local long=string.rep('Long name ',20)..'日本語 Кириллица'
 local small=C.call_screen(scene,{x=9000,width=240,height=260,name=long,elapsed=359999,state='active'})
 fitted(small.parts.name);fitted(small.parts.timer)
 for _,bad in ipairs{'\255',string.rep('x',65537)}do
  before=#scene.children
  assert(not pcall(function()C.call_screen(scene,{name=bad})end),'native-invalid caller name accepted')
  assert(#scene.children==before,'native-invalid caller name attached a partial root')
  assert(not pcall(function()call:set_state{name=bad}end),'native-invalid caller patch accepted')
  assert(get(call.parts.name,'text')=='Sam Rivera','native-invalid caller patch did not roll back')
 end
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition)
 assert(callbacks==1,'avatar callback ran again during playback')
 local seconds=math.floor(61.9+frame/30)
 local want=('%02d:%02d'):format(math.floor(seconds/60),seconds%60)
 assert(get(assert(call).parts.timer,'text')==want,'authored call timer depends on playback history')
 near(get(assert(retained).parts.value,'text')+0,math.floor(math.max(0,math.min(1,frame/90))*100+.5))
 return tree
end
return demo
