return Layercake.composition {
  width=48,height=54,fps=30,duration_in_frames=90,
  setup=function(scene)
    for _,name in ipairs {'prism_drift'} do
      assert(not pcall(Layercake.bg[name],{unknown=1}))
      assert(not pcall(Layercake.bg[name],{speed=false}))
      assert(not pcall(Layercake.bg[name],{grain=math.huge}))
    end
    assert(not pcall(Layercake.bg.prism_drift,{apricot={1,2}}))
    local phase=Layercake.state.tween {from=0,to=1,duration=Layercake.seconds(2)}
    local prism=scene:shader {width=48,height=54,source=Layercake.bg.prism_drift {
      refraction=.45+.3*phase,apricot={1,.52+.1*phase,.24},
    }}
    prism:set_params {glow=1.2}
    prism:set_params {bend=.8}

  end,
}
