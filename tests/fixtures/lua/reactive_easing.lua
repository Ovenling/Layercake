return Layercake.composition {
  width=64,height=64,fps=8,duration_in_frames=56,
  setup=function(scene)
    local function square(t)
      assert(t>=0 and t<=1, 'easing input must be normalized')
      return t*t
    end
    local bump=Layercake.state.bump {
      from=2,to=10,at=Layercake.seconds(1),
      duration=Layercake.seconds(4),easing='in_quad',
    }
    local customBump=Layercake.state.bump {
      from=2,to=10,at=Layercake.seconds(1),
      duration=Layercake.seconds(4),easing=square,
    }
    local defaultBump=Layercake.state.bump(0,1,Layercake.seconds(4))
    local defaultWave=Layercake.state.oscillate {
      period=Layercake.seconds(4),center=0,amplitude=1,
    }
    scene:rectangle {width=customBump,height=bump}
    -- Expected samples at half-second intervals, including before/after the bump.
    local bumps={2,2,2,2.5,4,6.5,10,6.5,4,2.5,2,2,2,2,2}
    local function close(a,b) assert(math.abs(a-b)<1e-9, tostring(a)..' ~= '..tostring(b)) end
    local nested=scene:sequence {start=2,duration=4}
    nested:rectangle {width=customBump,height=bump}
    nested:on_frame(function(ctx)
      local i=math.floor(ctx.global_time*2+.5)+1
      close(customBump:get(),bumps[i]);close(bump:get(),bumps[i])
    end)
    return function(ctx)
      local i=math.floor(ctx.time*2+.5)+1
      close(bump:get(),bumps[i]);close(customBump:get(),bumps[i])
      close(defaultBump:get(),math.sin(math.min(1,ctx.time/4)*math.pi))
      close(defaultWave:get(),math.sin(ctx.time*math.pi/2))
    end
  end,
}
