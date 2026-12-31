return Layercake.composition {
  width=192,height=128,fps=30,duration_in_frames=90,
  setup=function(scene)
    assert(Layercake.bg.foil_glide == nil)
    for _,params in ipairs {{unknown=1},{position=false},{intensity=math.huge},
      {gold={1,2}},{cyan={0/0,1,1}}} do
      assert(not pcall(Layercake.fx.foil_glide,params))
    end
    local phase=Layercake.state.tween {from=0,to=1,duration=Layercake.seconds(2)}
    local foil=scene:group {width=192,height=100,effects={Layercake.fx.foil_glide {
      position=.58+.4*phase,gold={1,.70+.1*phase,.29},speed=0,
    }}}
    foil:text {x=16,y=12,text='FOIL',font_size=64,font_family='Inter',color='#F7EFDD'}
    foil:set_effect_params(1, {width=.22})
    foil:set_effect_params(1, {softness=.40})
    foil:set_effect_params(1, {width=.18})
    foil:set_effect_params(1, {angle=-35})
    assert(not pcall(function() foil:set_effect_params(1, {bands='bad'}) end))
  end,
}
