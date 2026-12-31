local M,C=Layercake,Layercake.components
local names={'subscriber_alert','donation_alert','raid_alert','stream_goal','pinned_comment'}
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b)assert(math.abs(a-b)<.00001,tostring(a)..' differs from '..tostring(b))end
local callbacks=0
local sub,donation,raid,goal,pin,nested
local progress
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 progress=M.state.derived(function(ctx)return math.min(1,ctx.time/5)end)
 for _,name in ipairs(names)do
  assert(type(C[name])=='function','missing creator/live builder: '..name)
  local c=C[name](scene,{});c.root:set{x=10000}
  assert(c.root.type=='Group' and c.parts.content.type=='Clip' and c.add==c.root.add)
  local before=#scene.children
  for _,bad in ipairs{{width=0},{height=0},{font_size=7},{font_family=false},{accent='invalid'},{progress=2}}do
   assert(not pcall(function()C[name](scene,bad)end),name..' accepted invalid setup')
   assert(#scene.children==before,'invalid setup allocated native nodes')
   assert(not pcall(function()c:set_state(bad)end),name..' accepted invalid patch')
  end
 end
 local function avatar(n,w,h)
  callbacks=callbacks+1;assert(n.add.charts and n.add.diagrams,'callback requires bound add')
  n:rectangle{x=-20,y=-20,width=w+40,height=h+40,fill='#557888'}
  nested=n.add:number_display{width=w,height=h,font_size=12,value=M.state.derived(function(ctx)return ctx.time end)}
 end
 sub=C.subscriber_alert(scene,{x=1000,supporter='Ana Petrović',months=12,tier='Studio member',avatar=avatar,progress=progress})
 assert(sub.parts.avatar.root.type=='Clip');assert(get(sub.parts.membership,'text')=='Studio member' and get(sub.parts.months,'text')=='12 months')
 donation=C.donation_alert(scene,{x=2000,donor='Jo',amount=1234.5,currency='EUR',decimals=2,message='Keep making useful things.',progress=progress})
 assert(get(donation.parts.amount,'text')=='EUR 1,234.50','currency must retain exact authored decimals')
 donation:set_state{amount=0,decimals=0};assert(get(donation.parts.amount,'text')=='EUR 0')
 donation:set_state{amount=5.2,decimals=1};assert(get(donation.parts.amount,'text')=='EUR 5.2')
 donation:set_state{amount=.29,decimals=2};assert(get(donation.parts.amount,'text')=='EUR 0.29')
 donation:set_state{amount=1234.5,decimals=2}
 raid=C.raid_alert(scene,{x=3000,creator='@mira',viewers=1204,avatar=avatar,progress=progress})
 assert(get(raid.parts.viewers,'text')=='1,204 viewers arriving')
 goal=C.stream_goal(scene,{x=4000,current=0,target=100,milestones={{id='half',value=50,label='Halfway'},{id='done',value=100,label='Funded'}},progress=progress})
 assert(get(goal.parts.readout,'text')=='0 / 100');near(get(goal.parts.fill,'width'),0)
 goal:set_state{current=125,progress=1};assert(get(goal.parts.status,'text')=='Goal complete');assert(get(goal.parts.fill,'width')<=goal.layout.width)
 goal:set_state{current=75,progress=progress}
 local close=C.stream_goal(scene,{x=9000,target=100,milestones={{id='half',value=50,label='Halfway there'},{id='next',value=51,label='One more supporter'}}})
 local left,right=close.parts.milestones.half,close.parts.milestones.next
 assert(get(left.label,'x')+get(left.label,'width')<=get(right.label,'x'),'nearby milestone labels overlap')
 near(get(left.root,'x'),24+(close.layout.width-48)*.5-4)
 near(get(right.root,'x'),24+(close.layout.width-48)*.51-4)
 assert(left.leader and right.leader,'milestone footer labels need leaders to their true values')
 for _,m in ipairs{left,right}do
  local startX,startY,endX,endY=get(m.leader,'data'):match('^M (%S+) (%S+) L (%S+) (%S+)$')
  near(tonumber(startX),get(m.root,'x')+4)
  near(tonumber(endX),get(m.label,'x')+get(m.label,'width')/2)
  assert(tonumber(startY)<tonumber(endY) and tonumber(endY)<get(m.label,'y'),'milestone leader must connect the marker to its footer cell')
 end
 local previousLeader=get(left.leader,'data')
 close:set_state{milestones={{id='half',value=25,label='Quarter'},{id='next',value=26,label='Next'}}}
 assert(get(left.leader,'data')~=previousLeader,'milestone leader did not follow changed value')
 pin=C.pinned_comment(scene,{x=5000,pin_id='highlight',author='Mira',message='A single thought worth keeping visible.',reactions=0,avatar=avatar,progress=progress})
 assert(get(pin.parts.reactions,'text')=='0 reactions');assert(get(pin.parts.pin_label,'text')=='PINNED · highlight')
 local function inkCenter(label)
  local shape=M.text.shapes(get(label,'text'),{font_size=get(label,'font_size'),
   font_family=get(label,'font_family'),font_weight=get(label,'font_weight')})
  return get(label,'y')+shape.ink_bounds.y+shape.ascent-shape.line_ascent+shape.ink_bounds.height/2
 end
 for _,size in ipairs{{300,180,16},{640,320,22},{720,520,36}}do
  local example=C.pinned_comment(scene,{x=10000,width=size[1],height=size[2],font_size=size[3],
   pin_id='日本語 café',reactions=120034})
  local p=example.parts
  local pinGroup
  for _,child in ipairs(p.body.children)do
   if child.children and child.children[1]==p.pin_icon then pinGroup=child end
  end
  assert(pinGroup,'pinned icon has no retained group')
  local pinBounds=M._path_from_svg(get(p.pin_icon,'data')):bounds()
  local heartBounds=M._path_from_svg(get(p.reaction,'data')):bounds()
  near(get(pinGroup,'y')+(pinBounds.y+pinBounds.height/2)*19/24,inkCenter(p.pin_label))
  near(get(p.reaction,'y')+heartBounds.y+heartBounds.height/2,inkCenter(p.reactions))
  example:set_state{reactions=0,liked=true,progress=.5}
  near(get(p.reaction,'y')+heartBounds.y+heartBounds.height/2,inkCenter(p.reactions))
  assert(get(p.reactions,'text')=='0 reactions')
 end
 local themed_pin=C.pinned_comment(scene,{x=9000,border_color='#ff0000'})
 assert(themed_pin.parts.divider and get(themed_pin.parts.divider,'stroke')=='#ffff0000','pinned divider ignored initial border color')
 themed_pin:set_state{border_color='#0000ff'}
 assert(get(themed_pin.parts.divider,'stroke')=='#ff0000ff','pinned divider ignored updated border color')
 local before=#scene.children
 for _,spec in ipairs{{'donation_alert',{amount=2.345}},{'donation_alert',{amount=999999999.000001}},{'donation_alert',{amount=-1}},{'donation_alert',{amount=math.huge}},{'donation_alert',{amount='25'}},{'donation_alert',{amount=1e12}},{'donation_alert',{currency=''}},{'donation_alert',{decimals=3}},
  {'stream_goal',{target=0}},{'raid_alert',{viewers=-1}},{'subscriber_alert',{months=1.5}},{'pinned_comment',{pin_id=''}}}do
  assert(not pcall(function()C[spec[1]](scene,spec[2])end),'invalid content setup accepted');assert(#scene.children==before,'bad content allocated')
 end
 for _,spec in ipairs{{sub,{avatar=function()end}},{pin,{pin_id='other'}},{goal,{milestones={{id='different',value=50}}}},
  {goal,{target=0,label='MUST ROLL BACK'}},{donation,{amount=1.234,message='MUST ROLL BACK'}},{raid,{viewers=1e16,creator='MUST ROLL BACK'}}}do
  assert(not pcall(function()spec[1]:set_state(spec[2])end),'invalid patch accepted')
 end
 assert(get(donation.parts.message,'text')=='Keep making useful things.','failed patch changed content')
 assert(get(goal.parts.label,'text')~='MUST ROLL BACK','failed patch changed goal')
 local records={{id='one',value=25,label='First'}};local immutable=C.stream_goal(scene,{x=9000,milestones=records})
 records[1].id='mutated';records[1].value=-100;immutable:set_state{current=40};assert(immutable.parts.milestones.one)
 local opts={x=9000,pin_id='fixed',avatar=avatar};local copied=C.pinned_comment(scene,opts);opts.avatar=function()error('mutation escaped')end;opts.pin_id='changed';copied:set_state{reactions=3}
 assert(not pcall(function()copied:set_state{pin_id='changed'}end))
 local empty=C.stream_goal(scene,{x=9000,current=0,milestones={}});assert(next(empty.parts.milestones)==nil)
 local zero=C.raid_alert(scene,{x=9000,creator='',viewers=0,message=''});assert(get(zero.parts.viewers,'text')=='0 viewers arriving')
 local zero_sub=C.subscriber_alert(scene,{x=9000,supporter='',months=0,message=''});assert(get(zero_sub.parts.months,'text')=='0 months')
 local unicode_money=C.donation_alert(scene,{x=9000,donor='',message='',amount=0,currency='€'});assert(get(unicode_money.parts.amount,'text')=='€ 0.00')
 local empty_pin=C.pinned_comment(scene,{x=9000,author='',message='',reactions=0});assert(get(empty_pin.parts.message,'text')=='')
 local long=string.rep('日本語 Кириллица café ',30)
 for _,name in ipairs(names)do local c=C[name](scene,{x=9000,supporter=long,tier=long,donor=long,creator=long,author=long,label=long,message=long});assert(c.parts.content)end
 before=#scene.children
 assert(not pcall(function()C.donation_alert(scene,{width=300,height=180,font_size=128,currency=string.rep('W',40),amount=999999999})end),'unreadable exact currency accepted')
 assert(#scene.children==before,'exact readout failure allocated')
 assert(callbacks==4,'callbacks must run once')
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition);local value=math.min(1,frame/150)
 assert(callbacks==4,'callback reran while seeking')
 for _,c in ipairs{sub,donation,raid,pin}do near(get(c.parts.body,'opacity'),value)end
 near(get(goal.parts.fill,'width'),(goal.layout.width-48)*.75*value)
 near(get(sub.parts.celebration,'opacity'),math.sin(math.pi*value)*.65)
 assert(sub.parts.avatar.root and goal.parts.milestones.half.root,'retained topology missing')
 return tree
end
return demo
