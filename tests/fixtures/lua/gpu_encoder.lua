local colors = {"#ff0000", "#00ff00", "#0000ff", "#ffffff", "#000000", "#808080"}
local ranges = {}
for i=0,5 do ranges[#ranges+1] = {from=i*4,to=i*4+3} end
return Layercake.composition {
  stillRanges=ranges,
  setup=function(scene)
    local background=scene:rectangle {width=384,height=216}
    scene:rectangle {x=0,y=0,width=64,height=48,fill="#ffffff"}
    scene:rectangle {x=320,y=168,width=64,height=48,fill="#000000"}
    return function(ctx)
      background:set {fill=colors[math.floor(ctx.frame/4)%#colors+1]}
    end
  end,
}
