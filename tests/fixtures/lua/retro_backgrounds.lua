return Layercake.composition {
  width=192,height=108,fps=30,duration_in_frames=90,
  setup=function(scene)
    for _,name in ipairs {'pentagon_tunnel','synthwave','swirly_tunnel'} do
      assert(type(Layercake.bg[name])=='function', name..' background is missing')
      assert(not pcall(Layercake.bg[name],{unknown=1}))
      assert(not pcall(Layercake.bg[name],{speed=false}))
      assert(not pcall(Layercake.bg[name],{time_offset=math.huge}))
      assert(not pcall(Layercake.bg[name],{background='invalid'}))
      assert(not pcall(Layercake.bg[name],{background={0/0,0,0}}))
    end
    local phase=Layercake.state.tween {from=0,to=1,duration=Layercake.seconds(2)}
    local tunnel=scene:shader {width=96,height=108,
      source=Layercake.bg.pentagon_tunnel {spacing=.18+.08*phase,
        blue={.03,.15+.1*phase,.22}}}
    tunnel:set_params {glow=.8}
    tunnel:set_params {speed=.5}
    assert(not pcall(function() tunnel:set_params {spacing='bad'} end))
    local wave=scene:shader {x=96,width=96,height=108,
      source=Layercake.bg.synthwave {sun_radius=.27+.04*phase,
        grid_pink={1,.03+.04*phase,.66}}}
    wave:set {uniforms={mountain='#24103D'}}
    wave:set_params {grid_width=1.5}
    local swirl=scene:shader {width=192,height=108,
      source=Layercake.bg.swirly_tunnel {twist=.08+.12*phase,
        blue={.03,.15+.1*phase,.22}}}
    swirl:set_params {swirl=2}
    swirl:set_params {speed=.5}
    assert(not pcall(function() swirl:set_params {swirl='bad'} end))
  end,
}
