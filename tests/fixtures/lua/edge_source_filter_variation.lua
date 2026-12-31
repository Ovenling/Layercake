return Layercake.composition {
  width=768,height=224,fps=60,duration_in_frames=120,
  inputs={
    shader=Layercake.inputs.enum {choices={'burning_fire','smoke'},default='burning_fire'},
    source=Layercake.inputs.string {default=''},
    phase=Layercake.inputs.number {default=0},
  },
  setup=function(scene,p)
    local plume=scene:group {x=16,y=16,width=736,height=192,
      effects={Layercake.fx[p.shader] {phase=p.phase,speed=0}}}
    plume:image {width=736,height=192,src=p.source}
  end,
}
