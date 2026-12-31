local function card(name, duration)
  return {
    name = name,
    duration = duration,
    build = function(stage, inputs)
      stage:text {text = name .. inputs.suffix, x = 0, y = 0, width = 100, height = 30}
    end,
  }
end

local a, b, c = card("A", 1), card("B", 1), card("C", .5)
local wipe = {
  name = "Wipe", kind = "stinger", duration = .4, cut_at = .2,
  build = function(stage)
    local label = stage:text {text = "W", x = 0, y = 0, width = 100, height = 30}
    stage:on_frame(function(ctx) label:set {x = ctx.time * 100} end)
  end,
}
local edit = Layercake.edit {
  fps = 20,
  inputs = {suffix = Layercake.inputs.string {default = "!"}},
  scenes = {a, wipe, b, c},
}
edit:arrange {"B", "Wipe", "A", "C"}
edit:move("C", 1)
return edit
