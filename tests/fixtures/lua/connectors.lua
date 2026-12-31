local lc=Layercake
assert(debug.getinfo(lc.geometry.connector).what=='C')
local function near(a,b)assert(math.abs(a-b)<.01,tostring(a)..' ~= '..tostring(b))end
local a,b={x=10,y=20},{x=110,y=20}
local shaft,head=lc.geometry.connector(a,b)
near(shaft:length(),100);assert(head:length()>0)
local p=shaft:sample(1);near(p.x,110);near(p.y,20)
local half=lc.geometry.connector(a,b,{progress=.5});near(half:length(),50);near(half:sample(1).x,60)
local zero,h=lc.geometry.connector(a,b,{progress=0});near(zero:length(),0);near(h:length(),0)
zero,h=lc.geometry.connector(a,a);near(zero:length(),0);near(h:length(),0)
local box=lc.geometry.connector({x=0,y=0,width=100,height=100,anchor_x=1},{x=200,y=100,width=100,height=100,anchor_x=0})
near(box:sample(0).x,100);near(box:sample(0).y,50);near(box:sample(1).x,200);near(box:sample(1).y,150)
for _,kind in ipairs{'straight','elbow','curve'}do
 for _,axis in ipairs{'horizontal','vertical'}do
  local full=lc.geometry.connector({x=100,y=200},{x=0,y=0},{kind=kind,axis=axis})
  local part=lc.geometry.connector({x=100,y=200},{x=0,y=0},{kind=kind,axis=axis,progress=.5})
  assert(full:length()>0);assert(math.abs(part:length()/full:length()-.5)<.01)
 end
end
local _,none=lc.geometry.connector(a,b,{arrowheads='none'});near(none:length(),0)
local _,both=lc.geometry.connector(a,b,{arrowheads='both'});near(both:length(),2*head:length())
local expected={forward=35,reverse=85,['center-out']=47.5,['center-in']=22.5}
for direction,x in pairs(expected)do
 local _,_,flow=lc.geometry.connector(a,b,{animation='circle',direction=direction,time=.5,period=2,size=10})
 near(flow:sample(0).x,x+5)
 local _,_,again=lc.geometry.connector(a,b,{animation='circle',direction=direction,time=2.5,period=2,size=10})
 near(flow:length(),again:length());near(flow:sample(0).x,again:sample(0).x)
end
for _,kind in ipairs{'straight','elbow','curve'}do
 for _,animation in ipairs{'dashes','circle','rectangle','rhombus'}do
  for _,direction in ipairs{'forward','reverse','center-out','center-in'}do
   local _,_,flow=lc.geometry.connector(a,{x=210,y=120},{kind=kind,animation=animation,direction=direction,time=-.5})
   assert(flow:length()>0)
  end
 end
end
local _,_,dash=lc.geometry.connector(a,b,{animation='dashes',time=.5,period=2,spacing=40,dash_length=16})
near(dash:sample(0).x,20)
local _,_,empty=lc.geometry.connector(a,a,{animation='circle'});near(empty:length(),0)
_,_,empty=lc.geometry.connector(a,b,{animation='circle',progress=0});near(empty:length(),0)
for _,opts in ipairs{{animation='bad'},{direction='bad'},{period=0},{size=-1},{spacing=0},{dash_length=50},{time=math.huge},{animation='dashes',spacing=.001,dash_length=.0005}}do
 assert(not pcall(lc.geometry.connector,a,b,opts))
end
for _,opts in ipairs{{kind='bad'},{axis='bad'},{arrowheads='bad'},{bend=2},{head_length=-1},{progress=math.huge}}do assert(not pcall(lc.geometry.connector,a,b,opts))end
return lc.composition{setup=function(scene)
 local node=scene:path{width=200,height=100,stroke='#ffffff',fill='#00000000'}
 return function(ctx)local _,_,flow=lc.geometry.connector(a,b,{kind='curve',animation='rhombus',direction='center-out',time=ctx.time});node:set{data=flow}end
end}
