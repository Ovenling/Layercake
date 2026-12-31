return Layercake.composition {
  width=192,height=128,fps=30,duration_in_frames=90,
  setup=function(scene)
    assert(Layercake.bg.fluted_glass == nil)
    for _,params in ipairs {{unknown=1},{rib_width=false},{amount=math.huge},
                            {dispersion=0/0}} do
      assert(not pcall(Layercake.fx.fluted_glass,params))
    end
    local phase=Layercake.state.tween {from=0,to=1,duration=Layercake.seconds(2)}
    local glass=scene:group {width=192,height=100,
      effects={Layercake.fx.fluted_glass {phase=phase,speed=0}}}
    glass:text {x=16,y=12,text='GLASS',font_size=48,color='#F7EFDD'}
    glass:set_effect_params(1, {rib_width=24})
    glass:set_effect_params(1, {highlight=.4})
    glass:set_effect_params(1, {rib_width=28,angle=15})
    assert(not pcall(function() glass:set_effect_params(1, {refraction='bad'}) end))
  end,
}
