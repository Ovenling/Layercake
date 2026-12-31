local M,C=Layercake --[[@as Layercake.FixtureApi]],Layercake.components
local names={'burst_callout','speech_balloon','isometric_blocks'}
local min={burst_callout={180,180},speech_balloon={240,180},isometric_blocks={320,260}}
local props={}
local balloon,iso,retainedRoot
local customBalloon,autoBalloon,normalBalloon,callbackCanvas,toggleBalloon
local sides={'top','right','bottom','left'}
local balloonCalls=0
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b,k)assert(math.abs(a-b)<.001,k..': '..tostring(a)..' / '..tostring(b))end
local function bounds(n)return M._path_from_svg(get(n,'data')):bounds()end
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 local progress=M.state.derived(function(ctx)return math.max(0,math.min(1,ctx.time/3))end)
 for _,name in ipairs(names)do
  assert(type(C[name])=='function','missing graphic element: '..name)
  C[name](scene,{x=8000})
  C[name](scene,{x=16000,width=min[name][1],height=min[name][2]})
  C[name](scene,{x=24000,width=4096,height=4096})
  props[name]=C[name](scene,{x=1000,width=600,height=340,progress=progress})
  local before=#scene.children
  for _,bad in ipairs{{width=1},{height=math.huge},{progress=0/0},{progress=2},{color='invalid color'},
   {font_size=8.5},{font_family=9},{title=string.char(255)}}do
   assert(not pcall(function()C[name](scene,bad)end),name..' accepted invalid construction')
   assert(#scene.children==before,name..' invalid construction allocated nodes')
  end
  for _,patch in ipairs{{width=601},{height=341},{font_size=30},{progress=-1},{color='invalid color'}}do
   assert(not pcall(function()props[name]:set_state(patch)end),name..' accepted invalid patch')
  end
 end
 props.burst_callout=C.burst_callout(scene,{x=1000,width=600,height=340,spikes=8,inner_ratio=.70,rotation=30,value='25%',progress=progress})
 balloon=C.speech_balloon(scene,{x=1000,width=400,height=240,radius=0,tail_width=.2,tail_length=.2,tail_position=.5,text='',fill='#80335d68'})
 customBalloon=C.speech_balloon(scene,{x=1000,tail_side=M.state.derived(function(ctx)return sides[math.floor(ctx.time)%4+1]end),content=function(slot,w,h)
  callbackCanvas={w,h}
  balloonCalls=balloonCalls+1;assert(slot.add.charts and slot.add.diagrams,'balloon callback namespaces missing')
  slot:rectangle{x=-10,y=-10,width=w+20,height=h+20,fill='#a2bfdf'}
 end})
 assert(customBalloon.parts.slot.root.type=='Clip' and balloonCalls==1,'balloon content is not clipped and retained')
 assert(not pcall(function()customBalloon:set_state{content=function()end}end),'balloon content callback changed')
 iso=C.isometric_blocks(scene,{x=20,y=10,width=600,height=340,rows=2,columns=2,progress=progress,
  blocks={{id='back',row=1,column=1,height=1,label='A'},{id='right',row=1,column=2,height=.5,label='B'},
   {id='left',row=2,column=1,height=.25,label='C'},{id='front',row=2,column=2,height=0,label='D'}}})
 retainedRoot=iso.parts.blocks.back.root
 assert(table.concat(iso.layout.draw_order,',')=='back,left,right,front','isometric painter order does not follow floor depth')
 local painted={};for _,node in ipairs(iso.parts.content.children)do for id,part in pairs(iso.parts.blocks)do if part.root==node then painted[#painted+1]=id end end end
 assert(table.concat(painted,',')=='back,left,right,front','native children do not match isometric painter order')
 assert(get(balloon.parts.face,'fill')=='#80335d68','transparent balloon color was changed')
 local shape=M._path_from_svg(get(balloon.parts.face,'data'))
 assert(shape:contains_rect(40,40,300,100),'balloon body is missing')
 assert(shape:contains_rect(198,190,4,4),'balloon tail is missing')
 assert(not shape:contains_rect(30,190,4,4),'balloon tail fills the whole reserved row')
 local _,subpaths=get(balloon.parts.face,'data'):gsub('M','');assert(subpaths==1,'balloon body and tail must form one continuous silhouette')
 local before=#scene.children
 local invalid={
  burst_callout={{spikes=5},{spikes=8.5},{inner_ratio=0},{rotation=math.huge},{value=string.char(255)}},
  speech_balloon={{tail_side='center'},{tail_position=1.1},{tail_width=0},{radius=.9},{content=4},{auto_font_size='yes'}},
  isometric_blocks={{rows=0},{columns=5},{blocks=false},{blocks={{id='x',row=1,column=1,height=2}}},
   {blocks={{id='x',row=1,column=1},{id='y',row=1,column=1}}},{selected='missing'}},
 }
 for name,cases in pairs(invalid)do for _,bad in ipairs(cases)do
  assert(not pcall(function()C[name](scene,bad)end),name..' accepted invalid domain options')
  assert(#scene.children==before,name..' invalid domain options allocated nodes')
  assert(not pcall(function()props[name]:set_state(bad)end),name..' invalid domain patch was accepted')
 end end
 for name,patch in pairs{burst_callout={spikes=13},speech_balloon={radius=.2},isometric_blocks={rows=4}}do
  assert(not pcall(function()props[name]:set_state(patch)end),name..' topology changed')
 end

 local normal=C.speech_balloon(scene,{x=1000,width=600,height=340,text='Hello'})
 normalBalloon=C.speech_balloon(scene,{x=1000,width=600,height=340,text='Hello',auto_font_size=false})
 near(get(normal.parts.text,'font_size'),get(normalBalloon.parts.text,'font_size'),'auto font sizing must default off')
 autoBalloon=C.speech_balloon(scene,{x=1000,width=600,height=340,text='Hello',auto_font_size=true,
  tail_side=M.state.derived(function(ctx)return sides[math.floor(ctx.time)%4+1]end)})
 toggleBalloon=C.speech_balloon(scene,{x=1000,width=600,height=340,text='Hello',auto_font_size=M.state.derived(function(ctx)return math.floor(ctx.time)%2==0 end)})
 assert(get(autoBalloon.parts.text,'font_size')>get(normalBalloon.parts.text,'font_size'),'auto sizing does not fill available body')
 for _,side in ipairs(sides)do
  local c=C.speech_balloon(scene,{x=1000,width=600,height=340,tail_side=side,text='A wrapped thought worth sharing.',auto_font_size=true})
  local label=c.parts.text
  local measured=M.text.measure_text(get(label,'text'),{width=get(label,'width'),font_size=get(label,'font_size'),font_family=get(label,'font_family'),font_weight=600,wrap='none',line_height=get(label,'line_height')})
  assert(measured.width<=get(label,'width')+.001 and measured.height<=get(label,'height')+.001,'auto-sized text overflows '..side)
  local bigger=M.text.measure_text('A wrapped thought worth sharing.',{width=get(label,'width'),font_size=get(label,'font_size')+1,font_family=get(label,'font_family'),font_weight=600,wrap='word'})
  assert(bigger.width>get(label,'width') or bigger.height>get(label,'height'),'automatic font is smaller than the largest fitting size')
  local shape=M._path_from_svg(get(c.parts.face,'data'));local b=shape:bounds()
  near(b.x,36,'balloon full width starts at fixed inset');near(b.y,27.2,'balloon full height starts at fixed inset')
  near(b.width,528,'balloon tail/body union width');near(b.height,285.6,'balloon tail/body union height')
 end
 local old=get(autoBalloon.parts.text,'text');local oldShape=get(autoBalloon.parts.face,'data')
 assert(not pcall(function()autoBalloon:set_state{tail_side='left',auto_font_size='yes',text='changed'}end),'invalid auto sizing patch accepted')
 assert(get(autoBalloon.parts.text,'text')==old and get(autoBalloon.parts.face,'data')==oldShape,'invalid patch partially changed balloon')
 local allocation=#scene.children
 assert(not pcall(function()C.speech_balloon(scene,{auto_font_size=true,text=string.rep('word ',13000)})end),'unreadable autofit accepted')
 assert(#scene.children==allocation,'unreadable autofit allocated native nodes')
 local blocks={{id='one',row=1,column=1,height=.5}}
 local retained=C.isometric_blocks(scene,{x=1000,rows=2,columns=2,blocks=blocks})
 blocks[1].row=2
 assert(not pcall(function()retained:set_state{blocks=blocks}end),'caller mutation changed fixed grid positions')
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition);local p=math.max(0,math.min(1,frame/90))
 assert(balloonCalls==1,'balloon callback ran during playback')
 local automatic=math.floor(frame/30)%2==0
 local toggleFont=get(toggleBalloon.parts.text,'font_size');local normalFont=get(normalBalloon.parts.text,'font_size')
 assert(automatic and toggleFont>normalFont or not automatic and toggleFont==normalFont,'reactive auto sizing toggle did not update retained text')
 assert(automatic and get(toggleBalloon.parts.text,'line_height')>0 or not automatic and get(toggleBalloon.parts.text,'line_height')==0,'auto sizing toggle retained stale line height')
 near(get(props.burst_callout.parts.burst,'rotation'),30,'burst authored rotation')
 assert(get(props.burst_callout.parts.value,'text')=='25%','burst value changed')
 local _,segments=get(props.burst_callout.parts.face,'data'):gsub('L','');assert(segments==15,'eight spikes must have sixteen vertices')

 local clip,content=customBalloon.parts.slot.root,customBalloon.parts.slot.content
 local scale=get(content,'scale');local cw,ch=callbackCanvas[1]*scale,callbackCanvas[2]*scale
 near(get(content,'width'),callbackCanvas[1],'callback logical width stays fixed')
 near(get(content,'height'),callbackCanvas[2],'callback logical height stays fixed')
 assert(get(content,'x')>=-.001 and get(content,'y')>=-.001 and get(content,'x')+cw<=get(clip,'width')+.001 and get(content,'y')+ch<=get(clip,'height')+.001,'callback content leaves current body slot')
 local label=autoBalloon.parts.text
 local m=M.text.measure_text(get(label,'text'),{width=get(label,'width'),font_size=get(label,'font_size'),font_family=get(label,'font_family'),font_weight=600,wrap='none',line_height=get(label,'line_height')})
 assert(m.width<=get(label,'width')+.001 and m.height<=get(label,'height')+.001,'animated auto text overflow')
 -- 2×2 floor: unit=min(504/4,221/4.5)=49.111..., rise=2.5*unit.
 local unit=221/4.5;local oy=340*.23+unit*3;local ty=unit*.5
 local top=bounds(iso.parts.blocks.back.top);near(top.y,oy-unit*2.5*p-ty,'isometric height projection')
 near(top.width,unit*2,'isometric diamond width');near(top.height,unit,'isometric diamond height')
 near(bounds(iso.parts.blocks.back.left).height,unit*2.5*p+ty,'isometric vertical side extent')
 near(bounds(iso.parts.blocks.front.top).y,oy+unit-ty,'zero-height block must remain on grid plane')
 assert(iso.parts.blocks.back.root==retainedRoot,'isometric native handle changed')
 return tree
end
return demo
