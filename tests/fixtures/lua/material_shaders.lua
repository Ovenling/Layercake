return Layercake.composition {
  width=192,height=128,fps=30,duration_in_frames=90,
  setup=function(scene)
    local amount=Layercake.state.tween {from=0,to=1,duration=Layercake.seconds(2)}
    for _,name in ipairs {'holographic_foil','frosted_glass','woven_fabric','risograph_ink'} do
      assert(Layercake.bg[name] == nil)
      for _,params in ipairs {{unknown=1},{amount=false},{seed=math.huge},{amount=0/0}} do
        assert(not pcall(Layercake.fx[name],params))
      end
      local node=scene:group {width=192,height=100,
        effects={Layercake.fx[name]{amount=amount,speed=0}}}
      node:rectangle {x=16,y=12,width=160,height=76,fill='#267E8D'}
      node:set_effect_params(1, {seed=21})
      node:set_effect_params(1, {speed=.2})
      node:set_effect_params(1, {seed=22})
      assert(not pcall(function() node:set_effect_params(1, {amount='bad'}) end))
    end
  end,
}
