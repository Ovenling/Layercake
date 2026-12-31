return Layercake.composition {
  width=144,height=54,fps=30,duration_in_frames=90,
  setup=function(scene)
    for _,name in ipairs {'eclipse_halo','chromatic_weave','paper_fold'} do
      assert(not pcall(Layercake.bg[name],{unknown=1}))
      assert(not pcall(Layercake.bg[name],{speed=false}))
      assert(not pcall(Layercake.bg[name],{grain=math.huge}))
    end
    assert(not pcall(Layercake.bg.eclipse_halo,{apricot={1,2}}))
    assert(not pcall(Layercake.bg.chromatic_weave,{teal='invalid'}))
    assert(not pcall(Layercake.bg.paper_fold,{ivory={0/0,1,1}}))
    local phase=Layercake.state.tween {from=0,to=1,duration=Layercake.seconds(2)}
    local eclipse=scene:shader {width=48,height=54,source=Layercake.bg.eclipse_halo {
      radius=.65+.1*phase,apricot={1,.57+.1*phase,.28},
    }}
    eclipse:set_params {glow=1.2}
    eclipse:set_params {softness=.22}
    local weave=scene:shader {x=48,width=48,height=54,source=Layercake.bg.chromatic_weave {warp=.35+.2*phase}}
    weave:set {uniforms={teal='#20B5D0'}}
    local paper=scene:shader {x=96,width=48,height=54,source=Layercake.bg.paper_fold {depth=.25+.2*phase}}
    paper:set_params {angle=38}
  end,
}
