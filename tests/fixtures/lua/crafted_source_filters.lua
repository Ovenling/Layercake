local names={'cmyk_press',
  'pin_art','sliding_tiles','wave_ribbons','vhs_tracking','lacquer',
  'circuit_trace','cut_crystal','anamorphic_flare','diffraction_spikes','glitter_coat',}
return Layercake.composition {
  width=256,height=224,fps=30,duration_in_frames=90,
  setup=function(scene)
    local amount=Layercake.state.tween {from=0,to=1,duration=Layercake.seconds(2)}
    for _,name in ipairs(names) do
      assert(Layercake.bg[name]==nil)
      for _,params in ipairs {{unknown=1},{amount=false},{phase=math.huge},{amount=0/0}} do
        assert(not pcall(Layercake.fx[name],params))
      end
      local node=scene:group {width=160,height=144,
        effects={Layercake.fx[name] {amount=amount,phase=amount,speed=0}}}
      node:rectangle {x=20,y=20,width=100,height=90,fill='#267E8D'}
      node:set_effect_params(1,{speed=.2})
      node:set_effect_params(1,{phase=amount})
      assert(not pcall(function() node:set_effect_params(1,{phase='invalid'}) end))
    end
    for name,key in pairs {
      lacquer='tint',circuit_trace='color',anamorphic_flare='tint',
      diffraction_spikes='tint',glitter_coat='tint'} do
      assert(not pcall(Layercake.fx[name],{[key]={1,0,math.huge}}))
    end
  end,
}
