local lc=Layercake
local function near(a,b) assert(math.abs(a-b)<1e-9,tostring(a)..' ~= '..tostring(b)) end
for _,fn in ipairs{lc.layout.fit,lc.layout.anchor,lc.animation.timeline} do assert(debug.getinfo(fn).what=='C') end
local source={width=400,height=200}
local target={x=10,y=20,width=100,height=100}
local f,c=lc.layout.fit(source,target)
near(f.scale,.25);near(f.x,10);near(f.y,45);near(c.width,400);near(c.height,200)
f,c=lc.layout.fit(source,target,{mode='cover'})
near(f.scale,.5);near(f.x,-40);near(f.y,20);near(c.x,100);near(c.width,200)
f,c=lc.layout.fit(source,target,{mode='cover',align_x=1,align_y=0})
near(f.x,-90);near(c.x,200)
f=lc.layout.fit({width=200,height=400},target,{mode='contain',align_x=0})
near(f.x,10);near(f.y,20);near(f.scale,.25)
local a=lc.layout.anchor({width=20,height=30},target,{align_x=1,align_y=0,offset_x=-5,offset_y=7})
near(a.x,85);near(a.y,27);assert(source.x==nil and target.x==10)
assert(not pcall(lc.layout.fit,{width=0,height=3},target))
assert(not pcall(lc.layout.fit,source,target,{mode='invalid'}))
assert(not pcall(lc.layout.fit,source,target,{align_x=2}))
assert(not pcall(lc.layout.anchor,source,{width=-1,height=3}))
local definitions={{name='intro',duration=2},{name='features',duration=3},{name='end',duration=0}}
local t=lc.animation.timeline(definitions,{start=1})
near(t.finish,6);near(t:cue('features').start,3)
local q=t:cue('features',4.5);near(q.time,1.5);near(q.progress,.5);assert(q.active)
assert(not t:cue('features',6).active);near(t:cue('features',0).progress,0)
assert(not t:cue('end',6).active);near(t:cue('end',6).progress,1)
q.start=999;definitions[1].duration=100;near(t:cue('intro').duration,2)
local shifted=lc.animation.timeline{{name='intro',duration=4},{name='features',duration=3}}
near(shifted:cue('features').start,4)
local overlap=lc.animation.timeline{{name='a',duration=5},{name='b',start=2,duration=1},{name='c',duration=1}}
near(overlap:cue('c').start,3);near(overlap.finish,5)
assert(not pcall(lc.animation.timeline,{{name='a',duration=1},{name='a',duration=1}}))
assert(not pcall(lc.animation.timeline,{{name='a',duration=-1}}))
assert(not pcall(lc.animation.timeline,{{name='',duration=1}}))
assert(not pcall(function()t:cue('missing')end))
assert(not pcall(function()t:cue('intro',math.huge)end))
return lc.composition{setup=function(scene)
 local node=scene:rectangle{width=10,height=10}
 return function(ctx) local cue=t:cue('intro',ctx.time);node:set{x=cue.progress*100} end
end}
