return Layercake.composition {
  width=128,height=64,fps=30,duration_in_frames=90,
  setup=function(scene)
    assert(Layercake.bg.focus_reveal == nil)
    assert(not pcall(Layercake.fx.focus_reveal,{progress='invalid'}))
    assert(not pcall(Layercake.bg.velvet_light,{unknown=1}))
    local progress=Layercake.state.tween {from=0,to=1,duration=Layercake.seconds(2)}
    scene:shader {width=64,height=64,source=Layercake.bg.velvet_light {warm='#E9B88C'}}
    local focus=scene:group {x=64,width=64,height=64,
      effects={Layercake.fx.focus_reveal {progress=progress}}}
    focus:text {x=4,y=16,width=56,height=32,text='INK',font_size=24,color='#FFFFFF'}
    focus:set_effect_params(1, {glow=.8})
    focus:set_effect_params(1, {blur=12})
    assert(not pcall(function() focus:set_effect_params(1, {blur=false}) end))
  end,
}
