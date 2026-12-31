return Layercake.composition {
  width=2144,height=224,fps=60,duration_in_frames=120,
  inputs={
    shader=Layercake.inputs.enum {choices={'growing_vines'},default='growing_vines'},
    source=Layercake.inputs.string {default=''},
    seed=Layercake.inputs.number {default=863},
  },
  setup=function(scene,p)
    local params={phase=3,speed=0,seed=p.seed}
    params.density=1
    local plant=scene:group {x=16,y=16,width=2112,height=192,
      effects={Layercake.fx[p.shader](params)}}
    plant:image {width=2112,height=192,src=p.source}
  end,
}
