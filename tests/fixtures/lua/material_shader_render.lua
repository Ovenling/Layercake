return Layercake.composition {
  width=192,height=128,fps=60,duration_in_frames=120,
  inputs={
    shader=Layercake.inputs.enum {choices={'holographic_foil','frosted_glass','woven_fabric','risograph_ink'},default='holographic_foil'},
    amount=Layercake.inputs.number {default=1},
    speed=Layercake.inputs.number {default=.2},
    time_offset=Layercake.inputs.number {default=0},
    seed=Layercake.inputs.number {default=11},
    opacity=Layercake.inputs.number {default=1},
    empty=Layercake.inputs.boolean {default=false},
    bypass=Layercake.inputs.boolean {default=false},
  },
  setup=function(scene,inputs)
    local node
    if inputs.bypass then node=scene:group {width=192,height=100,opacity=inputs.opacity}
    else
      local params={
        amount=inputs.amount,speed=inputs.speed,time_offset=inputs.time_offset,seed=inputs.seed,
      }
      node=scene:group {width=192,height=100,opacity=inputs.opacity,
        effects={Layercake.fx[inputs.shader](params)}}
    end
    if not inputs.empty then
      node:rectangle {x=16,y=12,width=70,height=76,fill='#E73B60',opacity=.5}
      node:rectangle {x=86,y=12,width=90,height=76,fill='#267E8D'}
    end
    scene:rectangle {y=112,width=192,height=16,fill='#427F99'}
  end,
}
