return Layercake.composition {
  width=192,height=108,fps=30,duration_in_frames=90,
  setup=function(scene)
    local missing={}
    for _,name in ipairs {'topographic_drift','lava_lagoon','orbiting_arcs'} do
      if type(Layercake.bg[name])~='function' then missing[#missing+1]=name end
    end
    assert(#missing==0,'Missing backgrounds: '..table.concat(missing,', '))
    local phase=Layercake.state.tween {from=0,to=1,duration=Layercake.seconds(2)}
    for _,name in ipairs {'topographic_drift','lava_lagoon','orbiting_arcs'} do
      assert(not pcall(Layercake.bg[name],{unknown=1}))
      assert(not pcall(Layercake.bg[name],{speed=false}))
      assert(not pcall(Layercake.bg[name],{time_offset=math.huge}))
      assert(not pcall(Layercake.bg[name],{background='invalid'}))
      assert(not pcall(Layercake.bg[name],{background={0/0,0,0}}))
      local node=scene:shader {width=192,height=108,
        source=Layercake.bg[name] {glow=.7+.4*phase,background={.02,.03+.04*phase,.04}}}
      node:set_params {seed=22}
      node:set_params {speed=.5}
      assert(not pcall(function() node:set_params {glow='bad'} end))
    end
  end,
}
