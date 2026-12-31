local lc=Layercake
assert(debug.getinfo(lc.animation.entrance).what=='C' and debug.getinfo(lc.animation.exit).what=='C')
local opts={start=1,duration=2,index=3,stagger=.5,x=10,y=20,scale=2,opacity=.8,blur=1,easing='linear'}
local function near(a,b)assert(math.abs(a-b)<1e-9)end
local p=lc.animation.entrance(1,opts);near(p.x,10);near(p.y,60);near(p.scale,1.84);near(p.opacity,0);near(p.blur,9)
p=lc.animation.entrance(3,opts);near(p.y,40);near(p.opacity,.4);near(p.blur,5)
p=lc.animation.entrance(4,opts);near(p.y,20);near(p.opacity,.8);near(p.scale,2)
p=lc.animation.exit(3,opts);near(p.y,40);near(p.opacity,.4)
p=lc.animation.exit(5,opts);near(p.opacity,0);near(p.y,60)
for _,name in ipairs{'fade','slide','zoom','soft'} do
 local a=lc.animation.entrance(0,{preset=name});local b=lc.animation.entrance(1,{preset=name})
 assert(a.opacity==0 and b.opacity==1 and b.y==0 and b.scale==1 and b.blur==0)
end
assert(lc.animation.entrance(0,{duration=0}).opacity==1 and lc.animation.exit(0,{duration=0}).opacity==0)
assert(lc.animation.entrance(-1,{duration=0}).opacity==0)
assert(lc.animation.entrance(.5,{duration=1,easing=function(t)return t end}).opacity==.5)
for _,options in ipairs{{index=0},{stagger=-1},{duration=-1},{preset='bad'},{hidden_scale=-1},{opacity=2},{hidden_blur=-1}}do assert(not pcall(lc.animation.entrance,0,options))end
return lc.composition{setup=function(scene)
 local node=scene:rectangle{x=10,y=20,width=100,height=100,opacity=.8}
 return function(ctx)
  if ctx.time<2 then node:entrance(ctx.time,{duration=1,easing='linear'})
  else node:exit(ctx.time,{start=2,duration=1,easing='linear'})end
 end
end}
