return Layercake.edit {width=160,height=96,fps=100,scenes={
  {name="Outgoing",duration=1,build=function(stage)
    stage:rectangle {width=100,height=96,fill="#80ff0000"}
  end},
  Layercake.transitions.fade {duration=.8,easing="linear"},
  {name="Incoming",duration=1,build=function(stage)
    stage:rectangle {x=60,width=100,height=96,fill="#8000ff00"}
  end},
}}
