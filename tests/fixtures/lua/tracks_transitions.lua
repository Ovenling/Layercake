return Layercake.edit {
  fps = 20,
  scenes = {{name = "Transitions", duration = 3, build = function(stage)
    stage:cue {name="arrive", at=Layercake.seconds(.5)}
    stage:cue {name="depart", at=Layercake.seconds(2)}
    local title = stage:text {text = "Title", y = 100}
    -- Declaration order must not change the evaluated timeline.
    stage:exit(title, {at = "depart", duration = .5, to = {y = 150, opacity = 0}})
    stage:enter(title, {at = "arrive", duration = .5, from = {y = 160, opacity = 0}})
  end}},
}
