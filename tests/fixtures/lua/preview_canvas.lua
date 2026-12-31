local input = Layercake.inputs
local controls = {
  image = input.image {default='../images/filter_source.png'},
  accent = input.color {default='#55f0d0'},
}
-- Fill the inspector so entering and leaving fullscreen exercises scroll restoration.
for i=1,24 do
  controls['level_'..i] = input.number_slider {default=0.5, min=0, max=1}
end

return Layercake.composition {
  width=960, height=540, fps=60,
  inputs=controls,
  setup=function(scene, values)
    scene:rectangle {width=960, height=540, fill='#080b1a'}
    scene:text {x=48, y=40, text='Canvas test', font_size=34, color=values.accent}
    scene:image {
      src=values.image, x=48, y=120, height=260,
      width=Layercake.state.oscillate {center=390, amplitude=values.level_1*40, period=Layercake.seconds(3)},
    }
  end,
}
