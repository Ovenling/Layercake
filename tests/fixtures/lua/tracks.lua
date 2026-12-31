return Layercake.edit {
  fps = 20,
  scenes = {
    {name = "First", duration = 2, build = function(stage)
      stage:cue {name="enter", at=Layercake.seconds(.5)}
      local title = stage:text {text = "Title", x = 0, opacity = 0}
      stage:animate(title, {
        x = {{at = "enter", value = 0},
             {at = {cue = "enter", offset = .5}, value = 100, easing = "smoothstep"}},
        opacity = {{at = "enter", value = 0}, {at = 1, value = 1}},
      })
    end},
    {name = "Second", duration = 1, build = function(stage)
      stage:cue {name="enter", at=Layercake.seconds(.25)}
      stage:text {text = "Second"}
    end},
  },
}
