return Layercake.composition {
  width=192,height=128,fps=60,duration_in_frames=120,
  inputs={
    progress=Layercake.inputs.number {default=.5},
    angle=Layercake.inputs.number {default=0},
    bypass=Layercake.inputs.boolean {default=false},
    image=Layercake.inputs.string {default=''},
    empty=Layercake.inputs.boolean {default=false},
  },
  setup=function(scene,inputs)
    local parent
    if inputs.bypass then parent=scene:group {width=192,height=100}
    else parent=scene:group {width=192,height=100,
      effects={Layercake.fx.focus_reveal {progress=inputs.progress,angle=inputs.angle}}}
    end
    if not inputs.empty then
      if inputs.image~='' then
        parent:image {x=16,y=12,width=160,height=76,src=inputs.image}
      else
        parent:text {x=16,y=10,width=160,height=76,text='INK',font_size=64,
          font_family='Inter',font_weight=700,color='#DCA67C'}
      end
    end
    scene:rectangle {x=0,y=112,width=192,height=16,fill='#427F99'}
  end,
}
