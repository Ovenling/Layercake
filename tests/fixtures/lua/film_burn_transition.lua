local T=Layercake.transitions
return Layercake.edit{width=96,height=54,fps=20,scenes={
  {name="Outgoing",duration=1,build=function(stage)
    stage:rectangle{width=96,height=54,fill="#c02020"}
    stage:rectangle{x=60,y=0,width=20,height=54,fill="#ffff00"}
  end},
  T.film_burn{duration=.4,cut_at=.2,burn_width=8,distortion=0,seed=71},
  {name="Incoming",duration=1,build=function(stage)
    stage:rectangle{width=96,height=54,fill="#20c020"}
    stage:rectangle{x=5,y=0,width=20,height=54,fill="#0000ff"}
  end},
}}
