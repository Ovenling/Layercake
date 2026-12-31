local M,C=Layercake,Layercake.components
local function near(a,b) return math.abs(a-b)<1e-7 end
local demo=M.composition{width=640,height=360,fps=30,duration_in_frames=240,setup=function(scene)
 assert(type(C.split_flap_board)=='function','missing native split_flap_board component')
 assert(type(C.exploded_view)=='function','missing native exploded_view component')
 local board=C.split_flap_board(scene,{x=30,y=30,width=360,height=100,columns=4,from='AZ09',to='B1XY',duration=1,stagger=.1,progress=0,caption='DEPARTURES'})
 local cell=board.parts.cells[1]
 assert(cell.upper:_property_value('data'):length()>0 and cell.lower:_property_value('data'):length()>0,'flaps need separate native new upper and old lower glyphs')
 assert(cell.front:_property_value('opacity')==1 and cell.back:_property_value('opacity')==0,'initial outgoing top must cover the new top')
 local original=cell.front_glyph:_property_value('data'):length()
 board:set_state{progress=.25}
 assert(cell.front:_property_value('opacity')==1 and cell.back:_property_value('opacity')==0,'first half flips the outgoing upper flap')
 assert(cell.front_glyph:_property_value('data'):length()<original,'native upper glyph geometry must project around the hinge')
 board:set_state{progress=.5}
 assert(cell.front:_property_value('opacity')==0 and cell.back:_property_value('opacity')==1,'second half reveals the incoming lower flap')
 board:set_state{progress=1}
 assert(cell.upper~=cell.lower,'upper and lower flaps must remain independently editable')
 assert(cell.back:_property_value('opacity')==1,'complete flip needs its incoming lower surface')
 local endPath=cell.back_glyph:_property_value('data'):length()
 board:set_state{progress=0};board:set_state{progress=1}
 assert(near(cell.back_glyph:_property_value('data'):length(),endPath),'reverse updates retain native paths')
 for _,patch in ipairs{{duration=-1},{duration=0/0},{stagger=-1},{width=361},{columns=5},{to='TOO LONG'}} do
  assert(not pcall(function() board:set_state(patch) end),'invalid board patch must fail')
  assert(cell.back:_property_value('opacity')==1,'failed board patch must roll back')
 end
 assert(not pcall(function() C.split_flap_board(scene,{columns=2.5}) end))
 local beforeInvalid=#scene.children
 assert(not pcall(function() C.split_flap_board(scene,{duration=0}) end))
 assert(#scene.children==beforeInvalid,'invalid board construction must not leave stray scene nodes')
 local unicode=C.split_flap_board(scene,{x=900,columns=3,from='ÅЖ9',to='Ωß7',progress=1})
 assert(unicode.parts.cells[2].lower:_property_value('data'):length()>0,'cells split Unicode at codepoints')
 local called=0
 local authored={{id='shell',width=100,height=60,assembled={x=100,y=80},exploded={x=40,y=30,rotation=-12},label='Shell',label_x=220,label_y=20,content=function(n)
  called=called+1;n:rectangle{width=100,height=60,radius=15,fill='#415a77'} end},
 {id='board',width=80,height=40,assembled={x=110,y=90},exploded={x=100,y=160},label='Logic board',label_x=220,label_y=170}}
 local exploded=C.exploded_view(scene,{x=30,y=160,width=360,height=190,parts=authored,progress=0,caption='AUDIO CORE'})
 local shell=exploded.parts.by_id.shell
 assert(called==1,'authored part callback runs once during construction')
 assert(near(shell.root:_property_value('x'),100) and near(shell.root:_property_value('y'),80),'assembled pose must be exact')
 exploded:set_state{progress=.5}
 assert(near(shell.root:_property_value('x'),70) and near(shell.root:_property_value('y'),55) and near(shell.root:_property_value('rotation'),-6),'part poses interpolate at midpoint')
 assert(shell.leader:_property_value('data'):match('M 120 85 '),'leader starts at moving part center')
 exploded:set_state{progress=1}
 assert(near(shell.root:_property_value('x'),40) and near(shell.root:_property_value('y'),30),'exploded pose must be exact')
 assert(shell.label:_property_value('x')==220,'labels stay stationary while parts separate')
 exploded:set_state{progress=0}
 assert(near(shell.root:_property_value('x'),100),'parts reassemble')
 for _,patch in ipairs{{progress=0/0},{width=400},{parts={{id='changed',width=100,height=60}}},{parts={[2]=authored[2]}}} do
  assert(not pcall(function() exploded:set_state(patch) end),'invalid exploded patch must fail')
  assert(near(shell.root:_property_value('x'),100),'failed exploded patch must roll back')
 end
 for _,p in ipairs{{{id='same'},{id='same'}},{{id=''}},{{id=0/0}},{[2]={id='a'}}} do
  assert(not pcall(function() C.exploded_view(scene,{parts=p}) end),'malformed part IDs/arrays must fail')
 end
 local animated=C.split_flap_board(scene,{x=400,y=35,width=210,height=95,columns=3,from='A09',to='Z12',start=1,duration=1,stagger=.2})
 for i,p in ipairs(animated.parts.cells) do
  p.front:set{name='flap-front-'..i};p.back:set{name='flap-back-'..i}
  p.front_glyph:set{name='flap-front-glyph-'..i};p.back_glyph:set{name='flap-back-glyph-'..i}
 end
 local anim=C.exploded_view(scene,{x=400,y=170,width=230,height=180,parts=authored,progress=M.state.derived(function(ctx) return math.max(0,math.min(1,(ctx.time-1)/2)) end)})
 anim.parts.by_id.shell.root:set{name='exploded-shell'};anim.parts.by_id.shell.leader:set{name='exploded-leader'}
end}

local render=demo.render
local function find(node,name)
 if node.props and node.props['layer-id']==name then return node end
 for _,child in ipairs(node.children or {}) do local found=find(child,name);if found then return found end end
end
function demo.render(frame,inputs,format)
 local tree=render(frame,inputs,format)
 local time=frame/(format.fps or 30)
 for i=1,3 do
  local progress=math.max(0,math.min(1,time-1-(i-1)*.2))
  local front=find(tree,'flap-front-'..i).props
  local back=find(tree,'flap-back-'..i).props
  assert(front.opacity==(progress<.5 and 1 or 0),'outgoing upper flap visibility must follow absolute cell time')
  assert(back.opacity==(progress>=.5 and 1 or 0),'incoming lower flap visibility must follow absolute cell time')
 end
 local progress=math.max(0,math.min(1,(time-1)/2))
 local shell=find(tree,'exploded-shell').props
 assert(near(shell.x,100-60*progress) and near(shell.y,80-50*progress),'exploded geometry must interpolate and reassemble on reverse seek')
 assert(near(shell.rotation,-12*progress),'part rotation must sample absolute progress')
 assert(shell['anchor-x']==50 and shell['anchor-y']==30,'part rotation must pivot at its center')
 local leader=find(tree,'exploded-leader').props
 local x,y=leader.data:match('^M (%S+) (%S+)')
 assert(math.abs(tonumber(x)-(shell.x+50))<.001 and math.abs(tonumber(y)-(shell.y+30))<.001,'leader must attach to moving center')
 return tree
end
return demo
