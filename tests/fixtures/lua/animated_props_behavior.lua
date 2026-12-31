local M,C=Layercake,Layercake.components
local names={'poker_chip_stacks','balloon_cluster','megaphone'}
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b,label)assert(type(a)=='number' and type(b)=='number' and math.abs(a-b)<1e-5,(label or 'pose differs')..': '..tostring(a)..' / '..tostring(b))end
local function reject(scene,fn)
 local count=#scene.children;assert(not pcall(fn),'invalid animated prop accepted');assert(#scene.children==count,'invalid construction changed scene children')
end
local live,refs,nested,saved={},{},{},{}
local function nodes(root)local count=1;for _,n in ipairs(root.children)do count=count+nodes(n)end;return count end
local topology={}
local function pose(name,c)
 local p=c.parts
 if name=='poker_chip_stacks'then return{get(p.chips[1].root,'x'),get(p.chips[1].root,'y')}
 elseif name=='balloon_cluster'then return{get(p.balloons[2].body,'opacity'),get(p.balloons[2].root,'scale_x'),get(p.balloons[2].string,'opacity')}
 else return{get(p.body,'rotation'),get(p.messages[1],'opacity'),get(p.waves[1],'opacity')}end
end
local function equal(a,b)for i,v in ipairs(a)do if type(v)=='number'then near(v,b[i])else assert(v==b[i],'text differs')end end end
local demo=M.composition{width=704,height=464,fps=60,duration_in_frames=480,inputs={component=M.inputs.enum{choices=names,default='poker_chip_stacks'}},setup=function(scene,inputs)
 names={inputs.component}
 for _,name in ipairs(names)do
  assert(type(C[name])=='function','missing animated prop: '..name)
  for _,duration in ipairs{.001,.1}do
   local c=C[name](scene,{x=10000,duration=duration});assert(c.root and c.layout,'short duration defaults invalid: '..name)
  end
 end
 -- Invalid construction and bad patch must neither attach nodes nor alter a valid pose.
 for _,name in ipairs(names)do
  for _,bad in ipairs{{width=239},{height=199},{duration=0},{progress=1.1},{opacity=0/0},{unknown=true},{font_size=7}}do
   reject(scene,function()C[name](scene,bad)end)
  end
  local c=C[name](scene,{x=10000,progress=.4});local before=pose(name,c)
  reject(scene,function()c:set_state{progress=.9,opacity=math.huge}end);equal(before,pose(name,c))
  reject(scene,function()c:set_state{width=800}end);equal(before,pose(name,c))
  c:set_state{progress=0};c:set_state{progress=1};c:set_state{progress=.4};equal(before,pose(name,c))
  live[name]=C[name](scene,{x=10000,at=.5,duration=6})
  c:set_state{progress=M.state.derived(function(ctx)return math.max(0,math.min(1,(ctx.time-.5)/6))end)};refs[name]=c
 end
 scene:sequence{start=1,duration=7,setup=function(stage)
  for _,name in ipairs(names)do nested[name]=C[name](stage,{x=10000,at=.5,duration=6})end
 end}
 if inputs.component=='poker_chip_stacks'then
 local chips=C.poker_chip_stacks(scene,{x=10000,mode='transfer',from=1,to=2,transfer_count=2,progress=1,
  stacks={{id='a',count=3,value=5,color='#f55'},{id='b',count=1,value=10,color='#5af'}}})
 assert(#chips.parts.chips==4,'chip transfer changed chip count')
 near(get(chips.parts.chips[2].root,'x'),get(chips.parts.chips[4].root,'x'),'transferred chip misses destination')
 assert(get(chips.parts.chips[2].root,'y')<get(chips.parts.chips[4].root,'y'),'transfer must land above destination')
 assert(get(chips.parts.chips[2].root,'z_index')>get(chips.parts.chips[4].root,'z_index'),'incoming chip must draw above destination')
 assert(get(chips.parts.chips[3].root,'z_index')>get(chips.parts.chips[2].root,'z_index'),'upper incoming chip must draw above lower incoming chip')
 chips:set_state{progress=0};assert(chips.parts.chips[2].id=='a:2','chip identity changed during transfer')
 reject(scene,function()C.poker_chip_stacks(scene,{mode='transfer',from=1,to=1})end)
 -- Every built-in denomination works without an explicit color; custom values,
 -- custom face text, colors and global text color remain supported.
 local denominations={1,5,10,25,50,100,500,1000,5000,10000}
 local colors={}
 for _,value in ipairs(denominations)do
  local c=C.poker_chip_stacks(scene,{x=10000,progress=1,stacks={{id='chip',count=1,value=value}}})
  local label=value>=1000 and tostring(value/1000):gsub('%.0$','')..'K' or tostring(value)
  assert(get(c.parts.chips[1].label,'text')==label,'wrong chip denomination label')
  colors[get(c.parts.chips[1].face,'fill')]=true
 end
 local colorCount=0;for _ in pairs(colors)do colorCount=colorCount+1 end;assert(colorCount==#denominations,'denomination presets must be distinguishable')
 local custom=C.poker_chip_stacks(scene,{x=10000,progress=1,text_color='#abcdef',stacks={{id='custom',count=1,value=2.5,label='VIP',color='#123456'}}})
 assert(get(custom.parts.chips[1].label,'text')=='VIP','custom chip label ignored')
 assert(get(custom.parts.chips[1].face,'fill')=='#ff123456','chip color override ignored')
 assert(get(custom.parts.chips[1].label,'color')=='#ffabcdef','chip text color override ignored')
 reject(scene,function()C.poker_chip_stacks(scene,{stacks={{id='x',count=1,value=10,label=5}}})end)
 elseif inputs.component=='balloon_cluster'then
 local balloons=C.balloon_cluster(scene,{x=10000,duration=4,inflate_duration=1,progress=.25,balloons={{id='a',color='#f77',message='A',inflate_at=0,pop_at=2}}})
 near(get(balloons.parts.balloons[1].root,'scale_x'),1,'balloon inflation endpoint')
 balloons:set_state{progress=.75};near(get(balloons.parts.balloons[1].body,'opacity'),0);near(get(balloons.parts.balloons[1].string,'opacity'),0)
 reject(scene,function()C.balloon_cluster(scene,{balloons={{id='a',pop_at=.1}}})end)
 else
 local horn=C.megaphone(scene,{x=10000,duration=4,burst_duration=1,progress=.125,messages={{id='m',at=.5,text='GO'}}})
 horn:set_state{progress=.25,shake=0}
 local label=horn.parts.messages[1];local body=horn.parts.body
 assert(get(label,'opacity')>0,'message missing')
 assert(get(label,'font_size')>36,'megaphone text is still too small')
 near(get(label,'y')+get(label,'height')/2,get(body,'y'),'text must align with the speaker')
 local rimRight=get(body,'x')+get(horn.parts.rim,'x')+get(horn.parts.rim,'width')
 assert(get(label,'x')>rimRight and get(label,'x')-rimRight<20,'message must sit beside rim')
 local rightX,rightWidth=get(label,'x'),get(label,'width');local rightBodyX=get(body,'x')
 horn:set_state{direction='left'}
 near(get(body,'scale_x'),-1,'left horn must reflect');near(get(body,'x'),horn.layout.width-rightBodyX)
 near(get(label,'x'),horn.layout.width-rightX-rightWidth,'text placement must mirror')
 assert(get(label,'text_align')=='right' and get(label,'text')=='GO','left-facing text must remain readable')
 near(get(label,'y')+get(label,'height')/2,get(body,'y'))
 reject(scene,function()horn:set_state{direction='up'}end)
 near(get(body,'scale_x'),-1,'invalid direction mutated horn')
 horn:set_state{direction='right'};near(get(body,'scale_x'),1)
 horn:set_state{progress=1};near(get(horn.parts.messages[1],'opacity'),0,'message must finish')
 reject(scene,function()horn:set_state{wave_count=2}end)
 reject(scene,function()C.megaphone(scene,{messages={{id='a',at=1,text='x'},{id='b',at=.5,text='y'}}})end) end
end}
local render=demo.render
function demo.render(frame,...)
 local result=render(frame,...)
 for _,name in ipairs(names)do
  local current=pose(name,live[name]);equal(current,pose(name,refs[name]))
  local count=nodes(live[name].root);if topology[name]then assert(count==topology[name],'sampling allocated nodes')else topology[name]=count end
  saved[name]=saved[name]or{}
  if saved[name][frame]then equal(current,saved[name][frame])else saved[name][frame]=current end
  if frame>=60 and saved[name][frame-60]then equal(pose(name,nested[name]),saved[name][frame-60])end
 end
 return result
end
return demo
