return Layercake.composition {
  width=256,height=224,fps=30,duration_in_frames=90,
  setup=function(scene)
    assert(type(Layercake.fx.marker_outline)=='function','Missing marker outline')
    assert(Layercake.bg.marker_outline==nil)
    for _,options in ipairs {{unknown=1},{strokes=3},{amount=false},{width=math.huge},
      {roughness=0/0},{color={1,0,math.huge}},{color='invalid'}} do
      assert(not pcall(Layercake.fx.marker_outline,options),'Invalid marker options accepted')
    end
    assert(pcall(Layercake.fx.marker_outline,{color='#c3317b'}))
    local amount=Layercake.state.tween {from=0,to=1,duration=Layercake.seconds(2)}
    local node=scene:group {width=160,height=144,
      effects={Layercake.fx.marker_outline {amount=amount,phase=amount,speed=0}}}
    node:rectangle {x=40,y=40,width=80,height=64,fill='#267e8d'}
    node:set_effect_params(1,{speed=.2})
    node:set_effect_params(1,{phase=amount})
    assert(not pcall(function() node:set_effect_params(1,{phase='invalid'}) end))
  end,
}
