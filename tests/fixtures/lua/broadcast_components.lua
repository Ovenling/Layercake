-- Social media hosts real retained components, never implicit illustration.
local M,C=Layercake,Layercake.components
local calls=0
local post,empty,plain,image,number,chart,added
local function prop(n,k) return n:_property_value(k) end
local function near(a,b,message) assert(math.abs(a-b)<.001,message) end
local demo=M.composition{width=640,height=420,fps=30,duration_in_frames=240,setup=function(scene)
 local progress=M.state.derived(function(ctx)return math.min(1,ctx.time/2)end)
 empty=C.social_post(scene,{x=1000,width=360,height=400})
 assert(empty.parts.media and #empty.parts.media.content.children==0,'default media slot must be empty instead of painting an unasked landscape')
 local host=empty.parts.media.content
 assert(host.add and host.add.charts and host.add.diagrams,'media content must expose all native component namespaces')
 added=host.add:number_display{width=160,height=48,value=progress*100,font_size=28}
 assert(added.root.type=='Group','exposed media handle did not construct a component')
 post=C.social_post(scene,{x=20,y=10,width=360,height=400,font_size=16,media_height=160,
  author='Ada Rivera',handle='@ada',body=string.rep('Retained components share the native media slot. ',8),body_scroll=progress,likes=progress*100,
  media={id='dashboard',content=function(slot,w,h)
   calls=calls+1
   assert(slot.add and slot.add.charts and slot.add.diagrams,'callback slot lost constructor namespaces')
   slot:rectangle{x=-50,y=-50,width=w+100,height=h+100,fill='#204666',name='social-overflow-art'}
   number=slot.add:number_display{x=10,y=12,width=110,height=40,font_size=28,value=progress*100}
   chart=slot.add.charts:bar_chart{x=132,y=10,width=w-142,height=h-20,min=0,max=100,padding=12,labels=false,values={{id='score',value=progress*100}}}
  end}})
 number.parts.value:set{name='social-nested-number'};chart.parts.bars[1]:set{name='social-nested-bar'}
 post.parts.media.root:set{name='social-media-clip'};post.parts.body:set{name='social-body'};post.parts.stats:set{name='social-stats'}
 plain=C.social_post(scene,{x=1500,width=240,height=280,media=false})
 assert(plain.parts.media==nil,'media=false must omit its slot')
 image=C.social_post(scene,{x=1900,width=360,height=400,media={id='image',src='../presentation/wide.png',fit='contain'}})
 assert(image.parts.media.image.type=='Image','social image source was not retained')
 assert(calls==1,'social callback must run exactly once in setup')
 for _,patch in ipairs{{width=361},{body_scroll=1.1},{likes=-1},{media=false},{media={id='unknown'}},{media={id='dashboard',content=function()end}}} do
  assert(not pcall(function()post:set_state(patch)end),'invalid social patch accepted')
 end
 local before=#scene.children
 for _,options in ipairs{{width=-1},{width=240,height=280,media_height=200},{media={src='https://example.invalid/remote.png'}},{media={content=4}}} do
  assert(not pcall(function()C.social_post(scene,options)end),'invalid social construction accepted')
  assert(#scene.children==before,'invalid social construction left a root')
 end
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition);local time=frame/composition.fps;local progress=math.min(1,time/2)
 near(prop(chart.parts.bars[1],'height'),116*progress,'nested chart did not sample the media timeline')
 if time==1 then assert(prop(number.parts.value,'text')=='50','nested number midpoint is wrong') end
 if time>=2 then assert(prop(number.parts.value,'text')=='100','nested number endpoint is wrong') end
 assert(prop(post.parts.body,'text'):find('\n'),'social body did not wrap')
 local overflow=prop(post.parts.body,'height')-prop(post.parts.body_clip,'height')
 assert(overflow>0,'long social body was truncated')
 near(prop(post.parts.body,'y'),-overflow*progress,'social body scroll lost its reading clip')
 assert(prop(post.parts.media.root,'width')==320 and prop(post.parts.media.root,'height')==160,'nested media lost its clipping dimensions')
 assert(prop(post.parts.media.root,'y')+160<=354,'social media overlaps footer')
 assert(type(post.parts.media.content.add.number_display)=='function' and type(post.parts.media.content.add.charts.bar_chart)=='function','retained media constructor handle is missing')
 assert(calls==1,'nested media callback reran during playback')
 return tree
end
return demo
