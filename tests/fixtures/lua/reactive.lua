return Layercake.composition {
  width=320, height=180, fps=30, duration_in_frames=300,
  setup=function(scene)
    local count = Layercake.state.derived(function(ctx) return ctx.frame end)
    local progress = Layercake.state.progress()
    local width = Layercake.state.tween(100,300,Layercake.seconds(2))
    scene:rectangle {name="reactive-box", width=width, height=20,
      x=count*2, y=Layercake.state.oscillate {center=20,amplitude=10,period=Layercake.seconds(4)},
      rotation=Layercake.state.ramp {rate=36}}
    scene:text {name="reactive-label", text=progress:map(function(p)
      return string.format("%.2f",p)
    end)}
    local ink=scene:shader {name="reactive-ink",width=32,height=32,
      source=Layercake.bg.ink_weather {glow=Layercake.state.bounce(0.8,1.6,0.2)}}
    ink:set_params {detail=Layercake.state.derived(function() return 1+progress:get() end)}
    local toy=scene:shadertoy {name="reactive-toy",width=32,height=32,
      code="void mainImage(out vec4 c,in vec2 p){c=vec4(iParams.gain,iParams.tint.x,iParams.tint.y,1.);}",
      uniforms={gain=progress,tint={progress,0.5,1}}}
    local detached=scene:rectangle {name="reactive-detach",width=width,height=20}
    local stage=scene:sequence {start=2,duration=4}
    stage:setup(function(stage)
      stage:rectangle {name="reactive-local",width=Layercake.state.tween(0,100,0.5),height=20}
    end)
    stage:on_frame(function(ctx)
      assert(math.abs(Layercake.state.progress():get()-ctx.time/4)<0.00001)
    end)
    return function(ctx)
      ink:set_params {spread=1.4}
      toy:set_params {tint={progress,0.5,1}}
      detached:set {width=ctx.frame>=30 and 70 or width}
      assert(math.abs(Layercake.state.time():get()-ctx.time)<0.00001)
    end
  end,
}
