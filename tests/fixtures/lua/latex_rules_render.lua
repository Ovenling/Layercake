local M=Layercake
return M.composition{width=640,height=240,fps=60,duration_in_frames=1,setup=function(scene)
  scene:rectangle{width=640,height=240,fill='#000000'}
  M.components.formula_block(scene,{x=20,y=20,width=180,height=100,font_size=38,color='#ffffff',latex=[[\sqrt{x^2+1}]]})
  M.components.formula_block(scene,{x=20,y=140,width=180,height=90,font_size=60,color='#ffffff',latex=[[\boxed{x}]]})
  M.components.formula_block(scene,{x=260,y=20,width=350,height=180,font_size=72,color='#ffffff',latex=[[\colorbox{red}{\(x+1\)}]]})
end}
