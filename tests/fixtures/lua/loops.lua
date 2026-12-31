local lc=Layercake
local function near(a,b) assert(math.abs(a-b)<1e-12,tostring(a).." ~= "..tostring(b)) end
for _,fn in ipairs{lc.animation.repeat_progress,lc.animation.ping_pong,lc.animation.oscillate,lc.animation.pulse} do
 assert(debug.getinfo(fn).what=="C")
 for _,period in ipairs{0,-1,math.huge,0/0} do assert(not pcall(fn,1,period)) end
 assert(not pcall(fn,math.huge))
end
near(lc.animation.repeat_progress(0),0);near(lc.animation.repeat_progress(1),0)
near(lc.animation.repeat_progress(-.25),.75);near(lc.animation.repeat_progress(.5,2,.5),.75)
near(lc.animation.repeat_progress(0,1,-.25),.75)
assert(lc.animation.repeat_progress(-1e-30)<1)
near(lc.animation.ping_pong(0,2),0);near(lc.animation.ping_pong(.5,2),.5)
near(lc.animation.ping_pong(1,2),1);near(lc.animation.ping_pong(1.5,2),.5);near(lc.animation.ping_pong(2,2),0)
near(lc.animation.ping_pong(-.5,2),.5)
near(lc.animation.oscillate(0),.5);near(lc.animation.oscillate(.25),1);near(lc.animation.oscillate(.75),0)
near(lc.animation.oscillate(0,2,-8,8,.25),8);near(lc.animation.oscillate(.5,2,8,-8),-8)
near(lc.animation.pulse(0),1);near(lc.animation.pulse(.5),0);near(lc.animation.pulse(1),1)
near(lc.animation.pulse(-.1),0);near(lc.animation.pulse(0,1,0),0);near(lc.animation.pulse(.99,1,1),1)
near(lc.animation.pulse(0,1,.25,.25),0)
assert(not pcall(lc.animation.repeat_progress,0,1,math.huge))
assert(not pcall(lc.animation.oscillate,0,1,0,math.huge))
assert(not pcall(lc.animation.pulse,0,1,1.1))
for _,time in ipairs{-10.25,-.5,0,.25,.75,10.25} do
 for _,fn in ipairs{lc.animation.repeat_progress,lc.animation.ping_pong,lc.animation.oscillate,lc.animation.pulse} do
  local original=fn(time,2);fn(100,2);near(fn(time,2),original);near(fn(time+20,2),original)
 end
end
local huge=lc.animation.repeat_progress(1e308,1e-300,1e308)
assert(huge>=0 and huge<1)
return lc.composition{setup=function(scene)
 local node=scene:rectangle{width=20,height=20}
 return function(ctx)node:set{x=lc.animation.ping_pong(ctx.time,2)*100,opacity=lc.animation.pulse(ctx.time,2)}end
end}
