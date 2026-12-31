local input = Layercake.inputs
return Layercake.composition {
  fps=60, duration_in_frames=120,
  inputs={
    tiles=input.array {min_length=17, max_length=17, items=input.object {fields={
      name=input.string {}, control=input.string {},
    }}},
    speed=input.number {optional=true},
    time_offset=input.number {optional=true},
    seed=input.number {optional=true},
    opacity=input.number {default=1},
    zero_controls=input.boolean {default=false},
    clock_time=input.string {optional=true},
  },
  setup=function(scene, inputs, canvas)
    local columns = 5
    local w, h = canvas.width / columns, canvas.height / math.ceil(#inputs.tiles / columns)
    for i, tile in ipairs(inputs.tiles) do
      local options = {speed=inputs.speed, time_offset=inputs.time_offset, seed=inputs.seed}
      if inputs.zero_controls then options[tile.control] = 0 end
      if tile.name=="clock_tower" then options.time=inputs.clock_time end
      scene:shader {
        x=((i-1) % columns)*w+4, y=math.floor((i-1)/columns)*h+4,
        width=w-8, height=h-8, opacity=inputs.opacity,
        source=Layercake.bg[tile.name](options),
      }
    end
  end,
}
