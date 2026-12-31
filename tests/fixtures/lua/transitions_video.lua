local src="motion.mp4"
return Layercake.edit{width=96,height=54,fps=20,scenes={
  {name="Outgoing clip",src=src,duration=1},
  Layercake.transitions.crossfade{duration=.4,cut_at=.2},
  {name="Incoming clip",src=src,duration=1},
}}
