local names={'shoreline','arc_weld','chase_lights',
  'chain_drive','contour_sonar','sand_erosion'}
return Layercake.composition {
  width=256,height=224,fps=30,duration_in_frames=90,
  setup=function(scene)
    local amount=Layercake.state.tween {from=0,to=1,duration=Layercake.seconds(2)}
    for _,name in ipairs(names) do
      assert(type(Layercake.fx[name])=='function','Missing living border: '..name)
      assert(Layercake.bg[name]==nil,'Source effect was exposed as a background: '..name)
      for _,params in ipairs {{unknown=1},{amount=false},{phase=math.huge},{amount=0/0},
        {color={1,0,math.huge}},{color='not a color'}} do
        assert(not pcall(Layercake.fx[name],params),'Invalid parameters accepted: '..name)
      end
      assert(pcall(Layercake.fx[name],{color='#21caff'}))
      local node=scene:group {width=160,height=144,
        effects={Layercake.fx[name] {amount=amount,phase=amount,speed=0}}}
      node:rectangle {x=20,y=20,width=100,height=90,fill='#267e8d'}
      node:set_effect_params(1,{speed=.2})
      node:set_effect_params(1,{phase=amount})
      assert(not pcall(function() node:set_effect_params(1,{phase='invalid'}) end))
    end
  end,
}
