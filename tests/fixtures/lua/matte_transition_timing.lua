local T=Layercake.transitions
local function scene(color)
  return {duration=1,build=function(stage)
    stage:rectangle{width=128,height=80,fill=color}
  end}
end
local function ease(p) return p*p end

return Layercake.edit{width=128,height=80,fps=20,scenes={
  scene('#ff0000'),
  T.blink_cut{duration=.8,cut_at=.2,easing=ease},
  scene('#0000ff'),
  T.slash_split{duration=.8,cut_at=.2,easing=ease},
  scene('#ff0000'),
  T.fluted_wipe{duration=.8,cut_at=.2,easing=ease,glow=0},
  scene('#0000ff'),
  T.cross_push{duration=.8,cut_at=.2,easing=ease,edge_smoothness=0},
  scene('#ff0000'),
  T.step_wipe{duration=.8,cut_at=.2,easing=ease,rows=4,edge_smoothness=0,glow=0},
  scene('#0000ff'),
}}
