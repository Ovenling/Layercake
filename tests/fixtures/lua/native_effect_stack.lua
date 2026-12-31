return Layercake.composition {
  width=192,height=128,fps=30,duration_in_frames=90,
  inputs={
    reference=Layercake.inputs.boolean {default=false},
    reverse=Layercake.inputs.boolean {default=false},
    cpu_tail=Layercake.inputs.boolean {default=false},
    leaf=Layercake.inputs.boolean {default=false},
    cpu_group=Layercake.inputs.boolean {default=false},
    opacity=Layercake.inputs.number {default=1},
  },
  setup=function(scene,inputs)
    local phase=Layercake.state.tween {from=.2,to=.8,duration=Layercake.seconds(2)}
    local glass={rib_width=20,refraction=.8,dispersion=.2,highlight=.5,phase=phase,speed=0}
    local reveal={progress=.62,angle=15,blur=8,glow=.3,speed=0}
    local color=Layercake.fx.color {contrast=1.7,saturation=.6}
    ---@type Layercake.EffectDescriptor[]
    local filters={Layercake.fx.fluted_glass(glass),color,Layercake.fx.focus_reveal(reveal)}
    if inputs.reverse then filters={filters[3],color,filters[1]} end
    local tail=inputs.cpu_tail and Layercake.fx.duotone {shadow_color='#182848',highlight_color='#F9D998',amount=.8} or Layercake.fx.invert {amount=.4}
    local parent
    if inputs.reference then
      local order=inputs.reverse and {'fluted_glass','focus_reveal'} or {'focus_reveal','fluted_glass'}
      local parameters={fluted_glass=Layercake.fx.fluted_glass(glass).params,
        focus_reveal=Layercake.fx.focus_reveal(reveal).params}
      parent=scene:shader {x=8,y=8,width=176,height=96,opacity=inputs.opacity,
        source='layercake://shaders/'..order[1]..'.frag',uniforms=parameters[order[1]],effects={tail}}
      parent=parent:shader {width=176,height=96,
        source='layercake://shaders/'..order[2]..'.frag',uniforms=parameters[order[2]],effects={color}}
    elseif inputs.leaf then
      local effects={Layercake.fx.blur {radius=2},filters[1],filters[2],filters[3],tail}
      scene:rectangle {x=8,y=8,width=176,height=96,fill='#D05A78',radius=20,
        opacity=inputs.opacity,effects=effects}
      return
    else
      if inputs.cpu_group then filters={} end
      filters[#filters+1]=tail
      parent=scene:group {x=8,y=8,width=176,height=96,opacity=inputs.opacity,effects=filters}
    end
    parent:rectangle {x=10,y=12,width=96,height=66,radius=18,fill='#E73B60',opacity=.7,
      effects={Layercake.fx.blur {radius=2}}}
    local nested=parent:group {width=176,height=96,effects={Layercake.fx.color {contrast=1.4}}}
    nested:rectangle {x=62,y=22,width=100,height=60,radius=16,fill='#267E8D',opacity=.6}
    parent:text {x=30,y=30,width=130,height=48,text='FX',font_size=40,color='#F7EFDD'}
    scene:rectangle {y=112,width=192,height=16,fill='#427F99'}
  end,
}
