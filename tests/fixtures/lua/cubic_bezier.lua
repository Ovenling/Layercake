local function close(a,b) assert(math.abs(a-b)<1e-8, tostring(a)..' ~= '..tostring(b)) end
local css='cubic-bezier(0.25, 0.1, 0.25, 1)'
local curve=Layercake.animation.cubic_bezier(.25,.1,.25,1)
local easing=Layercake.animation.easing
close(curve(0),0);close(curve(1),1)
close(curve(.25),.4085105913553958);close(curve(.5),.802403387584857)
assert(easing[css]==easing[css], 'parsed CSS curves should be reused')
for i=0,100 do close(easing[css](i/100),curve(i/100)) end
close(easing[' CUBIC-BEZIER(+.25, 1e-1, .25, 1) '](.5),curve(.5))
close(easing['ease'](.5),curve(.5))
for _,name in ipairs({'ease-in','ease-out','ease-in-out'}) do
  close(easing[name](0),0);close(easing[name](1),1)
end
close(easing['ease-in-out'](.5),.5)
close(easing['ease-in'](.25),1-easing['ease-out'](.75))
close(Layercake.animation.cubic_bezier(0,0,0,1)(.125),.5)
close(Layercake.animation.cubic_bezier(1,0,0,1)(.5),.5)
close(Layercake.animation.cubic_bezier(0,2,1,2)(.5),1.625)
local extrapolate=Layercake.animation.cubic_bezier(.25,.5,.75,.5)
close(extrapolate(-1),-2);close(extrapolate(2),3)
close(Layercake.animation.cubic_bezier(0,0,.5,.75)(-1),-1.5)
close(Layercake.animation.cubic_bezier(.5,.25,1,1)(2),2.5)
close(Layercake.animation.cubic_bezier(0,0,0,1)(-1),0)
close(Layercake.animation.cubic_bezier(1,0,1,1)(2),1)
for _,invalid in ipairs({
 'cubic-bezier(-.1,0,1,1)','cubic-bezier(0,0,1.1,1)',
 'cubic-bezier(0,0,1)','cubic-bezier(0,0,1,1,2)',
 'cubic-bezier(0,NaN,1,1)','cubic-bezier(0,1e999,1,1)',
 'cubic-bezier(0,0,1,1)junk','cubic-bezier(0 0 1 1)',
}) do assert(not pcall(function() return easing[invalid] end),invalid) end
assert(not pcall(Layercake.animation.cubic_bezier,-.1,0,1,1))
assert(not pcall(Layercake.animation.cubic_bezier,0,0/0,1,1))
assert(not pcall(Layercake.animation.cubic_bezier,0,0,1))
assert(not pcall(curve,0/0))
assert(easing.unknown_curve==nil)
return Layercake.composition {
  width=64,height=64,fps=60,duration_in_frames=120,
  setup=function(scene)
    local value=Layercake.state.tween {duration=Layercake.seconds(1),easing=css}
    local bump=Layercake.state.bump {duration=Layercake.seconds(2),easing=css}
    scene:rectangle {width=20,height=20,x=value,y=bump}
    local stage=scene:sequence {start=0,duration=2}
    local box=stage:rectangle {width=10,height=10}
    stage:animate(box,{x={{at=0,value=0},{at=1,value=1,easing=css}}})
    local entering=stage:rectangle {x=1,width=10,height=10}
    stage:enter(entering,{at=0,duration=1,from={x=0},easing=css})
    stage:on_frame(function(ctx)
      local t=math.min(ctx.time,1)
      close(box.props.x,curve(t));close(entering.props.x,curve(t))
    end)
    return function(ctx)
      local t=math.min(ctx.time,1)
      close(value:get(),curve(t))
      close(Layercake.animation.ease(ctx.time,0,1,css),curve(t))
      if ctx.time<=1 then close(bump:get(),curve(t)) end
    end
  end,
}
