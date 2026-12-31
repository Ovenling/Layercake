return Layercake.composition {
  width=96,height=54,fps=30,duration_in_frames=90,
  setup=function(scene)
    for _,name in ipairs {'silk_current','dune_light'} do
      assert(not pcall(Layercake.bg[name],{unknown=1}))
      assert(not pcall(Layercake.bg[name],{speed=false}))
      assert(not pcall(Layercake.bg[name],{grain=math.huge}))
    end
    assert(not pcall(Layercake.bg.silk_current,{sea_glass={1,2}}))
    local phase=Layercake.state.tween {from=0,to=1,duration=Layercake.seconds(2)}
    local silk=scene:shader {width=48,height=54,source=Layercake.bg.silk_current {
      fold_scale=1.4+.6*phase,sea_glass={.65+.1*phase,.91,.87},
    }}
    silk:set_params {sheen=.8}
    silk:set_params {warp=.7}
    local dune=scene:shader {x=48,width=48,height=54,source=Layercake.bg.dune_light {height=.45+.15*phase}}
    dune:set {uniforms={clay='#9E4730'}}
    dune:set_params {light_angle=50}
  end,
}
