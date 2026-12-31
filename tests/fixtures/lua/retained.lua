local lc = Layercake
 local setups = 0
 return lc.composition {
   setup = function(scene)
     setups = setups + 1
     local card = scene:rectangle {name="Card", x=0, font_size=24, fill="#d7b46b"}
     return function(ctx)
       assert(setups == 1)
       card:set {x=ctx.frame, y=ctx.time, rotation=ctx.width}
       if ctx.frame == 3 then card:unset("font_size") else card:set {font_size=24} end
     end
   end,
 }
