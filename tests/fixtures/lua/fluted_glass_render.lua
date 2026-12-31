return Layercake.composition {
  width=192,height=128,fps=60,duration_in_frames=120,
  inputs={
    amount=Layercake.inputs.number {default=1},
    rib_width=Layercake.inputs.number {default=24},
    angle=Layercake.inputs.number {default=0},
    refraction=Layercake.inputs.number {default=.65},
    dispersion=Layercake.inputs.number {default=.12},
    highlight=Layercake.inputs.number {default=.5},
    phase=Layercake.inputs.number {default=0},
    speed=Layercake.inputs.number {default=0},
    time_offset=Layercake.inputs.number {default=0},
    opacity=Layercake.inputs.number {default=1},
    bypass=Layercake.inputs.boolean {default=false},
    empty=Layercake.inputs.boolean {default=false},
  },
  setup=function(scene,inputs)
    local parent
    if inputs.bypass then parent=scene:group {width=192,height=100,opacity=inputs.opacity}
    else parent=scene:group {width=192,height=100,opacity=inputs.opacity,
      effects={Layercake.fx.fluted_glass {
        amount=inputs.amount,rib_width=inputs.rib_width,angle=inputs.angle,
        refraction=inputs.refraction,dispersion=inputs.dispersion,
        highlight=inputs.highlight,phase=inputs.phase,speed=inputs.speed,
        time_offset=inputs.time_offset,
      }}} end
    if not inputs.empty then
      parent:rectangle {x=16,y=12,width=70,height=76,fill='#E73B60',opacity=.5}
      parent:rectangle {x=86,y=12,width=90,height=76,fill='#267E8D'}
    end
    scene:rectangle {x=0,y=112,width=192,height=16,fill='#427F99'}
  end,
}
