local names = {'youtube_subscribe', 'youtube_like', 'youtube_notifications'}
return Layercake.composition {
  width=704, height=424, fps=60, duration_in_frames=240,
  inputs={component=Layercake.inputs.enum {choices=names, default=names[1]}},
  setup=function(scene, inputs)
    local factory = scene.add:with_theme {font_family='DejaVu Sans', mono_family='DejaVu Sans Mono'}
    local control = factory[inputs.component](factory, {x=32, y=32, width=640, height=360})
    assert(control.root.type == 'Group' and control.parts.content.type == 'Clip')
    assert(control.add == control.root.add)
  end,
}
