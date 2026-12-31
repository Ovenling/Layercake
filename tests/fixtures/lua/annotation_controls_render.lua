local M=Layercake
return M.composition {width=400,height=200,fps=60,duration_in_frames=240,setup=function(scene)
  local block=scene:annotation {kind='highlight',x=10,y=10,width=80,height=60,color='#FFFFFF',
    stroke_width=4,fill_opacity=.2,reveal_content_after_draw=true}
  block:rectangle {x=20,y=20,width=15,height=15,fill='#FF0000',opacity=.5}
  block:motion {
    {at=M.seconds(.25),duration=M.seconds(1),easing='linear',style=M.motion.annotation.draw {}},
    {at=M.seconds(1.5),duration=M.seconds(1),style=M.motion.annotation.erase {}},
  }
  local static=scene:annotation {kind='highlight',x=110,y=10,width=80,height=60,color='#FFFFFF',
    stroke_width=4,fill_opacity=.2,hand_drawn=true,reveal_content_after_draw=true,animate=false}
  static:rectangle {x=20,y=20,width=15,height=15,fill='#00FF00'}
  static:motion {
    {at=M.seconds(.25),duration=M.seconds(1),style=M.motion.annotation.draw {}},
    {at=M.seconds(1.5),duration=M.seconds(1),style=M.motion.annotation.erase {}},
  }
  scene:annotation {kind='callout',x=210,y=10,width=50,height=40,color='#FFFFFF',text='After',
    label_width=100,label_height=40,label_fill='#00FF00',text_color='#000000',reveal_content_after_draw=true}
    :motion {at=M.seconds(.25),duration=M.seconds(1),easing='linear',style=M.motion.annotation.draw {}}
  local instant=scene:annotation {kind='circle',x=20,y=110,width=60,color='#FFFFFF',reveal_content_after_draw=true}
  instant:rectangle {x=20,y=20,width=10,height=10,fill='#0000FF'}
  instant:motion {at=M.seconds(1),duration=0,style=M.motion.annotation.draw {}}
end}
