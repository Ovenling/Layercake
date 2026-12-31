-- These decimal timings exposed a one-frame transition-boundary flash.
-- Flat colors let the render test measure monotonically growing coverage.
return Layercake.edit {width=160,height=90,fps=60,scenes={
  {duration=2.2,build=function(stage)
    stage:rectangle {width=160,height=90,fill="#000000"}
  end},
  Layercake.transitions.ink {duration=1.4,easing="linear",seed=12,frequency=10},
  {duration=2.2,build=function(stage)
    stage:rectangle {width=160,height=90,fill="#ffffff"}
  end},
}}
