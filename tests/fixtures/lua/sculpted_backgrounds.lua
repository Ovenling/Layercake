return Layercake.composition {
  width=144,height=54,fps=30,duration_in_frames=90,
  setup=function(scene)
    assert(not pcall(Layercake.bg.porcelain_pulse,{unknown=1}))
    assert(not pcall(Layercake.bg.porcelain_pulse,{speed=false}))
    assert(not pcall(Layercake.bg.porcelain_pulse,{grain=math.huge}))
    assert(not pcall(Layercake.bg.porcelain_pulse,{ivory='invalid'}))
    assert(not pcall(Layercake.bg.porcelain_pulse,{rose={0/0,1,1}}))
    local phase=Layercake.state.tween {from=0,to=1,duration=Layercake.seconds(2)}
    local porcelain=scene:shader {width=144,height=54,
      source=Layercake.bg.porcelain_pulse {depth=.35+.2*phase,rose={1,.79+.1*phase,.66}}}
    porcelain:set {uniforms={mist='#A0B0C0'}}
    porcelain:set_params {softness=.8}
  end,
}
