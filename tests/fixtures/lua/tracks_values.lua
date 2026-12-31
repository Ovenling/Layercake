return Layercake.edit {
  fps = 20,
  scenes = {{name = "Values", duration = 2, build = function(stage)
    local label = stage:text {text = "A", color = "#ffffff", opacity = 0}
    stage:animate(label, {
      text = {{at = 0, value = "A"}, {at = 1, value = "B"}},
      color = {{at = 0, value = "#ffffff"}, {at = 1, value = "#000000"}},
      x = {{at = 0, value = 0}, {at = 1, value = 40, easing = "hold"}},
      opacity = {sample = function(time) return time / 2 end},
    })
  end}},
}
