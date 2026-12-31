local M=Layercake
local function source(name) return '../presentation/'..name..'.png' end
return M.composition {width=360,height=240,fps=60,duration_in_frames=240,setup=function(scene)
  local screen=scene:media {src=source('scroll'),x=10,y=10,width=40,height=40,fit='width'}
  screen:motion {duration=M.seconds(1),easing='linear',style=M.motion.media.scroll {}}
  local seq=scene:media {src=source('red'),x=70,y=10,width=40,height=40}
  seq:motion {style=M.motion.media.sequence {sources={source('red'),source('green'),source('blue')},fps=2,loop=false}}
  local frame=scene:media {src=source('wide'),x=130,y=10,width=40,height=40,fit='contain'}
  frame:motion {duration=M.seconds(1),easing='linear',style=M.motion.media.frame {x=40,y=0,width=40,height=40}}
  local circle=scene:annotation {kind='circle',x=220,y=20,width=60,color='#FFFFFF',stroke_width=4}
  circle:motion {
    {duration=M.seconds(1),easing='linear',style=M.motion.annotation.draw {}},
    {at=M.seconds(2),duration=M.seconds(1),easing='linear',style=M.motion.annotation.erase {}},
  }
  local arrow=scene:annotation {kind='arrow',x=20,y=100,width=120,color='#FFFFFF',stroke_width=4}
  arrow:motion {duration=M.seconds(1),easing='linear',style=M.motion.annotation.draw {}}
  scene:annotation {kind='arrow',x=20,y=130,width=120,color='#FFFFFF',stroke_width=4,hand_drawn=true,seed=7}:motion {
    {duration=M.seconds(1),easing='linear',style=M.motion.annotation.draw {}},
    {at=M.seconds(2),duration=M.seconds(1),easing='linear',style=M.motion.annotation.erase {}},
  }
  scene:annotation {kind='circle',x=220,y=120,width=60,color='#FFFFFF',stroke_width=4,hand_drawn=true,seed=7,roughness=1.8}
  local group=scene:group {x=20,y=160,width=100,height=70}
  group:rectangle {x=0,width=20,height=20,fill='#FF0000'}
  group:rectangle {x=30,width=20,height=20,fill='#00FF00'}
  group:rectangle {x=60,width=20,height=20,fill='#0000FF'}
  group:motion {duration=M.seconds(1),easing='linear',style=M.motion.layout.grid {columns=2,gap=10}}
end}
