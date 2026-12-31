local names={'water_stream','money_flow','lava_stream','sketched_border','god_rays','speed_lines','glitch_border','police_tape','neon_tube'}
return Layercake.composition {
  width=256,height=224,fps=30,duration_in_frames=90,
  setup=function(scene)
    assert(type(Layercake.fx.glitch)=='function')
    assert(type(Layercake.bg.synthwave)=='function')
    local amount=Layercake.state.tween {from=0,to=1,duration=Layercake.seconds(2)}
    for _,name in ipairs(names) do
      assert(type(Layercake.fx[name])=='function','Missing edge decoration: '..name)
      assert(Layercake.bg[name]==nil)
      for _,params in ipairs {{unknown=1},{amount=false},{phase=math.huge},{amount=0/0},{color={1,0,math.huge}}} do
        assert(not pcall(Layercake.fx[name],params))
      end
      assert(pcall(Layercake.fx[name],{color='#21caff'}))
      local node=scene:group {width=160,height=144,
        effects={Layercake.fx[name] {amount=amount,phase=amount,speed=0}}}
      node:rectangle {x=20,y=20,width=100,height=90,fill='#267E8D'}
      node:set_effect_params(1,{speed=.2})
      node:set_effect_params(1,{phase=amount})
      assert(not pcall(function() node:set_effect_params(1,{phase='invalid'}) end))
    end
    assert(pcall(Layercake.fx.burning_fire,{color='#267eff',core_color='#dbeaff'}))
    assert(not pcall(Layercake.fx.burning_fire,{core_color='invalid'}))
    assert(pcall(Layercake.fx.smoke,{color='#a145dd'}))
  end,
}
