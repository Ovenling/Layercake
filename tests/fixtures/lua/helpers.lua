local imported = require("helper")
 assert(package.preload.layercake == nil and package.loaded.layercake == nil)
 for _, category in ipairs({'math','animation','text','geometry','layout','particles','utils'}) do
   assert(type(Layercake[category])=='table',category)
   for name,fn in pairs(Layercake[category])do
     if type(fn)=='function' then
       local particleStyle=false
       if category=='particles' then
         for _,style in ipairs(Layercake.particles.styles) do particleStyle=particleStyle or name==style end
       end
       if particleStyle then
         local descriptor=fn {}
         assert(descriptor.family=='particles' and descriptor.name==name,category..'.'..name)
       else assert(debug.getinfo(fn).what=='C',category..'.'..name) end
       if name=='seconds' then
         assert(type(Layercake.seconds)=='function' and Layercake.seconds~=fn)
         assert(Layercake.seconds(2).seconds==2)
       end
     end
   end
 end
 for name, fn in pairs(Layercake.animation.easing) do assert(debug.getinfo(fn).what == "C", name) end
 assert(imported == Layercake)
 local function near(actual, expected) assert(math.abs(actual-expected) < 1e-9, tostring(actual)) end
 assert(Layercake.math.clamp(2) == 1 and Layercake.math.clamp(-5, -2, 3) == -2)
 near(Layercake.math.lerp(10, 20, .25), 12.5)
 near(Layercake.animation.progress(5, 0, 10), .5)
 assert(Layercake.animation.progress(2, 2, 2) == 1 and Layercake.animation.progress(1, 2, 2) == 0)
 assert(Layercake.animation.between(2, 2, 4) and not Layercake.animation.between(4, 2, 4))
 near(Layercake.animation.ease(.5, 0, 1), .875)
 near(Layercake.animation.tween(5, 0, 10, 10, 20, "linear"), 15)
 near(Layercake.math.map_range(15, 0, 10, 0, 100), 100)
 near(Layercake.math.map_range(15, 0, 10, 0, 100, false), 150)
 near(Layercake.animation.interpolate(15, {0,10,20}, {0,100,50}), 75)
 near(Layercake.animation.interpolate(-1, {0,10}, {5,20}), 5)
 near(Layercake.animation.interpolate(11, {0,10}, {5,20}), 20)
 for _, curve in pairs(Layercake.animation.easing) do near(curve(0),0); near(curve(1),1) end
 near(Layercake.animation.ease(.5,0,1,function(t) return t*t end), .25)
 for _, damping in ipairs({5,20,40}) do
   near(Layercake.animation.spring(0,{damping=damping}),0)
   near(Layercake.animation.spring(20,{damping=damping}),1)
 end
 near(Layercake.animation.spring(1,{damping=0}),1-math.cos(10))
 near(Layercake.animation.seconds(120,60),2); near(Layercake.animation.frames(2,60),120)
 local sample=Layercake.math.random("ad","particle:1")
 assert(sample >= 0 and sample < 1)
 Layercake.math.random("ad","unrelated")
 assert(sample == Layercake.math.random("ad","particle:1"))
 assert(sample ~= Layercake.math.random("ad","particle:2"))
 for _, bad in ipairs({
   function() Layercake.math.clamp(1,2,1) end,
   function() Layercake.animation.progress(1,2,1) end,
   function() Layercake.animation.ease(1,0,2,"missing") end,
   function() Layercake.math.map_range(1,0,0,0,1) end,
   function() Layercake.animation.interpolate(1,{0,0},{0,1}) end,
   function() Layercake.animation.spring(1,{mass=0}) end,
 }) do assert(not pcall(bad)) end
 return Layercake.composition {setup=function(scene)
   local title=scene:text {text="Global API"}
   return function(ctx) title:set {x=Layercake.animation.tween(ctx.frame,0,20,0,100,"linear")} end
 end}
