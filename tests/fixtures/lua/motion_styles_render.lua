local M=Layercake
return M.composition {width=240,height=160,fps=60,duration_in_frames=300,setup=function(scene)
  local groups={}
  for index,direction in ipairs{'left','right','top','bottom'} do
    local x=20+(index-1)%2*120
    local y=20+math.floor((index-1)/2)*80
    local card=scene:group {x=x,y=y,width=80,height=40,
      effects=index==4 and {M.fx.color {saturation=0}} or nil}
    card:rectangle {width=40,height=40,fill='#FF4422'}
    card:rectangle {x=40,width=40,height=40,fill='#22AAFF',effects={M.fx.color {brightness=.1}}}
    card:motion {duration=M.seconds(1),easing='linear',style=M.motion.entrance.reveal {direction=direction}}
    card:motion {at=M.seconds(2),duration=M.seconds(1),easing='linear',style=M.motion.exit.reveal {direction=direction}}
    card:motion {
      {at=M.seconds(3.25),duration=M.seconds(.25),style=M.motion.entrance.fade {}},
      {at=M.seconds(4),duration=M.seconds(.5),style=M.motion.exit.fade {}},
    }
    groups[index]=card
  end
  local direct=scene:rectangle {x=100,y=65,width=40,height=20,fill='#FFFFFF'}
  direct:motion {duration=M.seconds(1),easing='linear',style=M.motion.entrance.reveal {direction='right'}}
  direct:motion {at=M.seconds(2),duration=M.seconds(1),easing='linear',style=M.motion.exit.reveal {direction='right'}}
  direct:motion {
    {at=M.seconds(3.25),duration=M.seconds(.25),style=M.motion.entrance.fade {}},
    {at=M.seconds(4),duration=M.seconds(.5),style=M.motion.exit.fade {}},
  }
end}
