local lc=Layercake
local function near(a,b,tolerance) assert(math.abs(a-b)<(tolerance or 1e-9),tostring(a).." ~= "..tostring(b)) end
for _,fn in ipairs{lc.animation.follow,lc.animation.fade,lc.animation.slide,lc.animation.wipe,lc.animation.crossfade} do assert(debug.getinfo(fn).what=="C") end
-- A constant target halves its remaining error every half-life.
local constant=lc.animation.follow({{time=0,value=10}},{initial=0,half_life=.5})
assert(debug.getinfo(constant.sample).what=="C")
near(constant:sample(-1),0);near(constant:sample(0),0);near(constant:sample(.5),5);near(constant:sample(1),7.5)
-- Exact response to a linear ramp, checked against the closed-form solution.
local k=math.log(2)/.25
local ramp=lc.animation.follow({{time=0,value=0},{time=2,value=20}},{half_life=.25})
local function expected(t)return 10*t-10/k*(1-math.exp(-k*t))end
for _,t in ipairs{.000001,.1,1,1.999,2}do near(ramp:sample(t),expected(t))end
near(ramp:sample(2.25),20+(expected(2)-20)*.5)
local keys={{time=1,value={x=0,y=10}},{time=2,value={x=20,y=-10}},{time=3,value={x=0,y=10}}}
local tracker=lc.animation.follow(keys,{half_life=.2,initial={x=-5,y=15}})
keys[2].value.x=999 -- The native track owns an immutable copy.
local first=tracker:sample(1.5)
assert(first.x> -5 and first.x<10 and first.y<15 and first.y>0)
tracker:sample(100);tracker:sample(-100)
near(tracker:sample(1.5).x,first.x);near(tracker:sample(1.5).y,first.y)
near(tracker:sample(2-1e-9).x,tracker:sample(2).x,1e-6)
for _,bad in ipairs{
 function()lc.animation.follow({})end,
 function()lc.animation.follow({{time=0,value=1},{time=0,value=2}})end,
 function()lc.animation.follow({{time=0,value=1},{time=1,value={x=1,y=2}}})end,
 function()lc.animation.follow({{time=0,value=1}},{half_life=0})end,
 function()lc.animation.follow({{time=0,value=math.huge}})end,
 function()lc.animation.follow({{time=0,value={x=0}}})end,
 function()tracker:sample(0/0)end,
}do assert(not pcall(bad))end
-- Straight paths, curves, orientation, arc length, empty paths and cache invalidation.
local path=lc.path():move_to(10,20):line_to(110,20)
assert(debug.getinfo(path.sample).what=="C")
near(path:length(),100);near(path:sample(.25).x,35);near(path:sample(.25).y,20)
near(path:sample(-1).x,10);near(path:sample(2).x,110)
near(path:sample(.5,{rotation_offset=90}).rotation,90)
assert(path:sample(.5,{rotate=false}).rotation==nil)
path:clear():move_to(0,0):line_to(0,200)
near(path:length(),200);near(path:sample(.5).y,100)
near(math.sin(math.rad(path:sample(.5).rotation)),1)
path:clear():move_to(5,7)
near(path:sample(.5).x,5);near(path:sample(.5).y,7);near(path:sample(.5).rotation,0)
near(lc.path():sample(1).x,0)
path:clear():move_to(0,0):cubic_to(0,200,20,200,200,200)
local nonuniform=lc.path():move_to(0,0):cubic_to(0,0,0,0,200,0)
near(nonuniform:sample(.5).x,100,.05)
near(nonuniform:sample(.5,{constant_speed=false}).x,25)
-- Small equal arc-length steps should have nearly equal chord lengths.
local distances={}
for i=1,40 do local a,b=path:sample((i-1)/40),path:sample(i/40);distances[i]=math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)end
local minimum,maximum=math.huge,0
for _,d in ipairs(distances)do minimum=math.min(minimum,d);maximum=math.max(maximum,d)end
assert(maximum/minimum<1.03)
local saved=path:sample(.4);path:sample(.9);near(path:sample(.4).x,saved.x)
assert(not pcall(path.sample,path,math.huge))
assert(not pcall(path.sample,path,.5,{constant_speed="yes"}))
-- Transitions agree at start/end, support reverse motion and remain seekable.
local timing={start=1,duration=2,easing="linear"}
near(lc.animation.fade(0,timing),0);near(lc.animation.fade(1,timing),0);near(lc.animation.fade(2,timing),.5);near(lc.animation.fade(3,timing),1)
near(lc.animation.fade(2,{start=1,duration=2,from=1,to=0,easing="linear"}),.5)
near(lc.animation.fade(1,{start=1,duration=0}),1);near(lc.animation.fade(.9,{start=1,duration=0}),0)
local slide=lc.animation.slide(2,{start=1,duration=2,from_x=-100,from_y=10,to_x=100,to_y=30,easing="linear"})
near(slide.x,0);near(slide.y,20)
local from,to=lc.animation.crossfade(2,timing);near(from,.5);near(to,.5);near(from+to,1)
for _,direction in ipairs{"left","right","up","down"}do
 local opts={start=1,duration=2,easing="linear",width=200,height=100,direction=direction}
 local clip,content=lc.animation.wipe(2,opts)
 near(clip.x+content.x,0);near(clip.y+content.y,0)
 near(clip.width, (direction=="left" or direction=="right") and 100 or 200)
 near(clip.height,(direction=="up" or direction=="down") and 50 or 100)
 near(clip.x,direction=="left" and 100 or 0);near(clip.y,direction=="up" and 50 or 0)
 local initial=lc.animation.wipe(0,opts);local final=lc.animation.wipe(3,opts)
 near(initial.width*initial.height,0);near(final.width*final.height,20000)
 opts.reverse=true;near(lc.animation.wipe(0,opts).width*lc.animation.wipe(0,opts).height,20000)
 near(lc.animation.wipe(3,opts).width*lc.animation.wipe(3,opts).height,0)
end
near(lc.animation.fade(.5,{easing=function(p)return p*p end}),.25)
lc.animation.easing.custom_transition=function(p)return p*p end
near(lc.animation.fade(.5,{easing="custom_transition"}),.25)
for _,fn in ipairs{lc.animation.fade,lc.animation.slide,lc.animation.crossfade}do
 assert(not pcall(fn,math.huge));assert(not pcall(fn,1,{duration=-1}));assert(not pcall(fn,1,{easing="missing"}))
end
assert(not pcall(lc.animation.wipe,1,{width=-1,height=10}))
assert(not pcall(lc.animation.wipe,1,{width=10,height=10,direction="diagonal"}))
assert(not pcall(lc.animation.fade,1,{from=2}))
return lc.composition{setup=function(scene)
 local followed=scene:ellipse{width=10,height=10}
 local moving=scene:rectangle{width=10,height=10}
 local faded=scene:rectangle{width=10,height=10}
 return function(ctx)
  followed:set(tracker:sample(ctx.time));moving:set(path:sample(lc.animation.progress(ctx.time,0,3)))
  faded:set{opacity=lc.animation.fade(ctx.time,timing)}
 end
end}
