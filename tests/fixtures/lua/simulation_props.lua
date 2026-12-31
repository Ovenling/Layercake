local M,C=Layercake,Layercake.components
local dice,repeatDice,board,repeatBoard,nestedDice,nestedBoard,route
local snapshots={}
local function get(n,k)return n:_property_value(k:gsub('_','-'))end
local function near(a,b,message)assert(math.abs(a-b)<.001,message..': '..tostring(a)..' / '..tostring(b))end
local function center(data)
 local x,y,count=0,0,0
 for px,py in data:gmatch('[ML]%s+([%d%.eE%+%-]+)%s+([%d%.eE%+%-]+)')do
  x=x+tonumber(px);y=y+tonumber(py);count=count+1
 end
 return x/count,y/count
end
local function diceSnapshot(c)
 local out={};for _,die in ipairs(c.parts.dice)do
  out[#out+1]=get(die.shadow,'x');out[#out+1]=get(die.shadow,'width')
  for _,face in ipairs(die.faces)do out[#out+1]=get(face.face,'data');out[#out+1]=get(face.face,'opacity');out[#out+1]=get(face.pips,'data')end
 end;return table.concat(out,'|')
end
local function boardSnapshot(c)
 local out={};for _,ball in ipairs(c.parts.balls)do out[#out+1]=get(ball,'x');out[#out+1]=get(ball,'y');out[#out+1]=get(ball,'opacity')end
 for _,bin in ipairs(c.parts.bins)do out[#out+1]=get(bin.count,'text')end;return table.concat(out,'|')
end
local function inspectFinalBoard(c,count)
 local occupancy={};for i=1,#c.parts.bins do occupancy[i]=0 end
 for _,ball in ipairs(c.parts.balls)do
  near(get(ball,'opacity'),1,'settled ball vanished')
  local x=get(ball,'x')+get(ball,'width')/2;local best,distance=1,math.huge
  for i,center in ipairs(c.layout.bin_centers)do if math.abs(x-center)<distance then best,distance=i,math.abs(x-center)end end
  occupancy[best]=occupancy[best]+1
 end
 local total=0;for i,bin in ipairs(c.parts.bins)do
  assert(tonumber(get(bin.count,'text'))==occupancy[i],'bin counter disagrees with actual settled ball positions')
  total=total+occupancy[i]
 end;assert(total==count,'final bins lost balls');return occupancy
end
local function inspectClearance(c,firstRow)
 for _,ball in ipairs(c.parts.balls)do
  local radius=get(ball,'width')/2;local x=get(ball,'x')+radius;local y=get(ball,'y')+radius
  for row=firstRow or 1,#c.layout.peg_positions do for _,peg in ipairs(c.layout.peg_positions[row])do
   assert((x-peg.x)^2+(y-peg.y)^2>=(c.layout.peg_radius+radius)^2-.01,'ball penetrated a peg')
  end end
 end
end
local demo=M.composition{width=960,height=540,fps=60,duration_in_frames=480,setup=function(scene)
 assert(type(C.dice_roll)=='function','missing motion prop: dice_roll')
 assert(type(C.galton_board)=='function','missing motion prop: galton_board')
 local progress=M.state.derived(function(ctx)return math.max(0,math.min(1,ctx.time/4))end)
 dice=C.dice_roll(scene,{x=20,y=20,width=460,height=240,results={1},seed=31,at=0,duration=4})
 repeatDice=C.dice_roll(scene,{x=4000,width=460,height=240,results={1},seed=31,at=0,duration=4})
 board=C.galton_board(scene,{x=500,y=20,width=440,height=500,rows=6,balls=24,seed=73,at=0,duration=4})
 repeatBoard=C.galton_board(scene,{x=4000,width=440,height=500,rows=6,balls=24,seed=73,progress=progress,duration=4})
 for _,c in ipairs{dice,board}do assert(c.root and c.parts and c.layout and c.add and c.set_state,'simulation handle incomplete')end
 local faces=C.dice_roll(scene,{x=4000,results={1},progress=1})
 for i=1,6 do
  faces:set_state{results={i}};local die=faces.parts.dice[1]
  local top,highest,visible=0,math.huge,0
  for value,face in ipairs(die.faces)do
   assert(face.face.type=='Path' and face.pips.type=='Path','dice faces/pips must be native projected paths')
   if get(face.face,'opacity')>0 then
    visible=visible+1;local _,cy=center(get(face.face,'data'));if cy<highest then top,highest=value,cy end
    local _,pips=get(face.pips,'data'):gsub('M','');assert(pips==value,'die face has the wrong physical pip count')
   end
  end
  assert(visible==3,'settled cube must show three visible faces')
  assert(top==i,'requested result is not the upward-facing top surface')
  near(get(die.faces[7-i].face,'opacity'),0,'opposite die face is visible through the cube')
  assert(get(die.label,'opacity')==0,'settled dice must not display result captions by default')
 end
 local retained=faces.parts.dice[1].faces[1].face;local before=diceSnapshot(faces)
 for _,patch in ipairs{{results={1,2}},{results={7}},{colors={'#fff','#fff'}},{pip_color='invalid color'},
  {duration=0},{progress=2},{seed=.5},{width=700},{show_results='yes'}}do
  assert(not pcall(function()faces:set_state(patch)end),'dice accepted invalid state')
  assert(diceSnapshot(faces)==before and faces.parts.dice[1].faces[1].face==retained,'invalid dice patch changed native geometry')
 end
 faces:set_state{results={2},die_color='#efc278'}
 assert(get(faces.parts.dice[1].label,'text')=='2','reactive dice result did not update')
 local forced=C.galton_board(scene,{x=4000,width=320,height=320,rows=2,balls=8,bias=0,drop_interval=0,duration=4,progress=1})
 for _,bias in ipairs{0,1}do
  forced:set_state{bias=bias}
  local counts=inspectFinalBoard(forced,8);assert(counts[bias==0 and 1 or 3]==8,'deterministic bias endpoint went to the wrong bin')
 end
 -- Removing a collision or selecting unrelated bins breaks these contact/route checks.
 route=C.galton_board(scene,{x=4000,width=440,height=500,rows=5,balls=1,seed=17,drop_interval=0,duration=6,progress=0})
 local lastX
 for row=1,5 do
  route:set_state{progress=row/6};local ball=route.parts.balls[1]
  local x=get(ball,'x')+get(ball,'width')/2;local y=get(ball,'y')+get(ball,'height')/2
  local contact=false;for _,peg in ipairs(route.layout.peg_positions[row])do
   if math.abs(peg.x-x)<.001 then near(y,peg.y-route.layout.peg_radius-get(ball,'width')/2,'ball missed peg surface');contact=true end
  end;assert(contact,'ball skipped a peg row')
  if lastX then near(math.abs(x-lastX),route.layout.spacing/2,'ball jumped across more than one neighboring peg')end;lastX=x
 end
 route:set_state{progress=1};inspectFinalBoard(route,1)
 route:set_state{progress=progress}
 local chosen=C.galton_board(scene,{x=4000,rows=7,balls=40,seed=73,progress=1})
 local a=inspectFinalBoard(chosen,40);chosen:set_state{seed=99}
 local b=inspectFinalBoard(chosen,40);chosen:set_state{seed=73}
 assert(table.concat(a,',')~=table.concat(b,','),'different seeds have identical Galton outcomes')
 local occupied=0;for _,count in ipairs(a)do if count>0 then occupied=occupied+1 end end
 assert(occupied>=3,'unbiased seeded paths lack a distribution')
 local retainedBall=chosen.parts.balls[1];local saved=boardSnapshot(chosen)
 for _,patch in ipairs{{rows=8},{balls=41},{bias=1.1},{seed=0/0},{drop_interval=10},{ball_color='bad color'},
  {palette={}},{show_counts=3},{at=-1},{duration=0},{progress=-.1}}do
  assert(not pcall(function()chosen:set_state(patch)end),'Galton board accepted invalid state')
  assert(boardSnapshot(chosen)==saved and chosen.parts.balls[1]==retainedBall,'invalid board patch changed native geometry')
 end
 local cases={dice_roll={{results=false},{results={}},{results={1,2,3,4,5,6,1}},{results={1,1,0}},{results={[1]=2,[3]=4}},
   {colors={'#fff','invalid color','#fff'}},{die_size=-1},{at=math.huge}},
  galton_board={{rows=1},{rows=13},{balls=0},{balls=97},{balls=1.5},{bias=-.1},{drop_interval=math.huge},{peg_color='bad'}}}
 for name,options in pairs(cases)do for _,bad in ipairs(options)do
  local children=#scene.children;assert(not pcall(function()C[name](scene,bad)end),name..' accepted invalid construction')
  assert(#scene.children==children,name..' invalid construction allocated native nodes')
 end end
 -- Smallest and largest structural arrays remain valid on the native graph.
 C.dice_roll(scene,{x=4000,width=240,height=180,results={3}})
 C.galton_board(scene,{x=4000,width=320,height=320,rows=2,balls=1})
 -- Maximum populations and their complete exit sweeps run in a separate
 -- native fixture, keeping each real-host setup within its instruction budget.
 scene:sequence{start=1,duration=6,setup=function(child)
  nestedDice=C.dice_roll(child,{x=4000,width=460,height=240,results={1},seed=31,at=0,duration=4})
  nestedBoard=C.galton_board(child,{x=4000,width=440,height=500,rows=6,balls=24,seed=73,at=0,duration=4})
 end}
end}
local render=demo.render
function demo.render(frame,inputs,composition)
 local tree=render(frame,inputs,composition)
 inspectClearance(route)
 assert(diceSnapshot(dice)==diceSnapshot(repeatDice),'identical seeds produced different dice motion')
 assert(boardSnapshot(board)==boardSnapshot(repeatBoard),'progress override and local time disagree')
 local snapshot=diceSnapshot(dice)..'//'..boardSnapshot(board)
 if snapshots[frame]then assert(snapshot==snapshots[frame],'reverse/repeated seek changed simulation state')else snapshots[frame]=snapshot end
 if frame>=240 then
  inspectFinalBoard(board,24)
  assert(get(dice.parts.dice[1].label,'opacity')==0,'default dice exposed a result caption after settling')
 end
 if frame>=60 then
  local saved=snapshots[frame-60]
  if saved then assert(diceSnapshot(nestedDice)..'//'..boardSnapshot(nestedBoard)==saved,'nested sequence lost its local clock')end
 end
 return tree
end
return demo
