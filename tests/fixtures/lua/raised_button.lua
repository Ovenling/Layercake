return Layercake.composition{
  setup=function(scene)
    local button=Layercake.components.button(scene,{x=40,y=40,width=180,height=64,
      depth=6,variant="raised",text="Run"})
    button.parts.face_group:set{name="button-face"}
    button.parts.bottom:set{name="button-bottom"}
    button:click(scene,{at=.5,press_duration=.1,hold_duration=.15,release_duration=.2})
  end
}
