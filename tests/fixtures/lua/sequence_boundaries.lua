return Layercake.composition {fps=10,setup=function(scene)
  local function mark(stage,name)
    stage:text {text=name}
    stage:on_frame(function(ctx)
      if ctx.global_frame==3 then assert(ctx.time==0,"Decimal sequence did not start at local time zero") end
    end)
  end
  mark(scene:sequence {start=.1+.2,duration=.4},"added")
  mark(scene:sequence {start=.5-.2,duration=.4},"subtracted")
  local parent=scene:sequence {start=.1,duration=1}
  mark(parent:sequence {start=.2,duration=.4},"nested")
  scene:sequence {start=.31,duration=.38}:text {text="subframe"}
  scene:sequence {start=.3-1e-8,duration=2e-8}:text {text="short"}
  scene:sequence {start=.1+.2,duration=0}:text {text="empty"}
  scene:sequence {start=10,duration=1e18}:text {text="future"}
end}
