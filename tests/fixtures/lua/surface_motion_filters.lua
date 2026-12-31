local names={
  'terrazzo','cross_stitch','basket_weave','linocut','newsprint','stained_glass',
  'kaleidoscope','accordion','magnifying_glass','slit_stretch','broken_mirror','paper_shred'
}
return Layercake.composition {
  width=256, height=224, fps=30, duration_in_frames=90,
  setup=function(scene)
    local tween=Layercake.state.tween {from=0, to=1, duration=Layercake.seconds(2)}
    for _,name in ipairs(names) do
      local filter=assert(Layercake.fx[name], name)
      assert(Layercake.bg[name]==nil)
      for _,params in ipairs {{unknown=1},{amount=false},{phase=math.huge},{amount=0/0}} do
        assert(not pcall(filter,params),name)
      end
      local node=scene:rectangle {width=160, height=144, fill='#267E8D',
        effects={filter {amount=tween, speed=0}}}
      node:set_effect_params(1,{speed=.2})
      node:set_effect_params(1,{phase=tween})
      assert(not pcall(function() node:set_effect_params(1,{phase='invalid'}) end))
    end
  end,
}
