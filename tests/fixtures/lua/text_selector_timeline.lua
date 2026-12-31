local lc = Layercake
return lc.composition {
  width = 600, height = 300, fps = 60, duration_in_frames = 90,
  inputs = {
    scoped = lc.inputs.boolean {default = false},
    rapid = lc.inputs.boolean {default = false},
    subframe = lc.inputs.boolean {default = false},
    return_to_start = lc.inputs.boolean {default = false},
  },
  setup = function(scene, props)
    local function build(host)
      local word = lc.state(1)
      word:set {value = 2, at = lc.seconds(props.subframe and .501 or .5)}
      if props.subframe then
        word:set {value = props.return_to_start and 1 or 3, at = lc.seconds(.509)}
      end
      if props.rapid then word:set {value = 3, at = lc.seconds(0.58)} end
      word:set {value = 0, at = lc.seconds(0.9)}
      host:text {
        x = 80, y = 80, width = 440, height = 100,
        text = 'Red longer end', font_size = 40, color = '#ffffff',
        selector_unit = 'word', selector = word,
        animate_background_color = '#ff0000',
        animate_background_radius = 8,
        selector_background_transition = 'move',
        selector_background_duration = 0.2,
      }
    end
    if props.scoped then
      scene:sequence {start = 0.3, duration = 1.2, setup = build}
    else build(scene) end
  end,
}
