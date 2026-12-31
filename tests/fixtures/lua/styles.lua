local base = {font_family = "Inter", color = "#101315", ["font-size"] = 18}
local label = {font_weight = 600, font_size = 16}
local first = Layercake.style(base, label, {text = "First", x = 8})
local second = Layercake.style(base, {text = "Second", x = 24})
assert(base["font-size"] == 18 and base.x == nil and label.font_size == 16)
assert(first.font_size == 16 and second.font_size == 18)
return Layercake.composition {setup = function(scene)
  scene:text(first)
  scene:text(second)
end}
