return Layercake.composition {setup=function(scene)
   local card = scene:group {name="Card"}
   local title = card:text {text="retained"}
   return function(ctx)
     card:show(ctx.frame < 10)
     title:set {x=ctx.frame}
   end
 end}
