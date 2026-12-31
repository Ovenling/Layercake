local M=Layercake
return M.composition{width=704,height=464,fps=60,duration_in_frames=60,
 inputs={angle=M.inputs.number{default=-17,min=-30,max=30},zoom=M.inputs.number{default=1.3,min=.75,max=1.5}},
 setup=function(scene,inputs)
  local parent=scene:group{x=32,y=52,anchor_x=320,anchor_y=180,width=640,height=360,
   rotation=inputs.angle,scale=inputs.zoom}
  parent.add:playing_card_hand{width=640,height=360,progress=1,title='',caption='',
   card_width=180,card_height=260,spread=0,arc=0,shadow_color='#00000000',edge_color='#fffaf0',
   cards={{id='one',rank='A',suit='spades',dealt=true,face_up=true}},actions={}}
 end}
