return Layercake.composition {
  width=192,height=128,fps=60,duration_in_frames=120,
  inputs={
    intensity=Layercake.inputs.number {default=.65},
    position=Layercake.inputs.number {default=.58},
    width=Layercake.inputs.number {default=.16},
    angle=Layercake.inputs.number {default=-25},
    speed=Layercake.inputs.number {default=.1},
    time_offset=Layercake.inputs.number {default=0},
    opacity=Layercake.inputs.number {default=1},
    bypass=Layercake.inputs.boolean {default=false},
    image=Layercake.inputs.string {default=''},
    empty=Layercake.inputs.boolean {default=false},
    shape=Layercake.inputs.boolean {default=false},
  },
  setup=function(scene,inputs)
    local parent
    if inputs.bypass then parent=scene:group {width=192,height=100,opacity=inputs.opacity}
    else parent=scene:group {width=192,height=100,opacity=inputs.opacity,
      effects={Layercake.fx.foil_glide {
        position=inputs.position,width=inputs.width,angle=inputs.angle,
        intensity=inputs.intensity,speed=inputs.speed,time_offset=inputs.time_offset,
      }}} end
    if not inputs.empty then
      if inputs.image~='' then
        parent:image {x=16,y=12,width=160,height=76,src=inputs.image}
      elseif inputs.shape then
        parent:rectangle {x=16,y=12,width=160,height=76,radius=18,fill='#267E8D'}
      else
        parent:text {x=16,y=10,width=160,height=76,text='FOIL',font_size=54,
          font_family='Inter',font_weight=700,color='#F7EFDD'}
      end
    end
    scene:rectangle {x=0,y=112,width=192,height=16,fill='#427F99'}
  end,
}
