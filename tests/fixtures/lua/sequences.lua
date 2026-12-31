return Layercake.composition {setup=function(scene)
   assert(debug.getinfo(Layercake.animation.stagger).what == "C")
   assert(Layercake.animation.stagger(3,.25,1) == 1.5)
   for _, args in ipairs {{0,.1}, {1,-1}, {1.5,.1}} do
     assert(not pcall(Layercake.animation.stagger, table.unpack(args)))
   end
   for _, opts in ipairs {{duration=-1}, {duration=math.huge}, {start=0/0,duration=1}} do
     assert(not pcall(scene.sequence, scene, opts))
   end
   local seq = scene:sequence {start=1, duration=2}
   local label = seq:text {text="parent"}
   seq:on_frame(function(ctx)
     assert(ctx.time == ctx.global_time-1 and ctx.frame == ctx.time*ctx.fps)
     label:set {x=ctx.time}
   end)
   local nested = seq:group {}:sequence {start=.5, duration=4}
   local child = nested:text {text="child"}
   nested:on_frame(function(ctx)
     assert(ctx.time == ctx.global_time-1.5 and ctx.duration == 4)
     child:set {x=ctx.time}
   end)
   local empty = scene:sequence {start=0,duration=0}
   empty:on_frame(function() error("empty sequence ran") end)
 end}
